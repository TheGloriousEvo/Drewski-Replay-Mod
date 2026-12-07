param([Parameter(Mandatory)][string]$ServerLog,[Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
& "$PSScriptRoot/../../producer/rpt/Load-Converter.ps1"
$reader=New-Object Bellum.ReplayConverter
$reader.Start((Get-Item -LiteralPath $ServerLog).FullName,[IO.Path]::GetFullPath($Output))
$reader.Finish()
