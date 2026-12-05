#!/usr/bin/env python3
"""Offline harness: loads the addon in Lua 5.1 (lupa) with a mocked WoW API and
runs tests/test_*.lua. Usage: python3 tests/run.py [filter]

A test file defines SETUP() (optional, before the addon loads) and RUN()."""
import os, sys, glob
import lupa.lua51 as lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# the addon's name: its .toc's (the folder's in the game)
ADDON = [f[:-4] for f in os.listdir(ROOT) if f.endswith(".toc")][0]

HELPERS = r'''
TESTS = { passed = 0, failed = 0, failures = {} }
function check(cond, msg)
  if cond then TESTS.passed = TESTS.passed + 1
  else TESTS.failed = TESTS.failed + 1; table.insert(TESTS.failures, msg or "?") end
end
function eq(a, b, msg) check(a == b, (msg or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end
function chatContains(pattern)
  for _, l in ipairs(WOW.chat) do if l:find(pattern) then return true end end
  return false
end
function login()
  WOW.Fire("ADDON_LOADED", ADDON_NAME)
  WOW.Fire("PLAYER_LOGIN")
  WOW.Advance(1)
end
'''

def toc_files():
    files = []
    for line in open(os.path.join(ROOT, ADDON + ".toc"), encoding="utf-8"):
        line = line.strip()
        # the embedded libraries: stood in for by the mock
        if line and not line.startswith("#") and not line.startswith("Libs"):
            files.append(line.replace("\\", "/"))
    return files

def run_test(path):
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(open(os.path.join(ROOT, "tests", "wow_mock.lua"), encoding="utf-8").read())
    lua.globals().ADDON_NAME = ADDON
    lua.execute(HELPERS)
    lua.execute(open(path, encoding="utf-8").read())
    g = lua.globals()
    if g.SETUP: g.SETUP()
    ns = lua.table()
    loader = lua.eval("function(src, name) local fn, err = loadstring(src, '@' .. name); if not fn then error(err) end; return fn end")
    for f in toc_files():
        loader(open(os.path.join(ROOT, f), encoding="utf-8").read(), f)(ADDON, ns)
    g.RUN()
    t = g.TESTS
    return t.passed, t.failed, list(t.failures.values())

def main():
    flt = sys.argv[1] if len(sys.argv) > 1 else ""
    total_f = 0
    for path in sorted(glob.glob(os.path.join(ROOT, "tests", "test_*.lua"))):
        if flt not in path: continue
        try:
            p, f, fails = run_test(path)
        except Exception as e:
            print(f"ERROR {os.path.basename(path)}: {e}"); total_f += 1; continue
        total_f += f
        print(f"{'PASS' if f == 0 else 'FAIL'} {os.path.basename(path)}: {p} passed, {f} failed")
        for m in fails: print("    - " + str(m))
    sys.exit(1 if total_f else 0)

if __name__ == "__main__":
    main()
