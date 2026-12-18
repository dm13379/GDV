$ErrorActionPreference = 'Stop'
Add-Type @'
using System;
using System.Runtime.InteropServices;
public class MapOrder {
    const string Library = @"standalone\runtime\lua51.dll";
    [DllImport(Library, CallingConvention=CallingConvention.Cdecl)]
    public static extern IntPtr luaL_newstate();
    [DllImport(Library, CallingConvention=CallingConvention.Cdecl)]
    public static extern void luaL_openlibs(IntPtr state);
    [DllImport(Library, CallingConvention=CallingConvention.Cdecl)]
    public static extern int luaL_loadstring(IntPtr state, string source);
    [DllImport(Library, CallingConvention=CallingConvention.Cdecl)]
    public static extern int lua_pcall(IntPtr state, int args, int results, int handler);
    [DllImport(Library, CallingConvention=CallingConvention.Cdecl)]
    public static extern IntPtr lua_tolstring(IntPtr state, int index, IntPtr length);
    [DllImport(Library, CallingConvention=CallingConvention.Cdecl)]
    public static extern void lua_close(IntPtr state);
}
'@
$state = [MapOrder]::luaL_newstate()
try {
    [MapOrder]::luaL_openlibs($state)
    $script = @'
local rows = {}
for line in io.lines() do
    local indexes, tiles = {}, {}
    for token in line:gmatch("%d+") do
        indexes[tonumber(token)] = true
    end
    for index in pairs(indexes) do
        tiles[#tiles + 1] = index
    end
    rows[#rows + 1] = table.concat(tiles, ",")
end
return table.concat(rows, "\n")
'@
    $status = [MapOrder]::luaL_loadstring($state, $script)
    if ($status -eq 0) { $status = [MapOrder]::lua_pcall($state, 0, 1, 0) }
    $result = [Runtime.InteropServices.Marshal]::PtrToStringAnsi([MapOrder]::lua_tolstring($state, -1, [IntPtr]::Zero))
    if ($status -ne 0) { throw $result }
    Write-Output $result
} finally {
    [MapOrder]::lua_close($state)
}
