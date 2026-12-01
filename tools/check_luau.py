#!/usr/bin/env python3
"""A small sanity check for the Luau scripts (no Roblox needed).

It strips comments and strings, then checks that block openers (function, if, do, repeat)
match their closers (end, until) and that brackets balance. It is not a full parser:
open the place in Roblox Studio for the real test.
"""
import re
import sys


def strip(src):
    out, i, n = [], 0, len(src)
    while i < n:
        if src.startswith("--[[", i) or src.startswith("--[=[", i):
            close = "]]" if src.startswith("--[[", i) else "]=]"
            j = src.find(close, i)
            i = n if j < 0 else j + len(close)
        elif src.startswith("--", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
        elif src[i] in "\"'`":
            q = src[i]
            i += 1
            while i < n and src[i] != q:
                i += 2 if src[i] == "\\" else 1
            i += 1
            out.append(" STR ")
        elif src.startswith("[[", i):
            j = src.find("]]", i)
            i = n if j < 0 else j + 2
            out.append(" STR ")
        else:
            out.append(src[i])
            i += 1
    return "".join(out)


def check(path):
    code = strip(open(path, encoding="utf-8").read())
    words = re.findall(r"[A-Za-z_][A-Za-z0-9_]*", code)
    opens = sum(words.count(w) for w in ("function", "if", "do", "repeat"))
    closes = words.count("end") + words.count("until")
    ok = opens == closes
    for a, b in ("()", "{}", "[]"):
        if code.count(a) != code.count(b):
            print(f"{path}: unbalanced {a}{b}: {code.count(a)} vs {code.count(b)}")
            ok = False
    print(f"{path}: blocks {opens} open / {closes} close -> {'OK' if ok else 'PROBLEM'}")
    return ok


if __name__ == "__main__":
    results = [check(p) for p in sys.argv[1:]]
    sys.exit(0 if all(results) else 1)
