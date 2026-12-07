param([Parameter(Mandatory)][string]$InputLog,[Parameter(Mandatory)][string]$Baseline,[Parameter(Mandatory)][string]$Destination,[int]$MinimumChannels=0)
$ErrorActionPreference='Stop'
if(Test-Path -LiteralPath $Destination){throw 'Use a new, empty destination path.'}
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot/../producer/Convert-Replay.ps1" -InputPath $InputLog -OutputDirectory $Destination
if($LASTEXITCODE){throw 'Replay conversion failed'}
& node "$PSScriptRoot/compare-replays.cjs" $Baseline $Destination $MinimumChannels
if($LASTEXITCODE){throw 'Replay regression detected'}
