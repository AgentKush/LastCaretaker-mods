"""make.py <real UE4SS.dll> [--no-tests]: builds dlls/main.dll of CaretakerPatch and tests it in the stand-in loader."""
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MP = Path(os.environ["LCP_MULTIPLAYER"]) / "native"  # a checkout of Caretakers-Multiplayer: its build helper and stand-in loader
SRC = Path(os.environ.get("LCP_UE4SS_SOURCE", "")) / "deps/first"  # UE4SS v4.0.0, for the tests
FMT = Path(os.environ.get("LCP_FMT", ""))  # a folder with fmt/core.h, for the tests
sys.path.insert(0, str(MP))
sys.dont_write_bytecode = True
import build  # noqa: E402

OUT, MOD = HERE / "out", HERE.parents[2] / "CaretakerPatch"
build.run.__kwdefaults__["cwd"] = OUT  # its own default folder is the other project
(OUT / "src").mkdir(parents=True, exist_ok=True)
(OUT / "t").mkdir(exist_ok=True)
(MOD / "dlls").mkdir(parents=True, exist_ok=True)

keep = r"CppUserModBase@RC|\?(register_function|is_number|is_integer|get_number|get_integer|set_integer|set_number|set_nil|set_bool|is_string|get_string|set_string)@"
names = [n for n in build.wanted() if re.search(keep, n)]
(HERE / "ue4ss.def").write_text("LIBRARY UE4SS.dll\nEXPORTS\n" + "".join(f"    {n}\n" for n in names))
missing = set(names) - build.exports(Path(sys.argv[1]))
assert not missing, f"the game's UE4SS.dll lacks {missing}"
shutil.copy(MP / "src/ue4ss_abi.hpp", HERE)
build.run("lib", "/nologo", "/machine:x64", f"/def:{HERE / 'ue4ss.def'}", "/out:ue4ss.lib", cwd=OUT)
build.run("cl", *build.FLAGS, "/LD", HERE / "main.cpp", "/Fe:main.dll", "/link", "ue4ss.lib", cwd=OUT)
shutil.copy(OUT / "main.dll", MOD / "dlls")
shutil.copy(HERE.parent / "out/lcp_core.dll", MOD / "dlls")
print("built", (MOD / "dlls/main.dll").stat().st_size, "bytes; all", len(names), "names are in the game's UE4SS.dll")
if "--no-tests" in sys.argv:
    sys.exit(0)

if not (OUT / "t/host.exe").exists():
    text = (MP / "test/fake_ue4ss.cpp").read_text(encoding="utf-8")
    text = text.replace('L"CoopSync"', 'L"CaretakerPatch"').replace('"CoopNativeSend"', '"LcpFix"').replace("CoopNativeTime() > 0", "LcpSelfTest ~= nil")
    text = text.replace('"../src/ue4ss_abi.hpp"', '"ue4ss_abi.hpp"')
    (OUT / "src/fake.cpp").write_text(text, encoding="utf-8")
    lua = [p for p in (SRC / "LuaRaw/src").glob("*.c") if p.name not in ("lua.c", "luac.c")]
    build.run("cl", "/nologo", "/c", "/O2", "/MD", "/W0", "/MP4", f"/I{SRC / 'LuaRaw/include'}", "/DRC_LUA_RAW_BUILD_STATIC", *lua, cwd=OUT / "t")
    inc = [f"/I{SRC / d / 'include'}" for d in ("LuaMadeSimple", "LuaRaw", "Helpers", "String")] + [f"/I{FMT}", f"/I{HERE}"]
    flags = [f for f in build.FLAGS if f != "/WX"]
    build.run("cl", *flags, "/W0", "/LD", "/DFMT_HEADER_ONLY", "/DRC_LUA_MADE_SIMPLE_EXPORTS", "/DRC_LUA_RAW_BUILD_STATIC", "/DRC_HELPERS_BUILD_STATIC",
              *inc, OUT / "src/fake.cpp", *(SRC / "LuaMadeSimple/src").glob("*.cpp"), *[p.with_suffix(".obj").name for p in lua],
              "/Fe:UE4SS.dll", "/link", "/implib:fake.lib", cwd=OUT / "t")
    build.run("cl", *flags, MP / "test/host.cpp", "/Fe:host.exe", "/link", "fake.lib", cwd=OUT / "t")

build.run("cl", *build.FLAGS, HERE / "test/test_guard.cpp", "/Fe:test_guard.exe", cwd=OUT / "t")
ok = True
for case in ("one", "threads", "one-dll", "must-no-guard", "must-plain", "must-into-heap", "must-into-data", "must-null", "must-read"):
    args = ["one", MOD / "dlls/main.dll"] if case == "one-dll" else [case]
    g = subprocess.run([OUT / "t/test_guard.exe", *args], cwd=OUT / "t", capture_output=True, text=True, timeout=20)
    good = g.returncode == (0xC0000005 if case.startswith("must") else 0)
    ok = ok and good
    print("guard", case, "ok" if good else f"WRONG {g.returncode:#x}", g.stdout.strip())

runner = OUT / "t/run.lua"
runner.write_text(f"SCRIPTS = [[{MOD / 'Scripts'}]] WRONG_FILE = [[{OUT / 'wrong.lua'}]]\ndofile([[{HERE / 'test/test_patch.lua'}]])\n"
                  "assert(FakeReinstall(true)) assert(LcpFix(16, 1.05) == 1) assert(LcpGuard() == 0 and LcpGuard(1) == nil) print('reinstall ok')\n")
done = subprocess.run([OUT / "t/host.exe", MOD / "dlls/main.dll", runner], cwd=OUT / "t", capture_output=True, text=True, timeout=30)
print(done.stdout + done.stderr, "exit", done.returncode)

# Without the Blood DLL: no crash, just nil.
bare = OUT / "bare"
bare.mkdir(exist_ok=True)
shutil.copy(OUT / "main.dll", bare)
(bare / "r.lua").write_text("assert(LcpVersion() == nil) assert(LcpFix(16, 1.05) == nil) assert(LcpCount() == nil) assert(LcpInfo(1, 0) == nil) assert(LcpFixRef(1, '') == nil) assert(LcpSelfTest() == false) print('missing DLL ok')\n")
done2 = subprocess.run([OUT / "t/host.exe", bare / "main.dll", bare / "r.lua"], cwd=OUT / "t", capture_output=True, text=True, timeout=30)
print(done2.stdout + done2.stderr, "exit", done2.returncode)
sys.exit(done.returncode or done2.returncode or not ok)
