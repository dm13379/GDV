$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
foreach ($hostDir in 'runtime-lab/love-0.10.2-win32','standalone/runtime') {
    $dir = New-Item -Type Directory -Force "runtime-lab/engine-probe/$(Split-Path $hostDir -Leaf)"
    $info = [Diagnostics.ProcessStartInfo]::new("$root/$hostDir/love.exe")
    $info.WorkingDirectory = $dir.FullName
    $info.ArgumentList.Add("$root/tools/offline/engine/probe")
    $info.Environment['APPDATA'] = $dir.FullName
    $info.Environment['LOCALAPPDATA'] = $dir.FullName
    $info.Environment['GDS_MOD'] = "$root/mods/mod example/files"
    $proc = [Diagnostics.Process]::Start($info)
    if (!$proc.WaitForExit(15000)) { $proc.Kill(); throw "Timeout $hostDir" }
    if ($proc.ExitCode -ne 0) { throw "$hostDir exit $($proc.ExitCode)" }
    Get-Content "$dir/probe.txt"
}
