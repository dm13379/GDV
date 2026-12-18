param(
    [ValidateSet('dev','dist')][string[]]$Mode = @('dev','dist'),
    [string]$Tool,
    [string[]]$ToolArguments = @()
)
$ErrorActionPreference = 'Stop'
$root = (Get-Item "$PSScriptRoot/../..").FullName
$reports = "$root/reports"
$provider = 'Microsoft-Windows-Kernel-'

function Read-Trace($path, $processId) {
    $query = "*[System[Execution[@ProcessID=$processId]] or EventData[Data[@Name='ProcessID']=$processId or Data[@Name='ParentProcessID']=$processId or Data[@Name='PID']=$processId]]"
    $files = [Collections.Generic.List[string]]::new()
    $images = [Collections.Generic.List[string]]::new()
    $network = [Collections.Generic.List[object]]::new()
    $children = [Collections.Generic.List[int]]::new()
    $start = $null
    $end = $null
    foreach ($event in (Get-WinEvent -Path $path -Oldest -FilterXPath $query)) {
        if ($event.ProviderName -eq "${provider}File") {
            if ($event.Id -eq 12 -and $event.ProcessId -eq $processId) {
                $files.Add($event.Properties[-1].Value)
            }
            continue
        }
        $fields = @{}
        foreach ($item in ([xml]$event.ToXml()).Event.EventData.Data) {
            $fields[$item.Name] = $item.InnerText
        }
        if ($event.ProviderName -eq "${provider}Network") {
            # Network events can be emitted on behalf of another process.
            if ($fields.PID -eq "$processId") {
                $network.Add(@{time=$event.TimeCreated.ToString('o'); id=$event.Id; data=$fields})
            }
        } elseif ($event.ProviderName -eq "${provider}Process") {
            if ($event.Id -eq 1 -and $fields.ParentProcessID -eq "$processId") {
                $children.Add([int]$fields.ProcessID)
            }
            if ($fields.ProcessID -ne "$processId") { continue }
            switch ($event.Id) {
                1 { $start = $fields }
                2 { $end = $fields }
                5 { $images.Add($fields.ImageName) }
            }
        }
    }
    [pscustomobject]@{
        pid = $processId
        start = $start
        end = $end
        images = @($images | Sort-Object -Unique)
        opens = @($files | Sort-Object -Unique)
        network = $network.ToArray()
    }
    foreach ($child in $children) { Read-Trace $path $child }
}

function Invoke-Observation($name) {
    $session = "GDS-$(New-Guid)"
    $work = "$reports/$session"
    New-Item -ItemType Directory -Path $work -Force | Out-Null
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.UseShellExecute = $false
    $info.EnvironmentVariables['APPDATA'] = $work
    $info.EnvironmentVariables['LOCALAPPDATA'] = $work
    $info.WorkingDirectory = $work
    if ($Tool) {
        $info.FileName = (Get-Command node.exe).Source
        $info.WorkingDirectory = $root
        $info.Arguments = (@($Tool) + $ToolArguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    } else {
        $base = $root
        if ($name -eq 'dev') {
            $info.FileName = "$root/runtime/love.exe"
            $info.Arguments = '"' + $root + '/project"'
        } else {
            $base = "$root/dist"
            $info.FileName = "$base/game_dev_studio.exe"
        }
        if (Test-Path "$base/mods") { Copy-Item "$base/mods" $work -Recurse }
    }

    $report = [ordered]@{
        executable = $info.FileName
        arguments = $info.Arguments
        profile = $work
        steamRegistry = (Test-Path 'HKCU:/Software/Valve/Steam') -or (Test-Path 'HKLM:/Software/WOW6432Node/Valve/Steam')
        steamServices = @(Get-Service -Name 'Steam*' | Select-Object Name,Status)
        steamProcesses = @(Get-Process -Name 'steam*' | Select-Object ProcessName,Id)
        activeInterfaces = @([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
            Where-Object { $_.OperationalStatus -eq 'Up' -and $_.NetworkInterfaceType -ne 'Loopback' } |
            Select-Object -ExpandProperty Name)
    }
    $trace = "$work/session.etl"
    "${provider}File 0x80","${provider}Process 0x50","${provider}Network 0x30" |
        Set-Content "$work/providers.txt" -Encoding ASCII
    try {
        logman.exe start $session -ets -o $trace -pf "$work/providers.txt"
        if ($LASTEXITCODE) { throw 'ETW start failed. Run in an elevated console.' }
        try {
            $p = [Diagnostics.Process]::Start($info)
            if (!$Tool -and !$p.WaitForExit(20000)) {
                $p.Refresh()
                $report.title = $p.MainWindowTitle
                $report.requestedClose = $p.CloseMainWindow()
                if (!$p.WaitForExit(15000)) {
                    $report.forcedExit = $true
                    $p.Kill()
                }
            }
            $p.WaitForExit()
            $report.exitCode = $p.ExitCode
        } finally {
            logman.exe stop $session -ets
            if ($LASTEXITCODE) { throw "ETW stop failed: $session" }
        }
        $report.processes = @(Read-Trace $trace $p.Id)
    } finally {
        if (Test-Path -LiteralPath $trace) { Remove-Item -LiteralPath $trace }
    }
    $observed = $report.processes
    $report.references = @($observed | ForEach-Object { $_.opens + $_.images } | Where-Object { $_ -match 'steam|workshop|773580' })
    $output = "$reports/observe-$name.json"
    $report | ConvertTo-Json -Depth 9 | Set-Content $output -Encoding UTF8
    Write-Output $output
    if ($p.ExitCode -ne 0 -or (!$Tool -and (!$report.requestedClose -or $report.title -notlike '*Game Dev Studio*')) -or
        $report.references.Count -or
        @($observed | Where-Object { $_.network.Count -or !$_.start -or !$_.end -or !$_.images.Count }).Count -or !$observed[0].opens.Count) {
        throw "Review trace: $output"
    }
}

if ($Tool) {
    Invoke-Observation ([IO.Path]::GetFileNameWithoutExtension($Tool))
} else {
    foreach ($name in $Mode) { Invoke-Observation $name }
}
