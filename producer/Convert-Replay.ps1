[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$InputPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [ValidateRange(0,65535)][int]$Session = 0,
    [string]$GameDirectory,
    [switch]$RecoverDamagedRows,
    [string]$BankDirectory
)
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -ne 'Desktop') {
    throw 'Run Convert-Replay.ps1 with Windows PowerShell 5.1 or open Replay Studio.'
}
$source = (Get-Item -LiteralPath $InputPath).FullName
if (!(Test-Path -LiteralPath $source -PathType Leaf)) { throw 'Choose a recording file.' }
$destination = [IO.Path]::GetFullPath($OutputDirectory)
$node = (Get-Command node.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
$includedNode = Join-Path $PSScriptRoot '../runtime/node.exe'
if (Test-Path -LiteralPath $includedNode -PathType Leaf) { $node = (Resolve-Path -LiteralPath $includedNode).Path }
if (!$node) { throw 'Install Node.js 22 or later on the converting PC, or use the Windows release with Node included.' }
$version = & $node --version
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^v(\d+)\.' -or [int]$Matches[1] -lt 22) { throw 'Conversion requires Node.js 22 or later.' }

if ($source -match '\.pbo$') {
    if ($Session -gt 1) { throw 'A converted mission PBO contains one round.' }
    # Pass file paths as individual process arguments, including paths containing spaces.
    $arguments = @((Join-Path $PSScriptRoot 'portable/pack.cjs'),$source,'--out',$destination)
    if ($BankDirectory) { $arguments += @('--bank-dir',$BankDirectory) }
    & $node @arguments
    if ($LASTEXITCODE -ne 0) { throw 'Could not convert this PBO. Use a 3.6.5 producer PBO with its original bank. Already-portable replay PBOs can be installed directly.' }
    return
}
if ($source -notmatch '\.(rpt|rpt\.gz|aar\.gz|brl)$') { throw 'Choose a .rpt, .rpt.gz, .aar.gz, .brl or prepared .pbo file.' }

function Find-GameDirectory {
    param([string]$ExplicitPath)
    $candidates = @()
    if ($ExplicitPath) { $candidates += $ExplicitPath }
    else {
        foreach ($key in @('HKLM:\SOFTWARE\WOW6432Node\bohemia interactive\arma 3','HKLM:\SOFTWARE\bohemia interactive\arma 3')) {
            $location = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).main
            if ($location) { $candidates += $location }
        }
        $steam = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
        if (!$steam) { $steam = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Steam' }
        $libraries = @($steam)
        $manifest = Join-Path $steam 'steamapps/libraryfolders.vdf'
        if (Test-Path -LiteralPath $manifest -PathType Leaf) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($manifest),'"path"\s+"([^"]+)"')) {
                $libraries += $m.Groups[1].Value.Replace('\\','\')
            }
        }
        $candidates += $libraries | ForEach-Object { Join-Path $_ 'steamapps/common/Arma 3' }
    }
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $candidate 'Addons/anims_f_data.pbo') -PathType Leaf) {
            return (Get-Item -LiteralPath $candidate).FullName
        }
    }
    throw 'Choose your installed Arma 3 game folder. It should contain Addons\anims_f_data.pbo, which the producer reads to build replay animations.'
}

function Wait-Conversion($task, [string]$label) {
    $next = 0
    while (!$task.Work.IsCompleted) {
        if ($task.Clock.Elapsed.TotalSeconds -ge $next) {
            $amount = if ($task -is [Bellum.ReplayConverter]) {
                '{0:N0} / {1:N0} MiB' -f ($task.BytesRead/1MB),($task.TotalBytes/1MB)
            } else { '{0}%' -f $task.Percent }
            Write-Host "$label - $($task.Stage) - $amount"
            $next += 5
        }
        Start-Sleep -Milliseconds 150
    }
    $task.Finish()
}

$game = Find-GameDirectory $GameDirectory
& (Join-Path $PSScriptRoot 'rpt/Load-Converter.ps1')
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
$jobName = 'DrewskiReplay-' + [guid]::NewGuid().ToString('N')
$jobPath = Join-Path $tempRoot $jobName
$job = [IO.Directory]::CreateDirectory($jobPath).FullName
try {
    $inputRecording = $source
    if ($source -match '\.brl$') {
        $unpack = Join-Path $PSScriptRoot 'rpt/BellumArchive.exe'
        if (!(Test-Path -LiteralPath $unpack -PathType Leaf)) { throw 'For legacy .brl files, copy BellumArchive.exe from the original recorder distribution into producer\rpt or convert the server RPT directly.' }
        $inputRecording = Join-Path $job 'recording.rpt'
        & $unpack unpack $source $inputRecording
        if ($LASTEXITCODE -ne 0) { throw 'The legacy archive failed its integrity check.' }
    }
    if ($inputRecording -match '\.aar\.gz$') {
        $number = 1
        if ([IO.Path]::GetFileName($inputRecording) -match '_(\d+)\.aar\.gz$') { $number = [int]$Matches[1] }
        $rounds = @([pscustomobject]@{ Number = $number; File = $inputRecording })
    } else {
        $decoded = Join-Path $job 'decoded'
        $decoder = New-Object Bellum.ReplayConverter
        $decoder.RecoverDamagedRows = [bool]$RecoverDamagedRows
        $decoder.RequestedSession = $Session
        $decoder.Start($inputRecording,$decoded)
        try { Wait-Conversion $decoder 'Reading server log' } finally { $decoder.Cancel() }
        $rounds = @(Get-ChildItem -LiteralPath $decoded -Filter '*.aar.gz' -File | ForEach-Object {
            if ($_.Name -notmatch '_(\d+)\.aar\.gz$') { throw 'Unrecognized session filename from decoder.' }
            [pscustomobject]@{ Number = [int]$Matches[1]; File = $_.FullName }
        } | Sort-Object Number)
    }
    if (!$rounds.Count) { throw 'No recorder sessions were found. Use the RPT from the machine that hosted the recorded mission.' }
    if ($Session) {
        $found = $rounds.Number -join ', '
        $rounds = @($rounds | Where-Object { $_.Number -eq $Session })
        if (!$rounds.Count) { throw "Round $Session is missing from this file. Available rounds: $found" }
    }
    [IO.Directory]::CreateDirectory($destination) | Out-Null
    foreach ($round in $rounds) {
        Write-Host "Exporting round $($round.Number)"
        $stage = Join-Path $job ('session-' + $round.Number)
        $exporter = New-Object Bellum.MissionExporter
        $exporter.RecoverDamagedRows = [bool]$RecoverDamagedRows
        $exporter.Start($round.File,$stage,'')
        Wait-Conversion $exporter 'Building timeline'
        & $node (Join-Path $PSScriptRoot 'export.cjs') $exporter.Result $round.File $destination $stage $round.Number $game
        if ($LASTEXITCODE -ne 0) { throw "Round $($round.Number) failed verification or packaging. See the message above." }
        $ownedStage = [IO.Path]::GetFullPath($stage)
        if ([IO.Path]::GetDirectoryName($ownedStage) -eq $job -and [IO.Path]::GetFileName($ownedStage) -match '^session-\d+$') {
            Remove-Item -LiteralPath $ownedStage -Recurse -Force
        }
    }
} finally {
    $owned = [IO.Path]::GetFullPath($job)
    if ([IO.Path]::GetDirectoryName($owned) -eq $tempRoot -and [IO.Path]::GetFileName($owned) -ceq $jobName -and $jobName -match '^DrewskiReplay-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $owned -Recurse -Force
    }
}
