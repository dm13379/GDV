$ErrorActionPreference = 'Stop'
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class Lua {
    [DllImport("runtime\\lua51.dll", CallingConvention=CallingConvention.Cdecl)]
    public static extern IntPtr luaL_newstate();
    [DllImport("runtime\\lua51.dll", CallingConvention=CallingConvention.Cdecl)]
    public static extern void luaL_openlibs(IntPtr L);
    [DllImport("runtime\\lua51.dll", CallingConvention=CallingConvention.Cdecl)]
    public static extern int luaL_loadfile(IntPtr L, string path);
    [DllImport("runtime\\lua51.dll", CallingConvention=CallingConvention.Cdecl)]
    public static extern int lua_pcall(IntPtr L, int nargs, int nresults, int errfunc);
    [DllImport("runtime\\lua51.dll", CallingConvention=CallingConvention.Cdecl)]
    public static extern IntPtr lua_tolstring(IntPtr L, int index, IntPtr len);
}
'@
$state = [Lua]::luaL_newstate()
[Lua]::luaL_openlibs($state)
if ([Lua]::luaL_loadfile($state, 'tools/equiv/main.lua') -ne 0 -or [Lua]::lua_pcall($state, 0, 0, 0) -ne 0) {
    throw [Runtime.InteropServices.Marshal]::PtrToStringAnsi([Lua]::lua_tolstring($state, -1, [IntPtr]::Zero))
}
