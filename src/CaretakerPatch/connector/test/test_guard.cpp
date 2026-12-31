// test_guard <case> [main.dll]: each case in its own process; the "must" cases have to die of the fault.
#include <cstdlib>
#include <string_view>
#include <thread>
#include <vector>

#include "../guard.hpp"

extern "C" __declspec(noinline) int hooked(int x) { return x * 3 + 1; }
using F = int (*)(int);

// As PolyHook lays it out: moved instructions (here nops), jmp [rip+x], the target 8-aligned behind.
static uint8_t* piece(uint64_t target)
{
    auto* p = new uint8_t[100];
    std::memset(p, 0x90, 100);
    p[9] = 0xFF; p[10] = 0x25;
    const uint64_t slot = (reinterpret_cast<uint64_t>(p) + 92) & ~7ull;
    const int32_t far_ = static_cast<int32_t>(slot - (reinterpret_cast<uint64_t>(p) + 15));
    std::memcpy(p + 11, &far_, 4);
    std::memcpy(reinterpret_cast<void*>(slot), &target, 8);
    return p;
}
static void may_run(void* p, bool yes) { DWORD o; VirtualProtect(p, 100, yes ? PAGE_EXECUTE_READWRITE : PAGE_READWRITE, &o); }

int main(int c, char** v)
{
    SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX);
    const std::string_view what = v[1];
    if (c > 2)
    {
        const auto dll = LoadLibraryA(v[2]);
        if (!dll) return 2;
        reinterpret_cast<void* (*)()>(GetProcAddress(dll, "start_mod"))();
    }
    else if (what != "must-no-guard") guard::start();
    auto* good = piece(reinterpret_cast<uint64_t>(&hooked));
    may_run(good, true);
    if (reinterpret_cast<F>(good)(2) != 7) return 3;
    may_run(good, false);
    if (what == "one" || what == "must-no-guard")
    {
        if (reinterpret_cast<F>(good)(5) != 16 || reinterpret_cast<F>(good)(6) != 19) return 4;
        if (c <= 2)
        {
            char t[900];
            guard::text(0, t, sizeof t);
            std::puts(t);
            if (guard::total != 1) return 5;
        }
    }
    else if (what == "threads")
    {
        std::atomic<bool> stop{false}, bad{false};
        std::vector<std::thread> all;
        for (int i = 0; i < 4; ++i) all.emplace_back([&, i] { while (!stop) if (reinterpret_cast<F>(good)(i) != i * 3 + 1) bad = true; });
        for (const auto t = GetTickCount(); GetTickCount() - t < 2000; Sleep(1)) may_run(good, false);
        stop = true;
        for (auto& t : all) t.join();
        std::printf("%u rescues\n", guard::total.load());
        if (bad || guard::total < 100) return 6;
    }
    else if (what == "must-plain") { auto* p = new uint8_t[100]; std::memset(p, 0xC3, 100); reinterpret_cast<F>(p)(1); }
    else if (what == "must-into-heap") { reinterpret_cast<F>(piece(reinterpret_cast<uint64_t>(new uint8_t[64])))(1); }
    else if (what == "must-into-data") { static uint64_t d[8]; reinterpret_cast<F>(piece(reinterpret_cast<uint64_t>(d)))(1); }
    else if (what == "must-null") { reinterpret_cast<F>(0)(1); }
    else if (what == "must-read") { *reinterpret_cast<volatile int*>(8) = 1; }
    else return 9;
    return 0;
}
