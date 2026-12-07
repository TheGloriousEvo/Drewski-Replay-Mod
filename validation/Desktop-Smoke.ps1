[CmdletBinding()]
param([string]$Recording,[string]$GameDirectory,[string]$Workspace=[IO.Path]::GetTempPath(),[string]$ToolkitDirectory)
$ErrorActionPreference='Stop'
if ($PSVersionTable.PSEdition -ne 'Desktop' -or [threading.thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Run with powershell.exe -STA -File validation\Desktop-Smoke.ps1.' }
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
$root=(Get-Item (Join-Path $PSScriptRoot '..')).FullName
$fixtureRoot=$root
if ($ToolkitDirectory) {$root=(Get-Item -LiteralPath $ToolkitDirectory).FullName}
$exe=Join-Path $root 'Drewski Replay Tools.exe'
$assembly=[Reflection.Assembly]::LoadFrom($exe)
$window=[Activator]::CreateInstance($assembly.GetType('Drewski.Replay.Studio'),$true)
$scope=[Reflection.BindingFlags]'NonPublic,Instance'
function Field($name){$window.GetType().GetField($name,$scope).GetValue($window)}
function Set-Box($key,$value){$editors=Field 'editors';if (!$editors.ContainsKey($key)){throw "Missing input $key"};$editors[$key].Text=$value}
function Click($name){
    $panel=Field 'page'
    $queue=New-Object System.Collections.Queue
    $queue.Enqueue($panel)
    while($queue.Count){
        $next=$queue.Dequeue()
        if($next -is [Windows.Controls.Button] -and $next.Content -eq $name){
            if(!$next.IsEnabled){throw "$name is disabled."}
            $next.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
            return
        }
        if($next -is [Windows.DependencyObject]){foreach($c in [Windows.LogicalTreeHelper]::GetChildren($next)){if($c -is [Windows.DependencyObject]){$queue.Enqueue($c)}}}
    }
    throw "Could not locate $name."
}
function Done($message){
    $t=[Diagnostics.Stopwatch]::StartNew()
    while((Field 'running')){
        if($t.Elapsed.TotalMinutes -gt 12){throw 'Job timed out.'}
        [void]$window.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::Background)
        Start-Sleep -Milliseconds 25
    }
    $s=(Field 'status').Text
    if(!$s.StartsWith($message)){throw ("Unexpected status: "+$s+[environment]::NewLine+(Field 'log').Text)}
    Write-Output $s
}
$run=Join-Path ([IO.Path]::GetFullPath($Workspace)) ("Toolkit smoke & QA "+[guid]::NewGuid().ToString('N'))
$mission=Join-Path $run "Operator's Demo.VR"
[void][IO.Directory]::CreateDirectory($mission)
[IO.File]::Copy((Join-Path $fixtureRoot 'viewer\tests\RecorderProbe.VR\mission.sqm'),(Join-Path $mission 'mission.sqm'))
$original='diag_log "Existing mission";'
[IO.File]::WriteAllText((Join-Path $mission 'init.sqf'),$original)
$modOutput=Join-Path $run 'mods'
Set-Box 'recorderModDest' $modOutput
Click 'Build server addon';Done 'Server recorder built.'
if (!(Test-Path -LiteralPath (Join-Path $modOutput '@DrewskiReplayRecorder\addons\dr_recorder.pbo'))) {throw 'Recorder addon missing.'}
$mp=Join-Path $run 'MPMissions'
Set-Box 'mission' (Join-Path $mission 'mission.sqm');Set-Box 'packDest' $mp
Click 'Check mission';Done 'Mission check finished.'
Click 'Install recorder';Done 'Recorder installed.'
Click 'Install recorder';Done 'Recorder installed.'
if(![IO.File]::ReadAllText((Join-Path $mission 'init.sqf')).Contains($original)){throw 'Original mission content changed.'}
Click 'Install and export PBO';Done 'Server mission exported.'
$packed=Join-Path $mp "Operator's Demo.VR.pbo"
if(!(Test-Path -LiteralPath $packed)){throw 'Server mission missing.'}
Click 'Install and export PBO';Done 'Server mission exported.'
# Browse and click through each task in memory; use disposable destinations for every write.
$window.Page(1);Click 'Custom folder';Set-Box 'custom' (Join-Path $run 'export')
if($Recording){
    Set-Box 'input' ((Get-Item -LiteralPath $Recording).FullName)
    Click 'Round and legacy options'
    if($GameDirectory){Set-Box 'game' $GameDirectory}
    Click 'Convert and export';Done 'Conversion finished.'
    $pbo=@(Get-ChildItem -LiteralPath (Join-Path $run 'export') -Filter '*.pbo')[0]
    if(!$pbo){throw 'No playable PBO produced.'}
    $window.Page(2);Set-Box 'finished' $pbo.FullName;Set-Box 'custom' (Join-Path $run 'watch')
    Click 'Install replay';Done 'Replay installed.'
    if((Get-FileHash -LiteralPath $pbo.FullName).Hash -ne (Get-FileHash -LiteralPath (Join-Path $run "watch\$($pbo.Name)")).Hash){throw 'Viewer installation changed PBO.'}
}
$window.Page(2)
$server=Join-Path $run 'server'
[void][IO.Directory]::CreateDirectory($server)
[IO.File]::WriteAllBytes((Join-Path $server 'arma3server_x64.exe'),[byte[]]@())
Set-Box 'server' $server;Click 'Copy mod and key';Done 'Server files are in place.'
Click 'Copy mod and key';Done 'Server files are in place.'
if(!(Test-Path -LiteralPath (Join-Path $server 'keys\DrewskiReplayMod2026.bikey'))){throw 'Missing server key.'}
$window.Page(3);Click 'Troubleshooting'
$window.Preview((Join-Path $run 'screens'))
$window.Close()
Write-Output "PASS. Test files: $run"
