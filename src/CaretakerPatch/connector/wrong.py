"""Takes the shipped (wrong) value of every fix from the exported game data, not from the fix list."""
import json, os, re, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
# Your own export of the game's data (not in this repo: it belongs to the game's makers).
R = Path(os.environ["LCP_GAME_EXPORT"]) / "Exports/Voyage/Content"
src = (HERE.parent / "core/src/core.blood").read_text(encoding="utf8")
out, bad = [], 0
def full(ref):
    if not ref: return ""
    p = ref["ObjectPath"].rsplit(".", 1)[0]
    return p + "." + ref["ObjectName"].split("'")[1]
def exports(p):
    f = R / (p + ".json")  # a level is exported as <name>.umap.json
    return json.loads((f if f.exists() else R / (p + ".umap.json")).read_text(encoding="utf8"))
for m in re.finditer(r'^\s+(\d+) => \.Some\((ref|num|text|words|entry)_fix\((.*)\)\)$', src, re.M):
    strs = re.findall(r'"([^"]*)"', m[3]); path, field = strs[1], strs[2]
    if m[3].startswith("8,") and not os.environ.get("LCP_SCRIPT_READER"):
        out.append("0.0"); print("not looked up (needs a reader of the game's blueprint logic):", m[1])
        continue
    if m[3].startswith("8,"):  # the logic: the field is set in one place only, reached when a craft starts
        fs = json.dumps(json.loads((R.parents[2] / "Scripts/Voyage/Content" / (path.split(".")[0].removeprefix("/Game/") + ".json")).read_text(encoding="utf8")))
        import subprocess
        code = subprocess.run([sys.executable, "-X", "utf8", "-B", "code.py", path.split(".")[0].rsplit("/", 1)[1]], cwd=os.environ["LCP_SCRIPT_READER"], capture_output=True, text=True, encoding="utf8").stdout.splitlines()
        if field == "BuiltPortals":  # every gate's console hears of its states, and a built gate's link lasts what apply.lua says
            lasts = exports("Data/Portal/DA_Portal_Config_Player")[0]["Properties"]["ActiveDuration"]
            says = re.search(r"LINK_SECONDS = (\d+)", (HERE.parents[2] / "CaretakerPatch/Scripts/apply.lua").read_text(encoding="utf8"))
            out.append("0.0")
            if path.rsplit(":", 1)[1] not in fs or not says or float(says[1]) != lasts: bad += 1; print("DIFFERS", m[1], lasts)
            continue
        if field in ("bIsDoorOpen", "RewardBoxes", "bIsNighVisionEnabled", "Growing"):
            text = "\n".join(code)
            if field == "bIsDoorOpen":  # 1 is meant as "open", and taken as a second of an opening that lasts 2
                lasts = [e["Properties"].get("TimelineLength") for e in exports(path.split(".")[0].removeprefix("/Game/")) if e["Name"] == "Timeline_Template"]
                at = [i for i, l in enumerate(code) if re.search(r"\d+ SetDoorTimeline\(SelectFloat", l)]
                ok = lasts == [2.0] and len(at) == 1 and "SelectFloat(1.0, 0.0, bIsDoorOpen)" in code[at[0] - 1]
            elif field == "RewardBoxes":  # what AddItem took is never looked at, and it packs one tick later
                ok = text.count("AddItem = ") == 1 and len(re.findall(r"\bAddItem\b", text)) == 2 and "Subtract_IntInt(Counter, GetMaxDropStack)" in text and "DelayUntilNextTick(Self" in text and not re.search(r"\bDelay\(Self, (?!1\.0,)", text)
            elif field == "Growing":  # the first seed's answer, then straight to the return
                at = [i for i, l in enumerate(code) if re.search(r"bSuccess = DynamicCast_AsBP_Farming_Seed\.Growing$", l.rstrip())]
                leave = [l.split()[0] for l in code if l.rstrip().endswith("Return{Expression: ReturnValue}")]
                ok = len(at) == 1 and len(leave) == 1 and code[at[0] + 3].split(maxsplit=1)[1].strip() == "Jump{CodeOffset: %s}" % leave[0]
            else:  # the picture first, the note that they are off after it
                at = [i for i, l in enumerate(code) if re.search(r"\d+ bIsNighVisionEnabled = False", l)]
                ok = len(at) == 1 and "UpdateNightVisionState()" in code[at[0] - 1]
                says = re.search(r'ClearOverridePPBlends\(FName\("(\w+)"\)\)', (HERE.parents[2] / "CaretakerPatch/Scripts/apply.lua").read_text(encoding="utf8"))
                keys = [e["Properties"].get("In Key") for e in exports(path.split(".")[0].removeprefix("/Game/")) if e["Name"].startswith("Default__")]
                ok = ok and says and keys == [says[1]]
            out.append("0.0")
            if not ok or path.rsplit(":", 1)[1] not in fs: bad += 1; print("DIFFERS", m[1])
            continue
        if field == "InteractEnabled":  # taken off: Cancel is never let go, Start is let go twice
            gone = [re.search(r"Fabricator\.(\w+),", l)[1] for l in code if "RemoveMulticastDelegate{" in l and "Fabricator." in l]
            added = [l for l in code if "AddMulticastDelegate{" in l and "CancelFabricationDelegate" in l]
            ok = gone == ["FinishFabricationDelegate", "StartFabricationDelegate", "StartFabricationDelegate"] and len(added) == 1
            out.append("0.0")
            if not ok: bad += 1; print("DIFFERS", m[1], gone)
            continue
        at = [i for i, l in enumerate(code) if re.match(r" *\d+ %s = " % field, l)]
        ok = path.rsplit(":", 1)[1] in fs and len(at) == 1 and "ItemQueue" in code[at[0] - 1] and "UpdateInteractEnabled(False)" in code[at[0] - 2]
        out.append("0.0")
        if not ok: bad += 1; print("DIFFERS", m[1], at)
        continue
    pkg, rest = path.split(".", 1); names = re.split("[:.]", rest)
    objs = exports(pkg.removeprefix("/Game/"))
    def node(objs):
        o = [e for e in objs if e["Name"] == names[-1] and (len(names) == 1 or names[-2] in json.dumps(e.get("Outer")))]
        assert len(o) == 1, (path, len(o)); return o[0]
    o = node(objs); v = o.get("Properties", {})
    if field == "ItemToSpawn" and field not in v:  # inherited: the parent class default
        parent = o["Template"]["ObjectPath"].rsplit(".", 1)[0].removeprefix("/Game/")
        name = o["Template"]["ObjectName"].split("'")[1]
        v = next(e for e in exports(parent) if e["Name"] == name)["Properties"]
    for step in re.findall(r"\w+|\[\d+\]|\{\d+\}", re.sub(r"([\[{]\d+[\]}])", r".\1.", field).replace("..", ".")) if False else re.findall(r"\[\d+\]|\{\d+\}|[A-Za-z_]\w*", field):
        if step[0] == "[": v = v[int(step[1:-1])]
        elif step[0] == "{":
            want = {0: "Electricity", 7: "Custom1", 11: "Oxygen"}[int(step[1:-1])]
            if field.startswith("DamageToleranceMap"): want = "Player"
            v = next((e["Value"] for e in v or [] if e["Key"].endswith("::" + want)), 0.0)
        else: v = v.get(step) if v is not None else None
    if m[2] == "entry":  # nobody filed under this asset yet, and the asset is there
        ok = v is None or not any(strs[3] in e["Key"] for e in v)
        ok = ok and any(e["Name"] == strs[3].rsplit(".", 1)[1] for e in exports(strs[3].split(".")[0].removeprefix("/Game/")))
        out.append("0.0")
    elif m[2] == "text":
        keys = json.dumps(exports("LocalizationStringTables/" + v["TableId"].split(".")[-1]))
        ok = v["TableId"] + "#" + v["Key"] == strs[3] and all('"%s"' % s.split("#")[1] in keys for s in strs[3:5])
        out.append(json.dumps(v["TableId"] + "#" + v["Key"]))
    elif m[2] == "words":
        s = v["SourceString"]; six = m[3].startswith("6")
        ok = s.count(strs[3]) == 1 if six else s == strs[3]
        ok = ok and strs[4] != strs[3]
        out.append(json.dumps(s, ensure_ascii=False))
    elif m[2] == "ref":
        v = full(v); ok = v == strs[3]
        if strs[4]: ok = ok and any(e["Name"] == strs[4].rsplit(".", 1)[1] for e in exports(strs[4].split(".")[0].removeprefix("/Game/")))
        out.append(json.dumps(v))
    else:
        w = float(re.findall(r"([\d.]+)f64", m[3])[0]); ok = abs(v - w) < 1e-6; out.append(repr(float(v)))
    if not ok: bad += 1; print("DIFFERS", m[1], v)
(HERE / "out").mkdir(exist_ok=True)
(HERE / "out/wrong.lua").write_text("return {\n" + ",\n".join(out) + "\n}\n", encoding="utf8")
print(len(out), "fixes looked up in the game data,", bad, "differ"); sys.exit(bad != 0)
