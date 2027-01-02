// CaretakerPatch's C++ part: the join between UE4SS and the fix logic written in Blood
// (lcp_core.dll, beside this file). It touches nothing in the game; guard.hpp keeps UE4SS' hooks runnable.
//   LcpVersion()            -> the Blood DLL's version, or nil when it is not there
//   LcpCount()              -> how many fixes there are
//   LcpInfo(fix, which)     -> text: 0 title, 1 object, 2 field, 3 right reference, 4 kind, 5 wrong reference
//   LcpFix(fix, current)    -> 1 change it / 0 leave it alone / -1 not such a fix, then the value
//   LcpFixRef(fix, current) -> 1 / 0 / -1 for a reference (its full path) or a text (table#key, or its words)
//                              All give nil when the DLL is missing, the input is wrong or Blood failed
//   LcpGuard()              -> how often a hook was kept from crashing; LcpGuard(n) -> text on the n-th
//   LcpSelfTest()           -> true: a fault inside Blood came back as an error
#include <cstdint>
#include <string>

#include <Windows.h>

#include "guard.hpp"
#include "ue4ss_abi.hpp"

using RC::Lua;

namespace
{
    constexpr auto LUA_MOD = L"CaretakerPatch";
    constexpr uint32_t WANT = 4;

    struct Core
    {
        uint32_t (*version)();
        uint32_t (*count)();
        uint32_t (*kind)(uint32_t);
        int32_t (*text)(uint32_t, uint32_t, uint8_t*, size_t);
        int32_t (*fix)(uint32_t, double, double*);
        int32_t (*fix_ref)(uint32_t, const uint8_t*, size_t);
        uint32_t (*trap)(const uint32_t*, size_t, uint64_t);
        int32_t (*trap_code)();
        bool ok;
    };

    HMODULE self()
    {
        // Pinned: UE4SS' "Reinstall" lets go of the DLL while Lua still holds its functions.
        static const HMODULE me = [] {
            HMODULE m{};
            GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN, reinterpret_cast<LPCWSTR>(&self), &m);
            return m;
        }();
        return me;
    }

    // Only ever from this file's own folder, by full path.
    Core load()
    {
        Core c{};
        std::wstring path(32768, L'\0');
        path.resize(GetModuleFileNameW(self(), path.data(), static_cast<DWORD>(path.size())));
        const auto cut = path.find_last_of(L"\\/");
        if (cut == std::wstring::npos) return c;
        const auto dll = LoadLibraryExW((path.substr(0, cut + 1) + L"lcp_core.dll").c_str(), nullptr,
                                        LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
        if (!dll) return c;
        c.version = reinterpret_cast<decltype(c.version)>(GetProcAddress(dll, "lcp_abi_version"));
        c.fix = reinterpret_cast<decltype(c.fix)>(GetProcAddress(dll, "lcp_fix_f64"));
        c.count = reinterpret_cast<decltype(c.count)>(GetProcAddress(dll, "lcp_count"));
        c.kind = reinterpret_cast<decltype(c.kind)>(GetProcAddress(dll, "lcp_kind"));
        c.text = reinterpret_cast<decltype(c.text)>(GetProcAddress(dll, "lcp_text"));
        c.fix_ref = reinterpret_cast<decltype(c.fix_ref)>(GetProcAddress(dll, "lcp_fix_ref"));
        c.trap = reinterpret_cast<decltype(c.trap)>(GetProcAddress(dll, "lcp_test_trap"));
        c.trap_code = reinterpret_cast<decltype(c.trap_code)>(GetProcAddress(dll, "blood_last_trap_code"));
        c.ok = c.version && c.count && c.kind && c.text && c.fix && c.fix_ref && c.trap && c.trap_code && c.version() == WANT;
        return c;
    }

    const Core& core()
    {
        static const Core c = load();
        return c;
    }

    int version(const Lua& lua)
    {
        if (core().ok) lua.set_integer(core().version());
        else lua.set_nil();
        return 1;
    }

    int fix(const Lua& lua)
    {
        // Each get takes its value off the stack, so the second is at 1 as well.
        if (!core().ok || !lua.is_integer(1) || !lua.is_number(2)) return lua.set_nil(), 1;
        const int64_t rule = lua.get_integer(1);
        const double now = lua.get_number(1);
        if (rule < 0 || rule > UINT32_MAX) return lua.set_nil(), 1;
        double out = now;
        const int32_t what = core().fix(static_cast<uint32_t>(rule), now, &out);
        if (core().trap_code() != 0) return lua.set_nil(), 1;
        lua.set_integer(what);
        lua.set_number(out);
        return 2;
    }

    int count(const Lua& lua)
    {
        if (core().ok) lua.set_integer(core().count());
        else lua.set_nil();
        return 1;
    }

    int info(const Lua& lua)
    {
        if (!core().ok || !lua.is_integer(1) || !lua.is_integer(2)) return lua.set_nil(), 1;
        const int64_t id = lua.get_integer(1);
        const int64_t which = lua.get_integer(1);
        if (id < 0 || id > UINT32_MAX || which < 0 || which > 5) return lua.set_nil(), 1;
        if (which == 4) return lua.set_integer(core().kind(static_cast<uint32_t>(id))), 1;
        char room[1024];
        const int32_t n = core().text(static_cast<uint32_t>(id), static_cast<uint32_t>(which == 5 ? 4 : which), reinterpret_cast<uint8_t*>(room), sizeof room);
        if (n < 0 || core().trap_code() != 0) lua.set_nil();
        else lua.set_string(room, static_cast<size_t>(n));
        return 1;
    }

    int fix_ref(const Lua& lua)
    {
        if (!core().ok || !lua.is_integer(1) || !lua.is_string(2)) return lua.set_nil(), 1;
        const int64_t id = lua.get_integer(1);
        const std::string now{lua.get_string(1)};
        if (id < 0 || id > UINT32_MAX) return lua.set_nil(), 1;
        const int32_t what = core().fix_ref(static_cast<uint32_t>(id), reinterpret_cast<const uint8_t*>(now.data()), now.size());
        if (core().trap_code() != 0) lua.set_nil();
        else lua.set_integer(what);
        return 1;
    }

    int rescues(const Lua& lua)
    {
        const uint32_t n = guard::total.load();
        if (!lua.is_integer(1)) return lua.set_integer(n), 1;
        const int64_t i = lua.get_integer(1);
        if (i < 1 || i > n || i + 32 <= n) return lua.set_nil(), 1;
        char room[900];
        const int len = guard::text(static_cast<uint32_t>(i - 1), room, sizeof room);
        lua.set_string(room, static_cast<size_t>(len < 0 ? 0 : len < 899 ? len : 899));
        return 1;
    }

    int self_test(const Lua& lua)
    {
        const uint32_t xs[3] = {7, 8, 9};
        bool good = core().ok && core().trap(xs, 3, 1) == 8 && core().trap_code() == 0;
        good = good && core().trap(xs, 3, 50) == 0 && core().trap_code() != 0;
        good = good && core().trap(xs, 3, 2) == 9 && core().trap_code() == 0;
        lua.set_bool(good);
        return 1;
    }

    class CaretakerPatch final : public RC::CppUserModBase
    {
      public:
        CaretakerPatch()
        {
            ModName = L"CaretakerPatchNative";
            ModVersion = L"0.10.0";
            self();
            guard::start();
        }

        using CppUserModBase::on_lua_start;
        auto on_lua_start(RC::StringViewType mod, Lua& lua, Lua&, Lua&, Lua*) -> void override
        {
            if (mod != LUA_MOD) return;
            lua.register_function("LcpVersion", &version);
            lua.register_function("LcpCount", &count);
            lua.register_function("LcpInfo", &info);
            lua.register_function("LcpFix", &fix);
            lua.register_function("LcpFixRef", &fix_ref);
            lua.register_function("LcpGuard", &rescues);
            lua.register_function("LcpSelfTest", &self_test);
        }
    };
} // namespace

extern "C" __declspec(dllexport) RC::CppUserModBase* start_mod() { return new CaretakerPatch(); }
extern "C" __declspec(dllexport) void uninstall_mod(RC::CppUserModBase* mod) { delete mod; }
