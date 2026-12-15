#!/usr/bin/env python3
"""Strict globals check: runs every tests/test_*.lua like tests/run.py, but
reports each global the addon's own files read and that is not defined
(a typo, a local used before it exists, a WoW API missing from the mock).

Usage (from the repository's root): python tools/strict.py
Most names listed are real WoW APIs the mock does not define (about 66 at
0.6.0-beta.6): compare the list before and after a change, a new name is
the one to look at."""
import os, sys, glob

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tests"))
# tests/run.py's harness without its main()
src = open(os.path.join(ROOT, "tests", "run.py"), encoding="utf-8").read()
src = src[:src.index("def main():")]
src = src.replace("os.path.dirname(os.path.dirname(os.path.abspath(__file__)))", repr(ROOT))
exec(src)
import lupa.lua51 as lupa

STRICT = r'''
STRICT_MISSES = {}
setmetatable(_G, { __index = function(t, k)
  local info = debug.getinfo(2, "Sl")
  if info and info.source and info.source:sub(1,1) == "@" and not info.source:find("tests/") then
    STRICT_MISSES[info.source .. ":" .. tostring(info.currentline) .. " " .. tostring(k)] = true
  end
  return nil
end })
'''

misses = set()
for path in sorted(glob.glob(os.path.join(ROOT, "tests", "test_*.lua"))):
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(open(os.path.join(ROOT, "tests", "wow_mock.lua"), encoding="utf-8").read())
    lua.globals().ADDON_NAME = ADDON
    lua.execute(HELPERS)
    lua.execute(open(path, encoding="utf-8").read())
    g = lua.globals()
    if g.SETUP:
        g.SETUP()
    lua.execute(STRICT)
    ns = lua.table()
    loader = lua.eval("function(src, name) local fn, err = loadstring(src, '@' .. name); if not fn then error(err) end; return fn end")
    for f in toc_files():
        loader(open(os.path.join(ROOT, f), encoding="utf-8").read(), f)(ADDON, ns)
    try:
        g.RUN()
    except Exception as e:
        print("ERR", os.path.basename(path), e)
    for k in g.STRICT_MISSES.keys():
        misses.add(k)

names = {}
for m in misses:
    where, name = m.rsplit(" ", 1)
    names.setdefault(name, []).append(where)
for n in sorted(names):
    print(n, sorted(names[n])[:3])
print(f"{len(names)} undefined global(s) read")
