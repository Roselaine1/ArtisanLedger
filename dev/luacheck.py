"""Syntax-check Lua files and run a small harness using the system liblua5.4."""
import ctypes, sys, glob

lua = ctypes.CDLL("liblua5.4.so.0")
lua.luaL_newstate.restype = ctypes.c_void_p
lua.luaL_openlibs.argtypes = [ctypes.c_void_p]
lua.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
lua.luaL_loadbufferx.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_char_p, ctypes.c_char_p]
lua.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
lua.lua_tolstring.restype = ctypes.c_char_p
lua.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p]
lua.lua_settop.argtypes = [ctypes.c_void_p, ctypes.c_int]

L = lua.luaL_newstate()
lua.luaL_openlibs(L)

ok = True
for path in sorted(glob.glob(sys.argv[1] + "/*.lua")):
    src = open(path, "rb").read()
    if lua.luaL_loadbufferx(L, src, len(src), ("@" + path).encode(), b"t") != 0:
        print("SYNTAX", lua.lua_tolstring(L, -1, None).decode()); ok = False
    else:
        print("ok", path)
    lua.lua_settop(L, 0)

if len(sys.argv) > 2:
    src = open(sys.argv[2], "rb").read()
    if lua.luaL_loadbufferx(L, src, len(src), b"@harness", b"t") != 0 or lua.lua_pcallk(L, 0, 0, 0, None, None) != 0:
        print("HARNESS ERROR", lua.lua_tolstring(L, -1, None).decode()); ok = False
sys.exit(0 if ok else 1)
