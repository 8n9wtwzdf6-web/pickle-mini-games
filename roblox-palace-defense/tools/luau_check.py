#!/usr/bin/env python3
"""Luau 구조 검사기 (Roblox 런타임 없이 문법·연결 오류를 잡는다).

  · 문자열/주석을 걷어낸 뒤 블록(function/if/for/while/do/repeat)과 괄호 균형 검사
  · Luau 의 if-표현식(`local x = if c then a else b`)은 end 가 없으므로 식 위치의 if 는 제외
  · 파일마다 함수 이름 중복 검사
  · Core.hooks.<이름> 사용 ↔ 정의(기본값/할당) 대조
  · Shared.<이름> 사용 ↔ PalaceShared.lua 의 정의 대조
사용: python3 tools/luau_check.py
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FILES = [
    "ReplicatedStorage/PalaceShared.lua",
    "ServerScriptService/PalaceCore.lua",
    "ServerScriptService/01_PalaceWorld.server.lua",
    "ServerScriptService/02_EconomyAndDefense.server.lua",
    "ServerScriptService/03_RankAndSkills.server.lua",
    "ServerScriptService/05_Persistence.server.lua",
    "ServerScriptService/06_BoonSystem.server.lua",
    "ServerScriptService/07_UnitMerge.server.lua",
    "ServerScriptService/08_Monetization.server.lua",
    "ServerScriptService/09_Progression.server.lua",
    "ServerScriptService/10_PvPArena.server.lua",
    "ServerScriptService/11_WorldBossRaid.server.lua",
    "ServerScriptService/12_V10Progression.server.lua",
    "ServerScriptService/13_V11Endgame.server.lua",
    "StarterPlayerScripts/04_PalaceClientHUD.client.lua",
    "StarterPlayerScripts/06_BoonUI.client.lua",
    "StarterPlayerScripts/07_PbrLighting.client.lua",
]
EXPR_PREV = set("= ( , { [ return or and .. + - * / % ^ < > <= >= == ~= #".split())


def strip(src):
    """주석·문자열을 공백으로 바꾸고 토큰 목록을 돌려준다."""
    out = []
    i, n, line = 0, len(src), 1
    while i < n:
        c = src[i]
        # long bracket [[ ]] / [==[ ]==]
        m = re.match(r"\[(=*)\[", src[i:])
        if m:
            eq = m.group(1)
            close = "]" + eq + "]"
            j = src.find(close, i + len(m.group(0)))
            j = n if j < 0 else j + len(close)
            i = j
            continue
        if src.startswith("--", i):
            m2 = re.match(r"--\[(=*)\[", src[i:])
            if m2:
                eq = m2.group(1)
                close = "]" + eq + "]"
                j = src.find(close, i + len(m2.group(0)))
                i = n if j < 0 else j + len(close)
            else:
                j = src.find("\n", i)
                i = n if j < 0 else j
            continue
        if c in "\"'":
            q = c
            i += 1
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == q:
                    i += 1
                    break
                i += 1
            out.append(('"S"', line))
            continue
        m = re.match(r"[A-Za-z_][A-Za-z_0-9]*|\d+\.?\d*|\.\.\.|\.\.|==|~=|<=|>=|::|[-+*/%^#<>()\[\]{},;:.]", src[i:])
        if m:
            tok = m.group(0)
            out.append((tok, line))
            i += len(tok)
            continue
        if c == "\n":
            line += 1
        elif not c.isspace():
            out.append((c, line))
        i += 1
    return out


def check_blocks(path, toks):
    stack = []
    problems = []
    prev = None
    prev_line = -1
    pending_do = 0
    for idx, (t, line) in enumerate(toks):
        if t == "if":
            # 식 자리(=, {, (, return …)에서 같은 줄에 시작한 if 는 Luau 의 if-표현식 → end 없음
            if prev in EXPR_PREV and prev_line == line:
                pass
            else:
                stack.append(("if", idx))
        elif t == "function":
            stack.append(("function", idx))
        elif t == "for" or t == "while":
            stack.append(("loop", idx))
            pending_do += 1
        elif t == "do":
            if pending_do > 0:
                pending_do -= 1
            else:
                stack.append(("do", idx))
        elif t == "repeat":
            stack.append(("repeat", idx))
        elif t == "until":
            if not stack or stack[-1][0] != "repeat":
                problems.append(f"{path}: 'until' without 'repeat' at token {idx}")
            else:
                stack.pop()
        elif t == "end":
            if not stack:
                problems.append(f"{path}: extra 'end' at line {line} (prev={prev})")
            else:
                stack.pop()
        prev, prev_line = t, line
    for kind, idx in stack:
        problems.append(f"{path}: unclosed '{kind}' opened at token {idx}")
    return problems


def check_brackets(path, toks):
    pairs = {")": "(", "]": "[", "}": "{"}
    stack = []
    for idx, (t, line) in enumerate(toks):
        if t in "([{":
            stack.append((t, idx))
        elif t in pairs:
            if not stack or stack[-1][0] != pairs[t]:
                return [f"{path}: bracket '{t}' mismatch at line {line}"]
            stack.pop()
    if stack:
        return [f"{path}: unclosed bracket '{stack[-1][0]}' at token {stack[-1][1]}"]
    return []


def main():
    texts = {}
    for rel in FILES:
        with open(os.path.join(ROOT, rel), encoding="utf-8") as fh:
            texts[rel] = fh.read()

    problems = []
    for rel, src in texts.items():
        toks = strip(src)
        problems += check_blocks(rel, toks)
        problems += check_brackets(rel, toks)
        # 함수 이름 중복
        names = re.findall(r"local function ([A-Za-z_][A-Za-z_0-9]*)\s*\(", src)
        dup = {x for x in names if names.count(x) > 1}
        if dup:
            problems.append(f"{rel}: duplicate local function names {sorted(dup)}")

    # Core.hooks 대조
    defined = set(re.findall(r"Core\.hooks\.([A-Za-z_0-9]+)\s*=", texts["ServerScriptService/PalaceCore.lua"]))
    for rel, src in texts.items():
        defined |= set(re.findall(r"Core\.hooks\.([A-Za-z_0-9]+)\s*=", src))
    used = set()
    for rel, src in texts.items():
        used |= set(re.findall(r"Core\.hooks\.([A-Za-z_0-9]+)", src))
    missing = sorted(used - defined)
    if missing:
        problems.append(f"Core.hooks used but never defined: {missing}")

    # Shared.* 대조
    shared_src = texts["ReplicatedStorage/PalaceShared.lua"]
    shared_defined = set(re.findall(r"^Shared\.([A-Za-z_0-9]+)\s*=", shared_src, re.M)) | set(re.findall(r"^function Shared\.([A-Za-z_0-9]+)", shared_src, re.M))
    for rel, src in texts.items():
        if rel.endswith("PalaceShared.lua"):
            continue
        for name in set(re.findall(r"Shared\.([A-Za-z_0-9]+)", src)):
            if name not in shared_defined and name not in {"CFG", "REMOTES", "ROUTES"}:
                problems.append(f"{rel}: Shared.{name} is not defined in PalaceShared")

    for p in problems:
        print("FAIL", p)
    print(f"\n{len(FILES)} files checked, {len(problems)} problems")
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main())
