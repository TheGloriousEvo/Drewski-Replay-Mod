[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$NodeArchive,[string]$LegacyArchiveReader)
$ErrorActionPreference='Stop'
$root=(Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName
$name='node-v24.22.3-win-x64'
$expected='e612af99f626ab415ea225af6bce5c971feb448cb5cae250bb1c3fa50c5f7d9f'
if ((Get-FileHash -LiteralPath $NodeArchive).Hash -ne $expected) {throw "Expected the original $name.zip from nodejs.org. Its SHA-256 did not match."}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=[IO.Compression.ZipFile]::OpenRead((Get-Item -LiteralPath $NodeArchive).FullName)
$runtime=Join-Path $root 'runtime'
[void][IO.Directory]::CreateDirectory($runtime)
try {
    foreach ($pair in @(@('node.exe','node.exe'),@('LICENSE','NODE-LICENSE.txt'))) {
        $entry=$zip.GetEntry("$name/$($pair[0])")
        if ($null -eq $entry) {throw "Expected $($pair[0]) in the upstream distribution."}
        $file=Join-Path $runtime $pair[1]
        $tmp=Join-Path $runtime ([guid]::NewGuid().ToString('N')+'.tmp')
        try {
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$tmp)
            if ([IO.File]::Exists($file)) {
                if ((Get-FileHash -LiteralPath $file).Hash -ne (Get-FileHash -LiteralPath $tmp).Hash) {throw "Different existing runtime file at $file"}
            } else { [IO.File]::Move($tmp,$file) }
        } finally { if ([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)} }
    }
} finally {$zip.Dispose()}
if ($LegacyArchiveReader) {
    $hash='ACA7BEA363A727DDB80FA13217239EA92FF5831756417CB6031FDF74BDE23D23'
    if ((Get-FileHash -LiteralPath $LegacyArchiveReader).Hash -ne $hash) { throw 'Unrecognized legacy BRL reader.' }
    $dest=Join-Path $root 'producer\rpt\BellumArchive.exe'
    if ([IO.File]::Exists($dest)) { if ((Get-FileHash -LiteralPath $dest).Hash -ne $hash){throw 'A different archive reader already exists.'} }
    else { [IO.File]::Copy((Get-Item -LiteralPath $LegacyArchiveReader).FullName,$dest,$false) }
}
Write-Output 'Portable runtime ready.'
