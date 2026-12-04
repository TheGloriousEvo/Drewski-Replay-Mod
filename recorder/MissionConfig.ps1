# Helpers for Install-Recorder.ps1. Preserve the source encoding and edit offsets.
function Read-MissionText([string]$Path) {
    $encoding = [Text.UTF8Encoding]::new($false,$true)
    $text = ''
    $bom = [byte[]]@()
    if ([IO.File]::Exists($Path)) {
        $bytes = [IO.File]::ReadAllBytes($Path)
        foreach ($candidate in @([Text.Encoding]::UTF32,[Text.Encoding]::Unicode,[Text.Encoding]::BigEndianUnicode,[Text.Encoding]::UTF8)) {
            $prefix = $candidate.GetPreamble()
            if ($bytes.Length -ge $prefix.Length -and [BitConverter]::ToString($bytes,0,$prefix.Length) -eq [BitConverter]::ToString($prefix)) {
                $encoding = $candidate; $bom = $prefix; break
            }
        }
        try { $text = $encoding.GetString($bytes,$bom.Length,$bytes.Length-$bom.Length) }
        catch { throw "Unsupported text encoding in $Path. Save the file as UTF-8 in your editor and retry." }
    }
    $nl = if ($text.Contains([string][char]10) -and !$text.Contains([string][char]13)) { [string][char]10 } else { [Environment]::NewLine }
    return [pscustomobject]@{ Text=$text; Encoding=$encoding; BOM=$bom; NewLine=$nl }
}
function Encode-Text($Source,[string]$Text) {
    return ,([byte[]]($Source.BOM + $Source.Encoding.GetBytes($Text)))
}
function Get-CodeMask([string]$Text) {
    # Replace comments and string literals with same-length whitespace. Directive
    # matches read their quoted argument from the original source.
    $ignored = '(?ms)/\*.*?\*/|//[^\r\n]*|"(?:[^"]|"")*"|''(?:[^'']|'''')*'''
    return [regex]::Replace($Text,$ignored,{param($m) [regex]::Replace($m.Value,'[^\r\n]',' ')})
}
function Get-CodeMatches([string]$Text,[string]$Pattern) {
    $mask = Get-CodeMask $Text
    foreach ($m in [regex]::Matches($Text,$Pattern)) {
        $offset = $m.Index
        while ($offset -lt $m.Index+$m.Length -and [char]::IsWhiteSpace($Text[$offset])) { $offset++ }
        if ($mask[$offset] -eq $Text[$offset]) { $m }
    }
}
function Add-Section([string]$File,[string]$Text,[int]$Start,[int]$Count) {
    if ($Count -le 0) { return }
    $offsets.Add([pscustomobject]@{ Start=$joined.Length; End=$joined.Length+$Count; Path=$File; Origin=$Start })
    [void]$joined.Append($Text,$Start,$Count)
}
function Expand-LocalConfig([string]$Path,[string[]]$Chain) {
    Assert-RegularPath $Path $root
    if ($Chain -contains $Path) { throw "Cyclic configuration include: $Path" }
    if ($Chain.Count -gt 64 -or $joined.Length -gt 32MB) { throw 'Mission configuration expansion limit reached. Inspect its includes.' }
    $source = Read-MissionText $Path
    $documents[$Path] = $source
    $cursor = 0
    foreach ($m in @(Get-CodeMatches $source.Text '(?im)^[ \t]*#\s*include\s+["<]([^">\r\n]+)[">][^\r\n]*')) {
        $ref = $m.Groups[1].Value.Replace('/','\')
        if ([IO.Path]::IsPathRooted($ref)) { continue } # Game/mod includes remain opaque.
        $next = [IO.Path]::GetFullPath([IO.Path]::Combine([IO.Path]::GetDirectoryName($Path),$ref))
        Assert-RegularPath $next $root
        $provided = Join-Path $root 'bellum\remoteExec.hpp'
        if (![IO.File]::Exists($next) -and $next -ine $provided) { continue }
        Add-Section $Path $source.Text $cursor ($m.Index-$cursor)
        if ($next -ieq $provided) {
            # Use the exact policy that will be installed, including on an upgrade.
            [void]$joined.AppendLine([IO.File]::ReadAllText((Join-Path $payload 'bellum\remoteExec.hpp')))
        } else { Expand-LocalConfig $next ($Chain+@($Path)) }
        $cursor = $m.Index+$m.Length
    }
    Add-Section $Path $source.Text $cursor ($source.Text.Length-$cursor)
}
function Find-Classes([string]$Mask,[string]$Name,[int]$First,[int]$Last) {
    $part = $Mask.Substring($First,$Last-$First)
    $pattern = '(?i)\bclass\s+'+[regex]::Escape($Name)+'\s*(?::[^{};]+)?\{'
    foreach ($m in [regex]::Matches($part,$pattern)) {
        # Ignore identically named nested classes, e.g. unrelated debug settings.
        $prefix=$part.Substring(0,$m.Index)
        if ([regex]::Matches($prefix,'\{').Count -ne [regex]::Matches($prefix,'\}').Count) { continue }
        $open = $First+$m.Index+$m.Length-1
        $depth=1; $close=$open+1
        while ($close -lt $Last) {
            if ($Mask[$close] -eq '{') { $depth++ }
            if ($Mask[$close] -eq '}') { $depth--; if (!$depth) { break } }
            $close++
        }
        if ($close -ge $Last) { throw "Unbalanced class $Name in the mission configuration." }
        [pscustomobject]@{ Open=$open; Close=$close }
    }
}
function Merge-RecorderPolicy {
    $description = Join-Path $root 'description.ext'
    $joined = [Text.StringBuilder]::new()
    $offsets = [Collections.Generic.List[object]]::new()
    $documents = @{}
    Expand-LocalConfig $description @()
    $mask = Get-CodeMask $joined.ToString()
    $policies = @(Find-Classes $mask 'CfgRemoteExec' 0 $mask.Length)
    if (!$policies.Count) {
        if ($mask -match '\bCfgRemoteExec\b') { throw 'The mission constructs CfgRemoteExec through a macro or import. Merge bellum\remoteExec.hpp into its active Functions policy and use an explicit local policy for automatic validation.' }
        Write-Output 'Using the existing game/mod remote execution policy. A server that supplies its own allowlist must allow the recorder functions.'
        return
    }
    if ($policies.Count -ne 1) { throw 'Several mission CfgRemoteExec definitions were found. Merge the two recorder functions into the active policy before installation.' }
    $policy = $policies[0]
    $functions = @(Find-Classes $mask 'Functions' ($policy.Open+1) $policy.Close)
    if ($functions.Count -gt 1) { throw 'Multiple Functions policies found. Make the active remote execution policy explicit first.' }
    $missing = @()
    $rules = [ordered]@{ BAR_fnc_receive=2; BAR_fnc_deliveryAck=1 }
    $policyText = $mask.Substring($policy.Open+1,$policy.Close-$policy.Open-1)
    if ($policyText -match '(?im)^\s*#\s*(if|include|else|endif|define)') { throw 'The remote execution policy contains conditional or unavailable includes. Use explicit local function definitions so the installer can verify both recorder routes.' }
    if ($functions.Count) {
        $scope = $functions[0]
        $body = $mask.Substring($scope.Open+1,$scope.Close-$scope.Open-1)
        if ($body -match '(?i)\bmode\s*=\s*([^;]+);' -and $Matches[1].Trim() -notin '1','2') { throw 'CfgRemoteExec blocks remote functions or sets mode through a macro. Set an explicit allowed mission policy before installing.' }
    } else { $scope=$policy }
    foreach ($name in $rules.Keys) {
        $defs = if ($functions.Count) { @(Find-Classes $mask $name ($scope.Open+1) $scope.Close) }
        if (@($defs | Where-Object {$_}).Count -gt 1) { throw "Duplicate remote execution definition: $name" }
        if ($defs) {
            $member = $mask.Substring($defs.Open+1,$defs.Close-$defs.Open-1)
            if ($member -notmatch '(?i)\ballowedTargets\s*=\s*(\d+)\s*;' -or [int]$Matches[1] -ne $rules[$name]) { throw "Existing $name policy needs allowedTargets = $($rules[$name]). It was left intact." }
        } else { $missing += "        class $name { allowedTargets = $($rules[$name]); jip = 0; };" }
    }
    if (!$missing.Count) { return }
    $section = $offsets | Where-Object { $_.Start -le $scope.Close -and $_.End -gt $scope.Close } | Select-Object -First 1
    if (!$section) { throw 'Cannot edit the active remote execution policy in a local file.' }
    $doc = $documents[$section.Path]
    $nl = $doc.NewLine
    $insert = $nl + ($missing -join $nl) + $nl
    if (!$functions.Count) { $insert = $nl + '    class Functions {' + $insert + '    };' + $nl }
    $relative = $section.Path.Substring($root.Length+1)
    $updated = $doc.Text.Insert($section.Origin + $scope.Close - $section.Start,$insert)
    Add-Change $relative (Encode-Text $doc $updated)
}
