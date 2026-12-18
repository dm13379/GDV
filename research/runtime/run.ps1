param([switch]$Acceptance, [ValidateSet('en', 'cn')][string]$Language = 'en')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$lab = "$PSScriptRoot/lab"
New-Item -ItemType Directory -Force $lab | Out-Null
$work = New-Item -ItemType Directory "$lab/$([guid]::NewGuid().ToString('N'))"
$exe = "$lab/love.exe"
if (!(Test-Path $exe)) {
    $hostPath = 'tools/offline/engine/love.exe'
    $branch = git -C $root rev-parse --verify --quiet mcl/prowfish
    if ($branch) {
        git -C $root archive --output="$lab/host.tar" $branch $hostPath
        tar -xf "$lab/host.tar" -C $lab --strip-components 3 $hostPath
    } else {
        $archive = "$lab/love.zip"
        Invoke-WebRequest 'https://github.com/love2d/love/releases/download/0.10.2/love-0.10.2-win32.zip' -OutFile $archive
        if ((Get-FileHash $archive).Hash -ne '31132C176CD03E3EB2952C4B837E1049E907B8542DEAA297D8EFCD31CFA6A46A') {
            throw 'Unexpected LÖVE archive digest'
        }
        Expand-Archive $archive $lab -Force
        Copy-Item "$lab/love-0.10.2-win32/love.exe" $exe
    }
}
Copy-Item "$root/*.dll" -Exclude vcruntime140.dll -Destination $lab -Force
tar -xf "$root/game_dev_studio.exe" -C $work
if ($LASTEXITCODE) { throw 'Cannot extract game' }
foreach ($name in 'conf.lua','main.lua') {
    Rename-Item "$work/$name" "original_$name"
    Copy-Item "$PSScriptRoot/$name" $work
}
if ($Acceptance) {
    New-Item -ItemType Directory -Force "$work/game_dev_studio/mods/CorporateCulture" | Out-Null
    # The isolated LÖVE host reads 'language' from the mounted game root.
    Set-Content "$work/language" $Language -NoNewline -Encoding ascii
    New-Item -ItemType Directory -Force "$work/mods" | Out-Null
    Copy-Item "$root/mods/CorporateCulture" "$work/mods" -Recurse
    Add-Content "$work/mods/CorporateCulture/files/main.lua" "`ngame.CorporateCulture = CorporateCulture"
    Copy-Item "$PSScriptRoot/acceptance.lua" $work
    $result = if ($Language -eq 'cn') { 'acceptance-cn.tsv' } else { 'acceptance.tsv' }
} else {
    $files = New-Item -ItemType Directory -Force "$work/mods/culture-probe/files"
    New-Item -ItemType Directory -Force "$work/game_dev_studio/mods/culture-probe" | Out-Null
    Copy-Item "$PSScriptRoot/probe.lua" "$files/main.lua"
    Copy-Item "$PSScriptRoot/../../mods/CorporateCulture/files/cc_model.lua" "$files/model.lua"
    $result = 'results.tsv'
}
$trace = "$work/trace.tsv"
$info = [Diagnostics.ProcessStartInfo]::new($exe)
$info.UseShellExecute = $false
$info.WorkingDirectory = $work.FullName
$info.ArgumentList.Add($work.FullName)
$info.Environment['APPDATA'] = $work.FullName
$info.Environment['LOCALAPPDATA'] = $work.FullName
$info.Environment['ALSOFT_DRIVERS'] = 'null'
$info.Environment['GDS_TRACE'] = $trace
$process = [Diagnostics.Process]::Start($info)
Write-Host $trace
if (!$process.WaitForExit(120000)) {
    $process.Kill()
    throw "Timeout, inspect $trace"
}
Get-Content $trace
if ($process.ExitCode -or (Get-Content $trace -Tail 1) -ne 'complete') { throw 'Game experiment failed' }
Copy-Item $trace "$PSScriptRoot/$result" -Force
