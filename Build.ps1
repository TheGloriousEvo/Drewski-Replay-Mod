[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$csc = Join-Path $framework 'csc.exe'
if (!(Test-Path -LiteralPath $csc)) { throw 'Install the Windows .NET Framework 4.x desktop components first.' }
$references = @('PresentationCore.dll','PresentationFramework.dll','WindowsBase.dll') | ForEach-Object { '/reference:' + (Join-Path "$framework\WPF" $_) }
$temp = Join-Path $PSScriptRoot ("app-" + [guid]::NewGuid().ToString('N') + ".exe")
try {
    & $csc /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 /reference:System.Xaml.dll /reference:System.Windows.Forms.dll @references "/resource:$PSScriptRoot\app\Theme.xaml,theme.xaml" "/out:$temp" "$PSScriptRoot\app\ReplayTools.cs"
    if ($LASTEXITCODE -ne 0) { throw 'Desktop app compilation failed.' }
    $dest = Join-Path $PSScriptRoot 'Drewski Replay Tools.exe'
    if ([IO.File]::Exists($dest)) {
        $old = "$temp.previous"
        [IO.File]::Replace($temp,$dest,$old)
        [IO.File]::Delete($old)
    } else { [IO.File]::Move($temp,$dest) }
    Write-Output "Built $dest"
} finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
