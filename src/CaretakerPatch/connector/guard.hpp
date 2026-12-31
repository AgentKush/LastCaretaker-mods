// UE4SS' hook library (PolyHook) keeps the start of every hooked function in ordinary heap memory it
// marked executable. Seen twice (2026-12-31): that mark was gone and the game closed on the next call,
// with the code itself intact. This gives the mark back at that moment, and only for such a piece of
// code: at most 32 bytes on there is "jmp [rip+x]", whose target, stored just behind, is code of a
// loaded program file. Anything else is left to crash as before.
#pragma once
#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstring>

#include <Windows.h>

namespace guard
{
    struct Rescue
    {
        uint64_t at, target, caller, base, size;
        uint32_t protect, thread, tick;
    };
    inline Rescue seen[32];
    inline std::atomic<uint32_t> total{0};

    constexpr DWORD RUNS = PAGE_EXECUTE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY;

    // The jump's target when a hook's code starts (or goes on) at this place; end = just behind it.
    inline uint64_t hook_code(uint64_t at, const MEMORY_BASIC_INFORMATION& m, uint64_t& end)
    {
        const uint64_t stop = reinterpret_cast<uint64_t>(m.BaseAddress) + m.RegionSize;
        for (uint64_t p = at; p <= at + 32 && p + 6 <= stop; ++p)
        {
            const auto* b = reinterpret_cast<const uint8_t*>(p);
            if (b[0] != 0xFF || b[1] != 0x25) continue;
            int32_t far_;
            std::memcpy(&far_, b + 2, 4);
            if (far_ < 0 || far_ > 160) continue;
            const uint64_t slot = p + 6 + static_cast<uint64_t>(far_);
            if (slot + 8 > stop) continue;
            uint64_t target;
            std::memcpy(&target, reinterpret_cast<const void*>(slot), 8);
            MEMORY_BASIC_INFORMATION t{};
            if (!VirtualQuery(reinterpret_cast<const void*>(target), &t, sizeof t)) continue;
            if (t.State != MEM_COMMIT || t.Type != MEM_IMAGE || !(t.Protect & RUNS)) continue;
            end = slot + 8;
            return target;
        }
        return 0;
    }

    // No locks, no allocation: this runs inside the fault.
    inline LONG CALLBACK on_fault(EXCEPTION_POINTERS* e)
    {
        const auto* r = e->ExceptionRecord;
        if (r->ExceptionCode != EXCEPTION_ACCESS_VIOLATION || r->NumberParameters < 2 || r->ExceptionInformation[0] != 8) return EXCEPTION_CONTINUE_SEARCH;
        const uint64_t at = r->ExceptionInformation[1];
        if (at != e->ContextRecord->Rip) return EXCEPTION_CONTINUE_SEARCH;
        MEMORY_BASIC_INFORMATION m{};
        if (!VirtualQuery(reinterpret_cast<const void*>(at), &m, sizeof m)) return EXCEPTION_CONTINUE_SEARCH;
        const bool runs = m.Protect == PAGE_EXECUTE_READWRITE || m.Protect == PAGE_EXECUTE_READ; // another thread was first
        if (m.State != MEM_COMMIT || m.Type != MEM_PRIVATE || !(runs || m.Protect == PAGE_READWRITE || m.Protect == PAGE_READONLY)) return EXCEPTION_CONTINUE_SEARCH;
        uint64_t end = 0;
        const uint64_t target = hook_code(at, m, end);
        if (!target) return EXCEPTION_CONTINUE_SEARCH;
        if (runs) return EXCEPTION_CONTINUE_EXECUTION;
        DWORD old;
        if (!VirtualProtect(reinterpret_cast<void*>(at), end - at, PAGE_EXECUTE_READWRITE, &old)) return EXCEPTION_CONTINUE_SEARCH;
        const uint32_t n = total.load();
        Rescue& s = seen[n % 32];
        s = {at, target, 0, reinterpret_cast<uint64_t>(m.BaseAddress), m.RegionSize, m.Protect, GetCurrentThreadId(), GetTickCount()};
        std::memcpy(&s.caller, reinterpret_cast<const void*>(e->ContextRecord->Rsp), 8);
        total.fetch_add(1);
        return EXCEPTION_CONTINUE_EXECUTION;
    }

    inline void start()
    {
        static void* const once = AddVectoredExceptionHandler(1, &on_fault);
        (void)once;
    }

    inline int where(uint64_t a, char* out, size_t room)
    {
        HMODULE h{};
        char path[MAX_PATH] = "";
        if (GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, reinterpret_cast<LPCWSTR>(a), &h) && GetModuleFileNameA(h, path, MAX_PATH))
        {
            const char* cut = std::strrchr(path, '\\');
            return std::snprintf(out, room, "%s+%llx", cut ? cut + 1 : path, static_cast<unsigned long long>(a - reinterpret_cast<uint64_t>(h)));
        }
        return std::snprintf(out, room, "%llx", static_cast<unsigned long long>(a));
    }

    inline int text(uint32_t i, char* out, size_t room)
    {
        const Rescue s = seen[i % 32];
        char hooked[300], caller[300];
        where(s.target, hooked, sizeof hooked);
        where(s.caller, caller, sizeof caller);
        return std::snprintf(out, room, "hook into %s, called from %s, %.1f s ago, thread %u, memory was 0x%x over %llu bytes from %llx, code at %llx", hooked, caller,
                             (GetTickCount() - s.tick) / 1000.0, s.thread, s.protect, static_cast<unsigned long long>(s.size), static_cast<unsigned long long>(s.base), static_cast<unsigned long long>(s.at));
    }
} // namespace guard
