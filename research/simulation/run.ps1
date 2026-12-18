$ErrorActionPreference = 'Stop'
if ([Environment]::Is64BitProcess) {
    & "$env:WINDIR\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
    exit $LASTEXITCODE
}
Push-Location "$PSScriptRoot\..\.."
try {
    [Environment]::CurrentDirectory = (Get-Location).Path
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class SimulationLua {
    [DllImport("lua51.dll", CallingConvention=CallingConvention.Cdecl)] public static extern IntPtr luaL_newstate();
    [DllImport("lua51.dll", CallingConvention=CallingConvention.Cdecl)] public static extern void luaL_openlibs(IntPtr L);
    [DllImport("lua51.dll", CallingConvention=CallingConvention.Cdecl)] public static extern int luaL_loadfile(IntPtr L, string filename);
    [DllImport("lua51.dll", CallingConvention=CallingConvention.Cdecl)] public static extern int lua_pcall(IntPtr L, int args, int results, int err);
    [DllImport("lua51.dll", CallingConvention=CallingConvention.Cdecl)] public static extern IntPtr lua_tolstring(IntPtr L, int index, IntPtr size);
    [DllImport("lua51.dll", CallingConvention=CallingConvention.Cdecl)] public static extern void lua_close(IntPtr L);
}
"@
    $state = [SimulationLua]::luaL_newstate()
    try {
        [SimulationLua]::luaL_openlibs($state)
        if ([SimulationLua]::luaL_loadfile($state, 'research/simulation/simulate.lua') -ne 0 -or
            [SimulationLua]::lua_pcall($state, 0, 0, 0) -ne 0) {
            throw [Runtime.InteropServices.Marshal]::PtrToStringAnsi([SimulationLua]::lua_tolstring($state, -1, [IntPtr]::Zero))
        }
    } finally { [SimulationLua]::lua_close($state) }
} finally { Pop-Location }
