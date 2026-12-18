param([ValidateSet("dev","steam","original","dist","setup")][string]$Mode = "dev",
      [switch]$Observe)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot
$lab = Join-Path $root "runtime-lab"
$runtime = Join-Path $root "runtime"
$work = Join-Path $lab "profiles/$Mode"
New-Item -ItemType Directory -Force $work | Out-Null
if ($Mode -in 'dev','setup') {
    $archive = Join-Path $lab 'love.zip'
    $developer = Join-Path $lab 'developer'
    New-Item -ItemType Directory -Force $developer | Out-Null
    if (!(Test-Path -LiteralPath $archive)) {
        Invoke-WebRequest 'https://github.com/love2d/love/releases/download/0.10.2/love-0.10.2-win32.zip' -OutFile $archive
    }
    if ((Get-FileHash $archive).Hash -ne '31132C176CD03E3EB2952C4B837E1049E907B8542DEAA297D8EFCD31CFA6A46A') {
        throw "Unexpected SHA256 for $archive"
    }
    Expand-Archive -LiteralPath $archive -DestinationPath $lab -Force
    Copy-Item "$lab/love-0.10.2-win32/love.exe","$lab/love-0.10.2-win32/license.txt" -Destination $developer -Force
    Copy-Item "$runtime/*.dll" -Exclude vcruntime140.dll -Destination $developer -Force
    if ($Mode -eq 'setup') { return }
    $exe = "$developer/love.exe"
} else {
    $exe = switch ($Mode) {
        'dist' { "$root/dist/game_dev_studio.exe" }
        'original' { "$root/game_dev_studio.exe" }
        'steam' { "$runtime/love.exe" }
    }
    Set-Content "$work/steam_appid.txt" '773580' -Encoding ascii
}
$modRoot = if ($Mode -eq 'dist') { "$root/dist" } else { $root }
foreach ($dir in 'mods','mods_staging') {
    if (!(Test-Path "$work/$dir")) {
        Copy-Item "$modRoot/$dir" -Destination $work -Recurse
    }
}
$info = [Diagnostics.ProcessStartInfo]::new()
$info.UseShellExecute = $false
$info.FileName = $exe
$info.WorkingDirectory = $work
if ($Mode -in 'dev','steam') { $info.ArgumentList.Add("$root/project") }
$info.EnvironmentVariables['APPDATA'] = $work
$info.EnvironmentVariables['LOCALAPPDATA'] = $work
$p = [Diagnostics.Process]::Start($info)
if ($Observe) {
    if ($p.WaitForExit(20000)) { throw "$exe exited early ($($p.ExitCode))" }
    $p.Refresh()
    Write-Output "$exe $($p.MainWindowTitle)"
    try {
        Add-Type -AssemblyName System.Drawing
        Add-Type -Name GameWindow -Namespace GDS -MemberDefinition @'
        [System.Runtime.InteropServices.DllImport("user32.dll")]
        public static extern bool PrintWindow(IntPtr window, IntPtr dc, uint flags);
        [System.Runtime.InteropServices.DllImport("user32.dll")]
        public static extern bool GetClientRect(IntPtr window, out System.Drawing.Rectangle bounds);
'@ -ReferencedAssemblies System.Drawing.Primitives
        $bounds = [Drawing.Rectangle]::Empty
        $handle = $p.MainWindowHandle
        if (![GDS.GameWindow]::GetClientRect($handle,[ref]$bounds)) { throw "No game window" }
        $image = [Drawing.Bitmap]::new($bounds.Width,$bounds.Height)
        $graphics = [Drawing.Graphics]::FromImage($image)
        $dc = $graphics.GetHdc()
        try {
            if (![GDS.GameWindow]::PrintWindow($handle,$dc,3)) { throw "Capture failed" }
        } finally {
            $graphics.ReleaseHdc($dc)
            $graphics.Dispose()
        }
        $image.Save("$work/window.png",[Drawing.Imaging.ImageFormat]::Png)
        $image.Dispose()
    } finally {
        if (!$p.CloseMainWindow()) { throw "Could not close $exe" }
    }
}
$p.WaitForExit()
exit $p.ExitCode
