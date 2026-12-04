[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ServerDirectory)
$ErrorActionPreference = 'Stop'
$server = (Get-Item -LiteralPath $ServerDirectory).FullName
if (!(Test-Path -LiteralPath (Join-Path $server 'arma3server_x64.exe') -PathType Leaf) -and
    !(Test-Path -LiteralPath (Join-Path $server 'arma3server.exe') -PathType Leaf)) {
    throw 'Select the folder containing the dedicated server executable arma3server_x64.exe.'
}
$root = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..')).FullName
if ((Split-Path $root -Leaf) -eq 'Support') { $root = Split-Path $root -Parent }
$source = (Resolve-Path -LiteralPath (Join-Path $root 'viewer\@DrewskiReplayMod')).Path
$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'viewer-hashes.json') -Raw | ConvertFrom-Json
$mod = Join-Path $server '@DrewskiReplayMod'
$keyDir = Join-Path $server 'keys'
$keyName = 'DrewskiReplayMod2026.bikey'
$key = Join-Path $keyDir $keyName
function Require-Hash($file,$hash) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-FileHash -LiteralPath $file).Hash -ne $hash) {
        throw "Different or missing file: $file. Preserve the old copy and retry with the complete matching viewer."
    }
}
function Reject-Link($path) {
    if ((Test-Path -LiteralPath $path) -and ((Get-Item -Force -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Choose an installation with ordinary files and folders. Found a link at $path"
    }
}
foreach ($row in $manifest) { Require-Hash (Join-Path $source $row.path) $row.sha256 }
Reject-Link $mod
Reject-Link $keyDir
Reject-Link $key
$keyHash = ($manifest | Where-Object { $_.path -eq "keys/$keyName" }).sha256
if (!$keyHash) { throw 'Bundled server key is missing from the integrity manifest.' }
if ([IO.File]::Exists($key)) { Require-Hash $key $keyHash }
$description=Join-Path $mod 'mod.cpp'
$replaceDescription=$false
if ([IO.Directory]::Exists($mod)) {
    Reject-Link $description
    $previousDescription='e07fd26dad2e31a1d115d27f97fd15b0b40d00be5301d59bfc5ab34e01c694c2'
    $replaceDescription=([IO.File]::Exists($description) -and (Get-FileHash -LiteralPath $description).Hash -eq $previousDescription)
    foreach ($row in $manifest) {
        if ($row.path -eq 'mod.cpp' -and $replaceDescription) {continue}
        Require-Hash (Join-Path $mod $row.path) $row.sha256
    }
    $known = @($manifest | ForEach-Object { ($_.path -replace '\\','/') })
    foreach ($addon in (Get-ChildItem -LiteralPath (Join-Path $mod 'addons') -File -Filter '*.pbo')) {
        if ("addons/$($addon.Name)" -notin $known) { throw "Existing viewer also loads $($addon.Name). Move the old mod folder before installing this one." }
    }
}
$stage = Join-Path $server ('.drewski-viewer-'+[guid]::NewGuid().ToString('N'))
$keyTmp = Join-Path $keyDir ('.drewski-key-'+[guid]::NewGuid().ToString('N'))
try {
    if ($replaceDescription) {
        $updated="$stage.cpp"
        $backup="$stage.previous"
        try {
            [IO.File]::Copy((Join-Path $source 'mod.cpp'),$updated,$false)
            Require-Hash $description $previousDescription
            [IO.File]::Replace($updated,$description,$backup)
        } finally { foreach ($temp in @($updated,$backup)) {if ([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}} }
    }
    if (![IO.Directory]::Exists($mod)) {
        [void][IO.Directory]::CreateDirectory($stage)
        foreach ($row in $manifest) {
            $dest = Join-Path $stage $row.path
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            [IO.File]::Copy((Join-Path $source $row.path),$dest,$false)
            Require-Hash $dest $row.sha256
        }
        [IO.Directory]::Move($stage,$mod)
        Write-Output "Installed signed mod in $mod"
    }
    if (![IO.File]::Exists($key)) {
        [void][IO.Directory]::CreateDirectory($keyDir)
        [IO.File]::Copy((Join-Path $source "keys/$keyName"),$keyTmp,$false)
        Require-Hash $keyTmp $keyHash
        [IO.File]::Move($keyTmp,$key)
    }
    Write-Output "Verified viewer files and public key. Add @DrewskiReplayMod to the server's regular mod preset."
} finally {
    if ([IO.File]::Exists($keyTmp)) { [IO.File]::Delete($keyTmp) }
    # Remove only files from this invocation's unique staging directory.
    if ([IO.Directory]::Exists($stage)) {
        foreach ($row in $manifest) {
            $file = Join-Path $stage $row.path
            if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
        }
        foreach ($sub in 'addons','keys') {
            $dir = Join-Path $stage $sub
            if ([IO.Directory]::Exists($dir)) { [IO.Directory]::Delete($dir,$false) }
        }
        [IO.Directory]::Delete($stage,$false)
    }
}
