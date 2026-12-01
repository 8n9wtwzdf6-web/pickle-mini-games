#!/usr/bin/env python3
"""PalaceDefense-V2.rbxlx 를 .lua 원본과 동기화한다 (Studio 붙여넣기 없이 바로 열 수 있게).

  · ReplicatedStorage/PalaceShared · ServerScriptService/PalaceCore · 01~05 · 07 스크립트의
    Source(CDATA)를 현재 .lua 파일 내용으로 다시 채운다
  · 아직 없는 05_Persistence · 07_UnitMerge 항목은 ServerScriptService 에 새로 넣는다
  · StreamingEnabled=true, Lighting.Technology=4(Future) 를 확인한다
사용: python3 tools/build_rbxlx.py [--check]
"""
import os
import re
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RBXLX = os.path.join(ROOT, "PalaceDefense-V2.rbxlx")

SCRIPTS = [
    # (item name, class, parent tag, source file, referent)
    ("PalaceShared", "ModuleScript", "ReplicatedStorage", "ReplicatedStorage/PalaceShared.lua", None),
    ("PalaceCore", "ModuleScript", "ServerScriptService", "ServerScriptService/PalaceCore.lua", None),
    ("01_PalaceWorld", "Script", "ServerScriptService", "ServerScriptService/01_PalaceWorld.server.lua", None),
    ("02_EconomyAndDefense", "Script", "ServerScriptService", "ServerScriptService/02_EconomyAndDefense.server.lua", None),
    ("03_RankAndSkills", "Script", "ServerScriptService", "ServerScriptService/03_RankAndSkills.server.lua", None),
    ("05_Persistence", "Script", "ServerScriptService", "ServerScriptService/05_Persistence.server.lua",
     "RBX00000000000000000000000000000030"),
    ("07_UnitMerge", "Script", "ServerScriptService", "ServerScriptService/07_UnitMerge.server.lua",
     "RBX00000000000000000000000000000031"),
    ("08_Monetization", "Script", "ServerScriptService", "ServerScriptService/08_Monetization.server.lua",
     "RBX00000000000000000000000000000032"),
    ("09_Progression", "Script", "ServerScriptService", "ServerScriptService/09_Progression.server.lua",
     "RBX00000000000000000000000000000033"),
    ("10_PvPArena", "Script", "ServerScriptService", "ServerScriptService/10_PvPArena.server.lua",
     "RBX00000000000000000000000000000034"),
    ("11_WorldBossRaid", "Script", "ServerScriptService", "ServerScriptService/11_WorldBossRaid.server.lua",
     "RBX00000000000000000000000000000035"),
    ("12_V10Progression", "Script", "ServerScriptService", "ServerScriptService/12_V10Progression.server.lua",
     "RBX00000000000000000000000000000036"),
    ("13_V11Endgame", "Script", "ServerScriptService", "ServerScriptService/13_V11Endgame.server.lua",
     "RBX00000000000000000000000000000037"),
    ("04_PalaceClientHUD", "LocalScript", "StarterPlayerScripts",
     "StarterPlayerScripts/04_PalaceClientHUD.client.lua", None),
]


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as fh:
        return fh.read()


def xml_ok(text):
    try:
        ET.fromstring(text)
        return True
    except ET.ParseError as exc:
        print("XML ERROR:", exc)
        return False


def item_block(name):
    return """\t\t<Item class="%s" referent="%s">
\t\t\t<Properties>
\t\t\t\t<string name="Name">%s</string>
\t\t\t\t<ProtectedString name="Source"><![CDATA[%s]]></ProtectedString>
\t\t\t</Properties>
\t\t</Item>
"""


def verify():
    """만들어진 .rbxlx 를 다시 읽어 .lua 원본과 한 글자도 다르지 않은지 확인한다."""
    xml = open(RBXLX, encoding="utf-8").read()
    root = ET.fromstring(xml)
    sources = {}
    for item in root.iter("Item"):
        props = item.find("Properties")
        if props is None:
            continue
        name = props.find("string[@name='Name']")
        src = props.find("ProtectedString[@name='Source']")
        if name is not None and src is not None:
            sources[name.text] = src.text or ""
    problems = []
    for name, cls, parent, path, _ref in SCRIPTS:
        want = read(path)
        got = sources.get(name)
        if got is None:
            problems.append(f"{name} is missing from the rbxlx")
        elif got != want:
            problems.append(f"{name} Source differs from {path}")
    if '<bool name="StreamingEnabled">true</bool>' not in xml:
        problems.append("Workspace.StreamingEnabled is not true")
    if '<token name="Technology">4</token>' not in xml:
        problems.append("Lighting.Technology is not 4 (Future)")
    print(f"{len(SCRIPTS)} scripts checked, {len(problems)} problems")
    for p in problems:
        print("FAIL", p)
    return 0 if not problems else 1


def main():
    if "--verify" in sys.argv:
        return verify()
    check_only = "--check" in sys.argv
    xml = open(RBXLX, encoding="utf-8").read()
    changed = []

    for name, cls, parent, path, referent in SCRIPTS:
        src = read(path)
        if "]]>" in src:
            print(f"!! {path} contains ]]> which cannot go inside CDATA")
            return 1
        pat = re.compile(
            r'(<string name="Name">' + re.escape(name) + r'</string>\s*<ProtectedString name="Source"><!\[CDATA\[)(.*?)(\]\]></ProtectedString>)',
            re.S)
        m = pat.search(xml)
        if m:
            if m.group(2) != src:
                xml = xml[:m.start(2)] + src + xml[m.end(2):]
                changed.append(f"updated {name}")
            continue
        if referent is None:
            print(f"!! {name} not found and no referent to create it with")
            return 1
        close = "\t</Item>\n\t<Item class=\"StarterGui\""
        idx = xml.find(close)
        if idx < 0:
            print("!! ServerScriptService closing tag not found")
            return 1
        block = item_block("") % (cls, referent, name, src)
        xml = xml[:idx] + block + xml[idx:]
        changed.append(f"created {name}")

    # 필수 속성 확인
    if '<bool name="StreamingEnabled">true</bool>' not in xml:
        print("!! Workspace.StreamingEnabled is not true")
        return 1
    if '<token name="Technology">4</token>' not in xml:
        print("!! Lighting.Technology is not 4 (Future)")
        return 1
    if not xml_ok(xml):
        return 1

    print("changes:", changed if changed else "none")
    if not changed or check_only:
        return 0
    with open(RBXLX, "w", encoding="utf-8") as fh:
        fh.write(xml)
    print("wrote", RBXLX, os.path.getsize(RBXLX), "bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
