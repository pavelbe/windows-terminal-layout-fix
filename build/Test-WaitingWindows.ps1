#Requires -Version 7.4
# Exercise a verified portable candidate on an interactive Windows desktop.
# Test Ctrl+Alt+J routing via a private chord and disposable Windows processes.
# Only this script's own temporary instances exercise a paused UI and a crash.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$ReceiptSha256,
    [switch]$Run
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Use an interactive Windows desktop.' }
$base = [IO.Path]::GetFullPath($PackageDirectory)
if ($base -notmatch '^[A-Za-z]:\\') { throw 'Use a local candidate.' }
$receipt = Join-Path $base 'package-receipt.json'
if ((Get-FileHash -LiteralPath $receipt).Hash -ine $ReceiptSha256) { throw 'Unexpected receipt.' }
$items = (Get-Content -LiteralPath $receipt -Raw | ConvertFrom-Json).files
$runtime = Join-Path $base 'terminal-1.25.3551.0'
foreach ($name in '.portable', 'WindowsTerminal.exe', 'TerminalApp.dll', 'Microsoft.Terminal.Control.dll') {
    if ($name -notin $items.path) { throw "Missing $name in package inventory." }
}
foreach ($item in $items) {
    $relative = $item.path
    if ($relative -notmatch '^[\w.{}-]+(\\[\w.{}-]+)*$' -or
        $relative -match '(^|\\)(settings|\.+|[^\\]*\.)(\\|$)') { throw 'Unexpected runtime path.' }
    if ((Get-FileHash -LiteralPath (Join-Path $runtime $relative)).Hash -ine $item.sha256) {
        throw "Unexpected runtime bytes in $relative"
    }
}
$version = (Get-Item -LiteralPath (Join-Path $runtime 'WindowsTerminal.exe')).VersionInfo.ProductVersion
if ($version -notmatch '^1\.25\.3551\.0-local-layoutfix-attn(13|14|15|16|17|18|19)$') {
    throw "No waiting group fixture for $version."
}
$generation = $Matches[1]
if (-not $Run) {
    Write-Output "Verified $($items.Count) files. Use -Run to open disposable windows."
    exit 0
}

# Dispatch only to the hidden controller of a verified fixture. No keyboard events.
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class LFGroup {
    public static string Marker;
    delegate bool Visitor(IntPtr w, IntPtr data);
    [DllImport("user32.dll")] static extern bool EnumWindows(Visitor cb, IntPtr data);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr w);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr w);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr w, int state);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr w,IntPtr after,int x,int y,int width,int height,uint flags);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr GetProp(IntPtr w,string key);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr w,StringBuilder text,int n);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool PostMessage(IntPtr w,uint msg,IntPtr wp,IntPtr lp);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr w, uint flags);
    [StructLayout(LayoutKind.Sequential)] struct Rect { public int x,y,r,b; }
    static void Check(IntPtr w,uint pid) {
        if(w==IntPtr.Zero || GetWindowThreadProcessId(w,out uint id)==0 || id!=pid)
            throw new Exception("Test window no longer owned");
    }
    public static long Mark(IntPtr w,uint pid) {
        Check(w,pid);
        return (long)GetProp(w,Marker);
    }
    public static string Title(IntPtr w,uint pid) {
        Check(w,pid);
        var b = new StringBuilder(240);
        GetWindowText(w,b,b.Capacity);
        return b.ToString();
    }
    public static IntPtr Find(uint pid,string tag) {
        IntPtr found=IntPtr.Zero;
        EnumWindows((w,data)=>{
            if (GetWindowThreadProcessId(w,out uint id)!=0 && id==pid &&
                (tag=="" ? Mark(w,pid)!=0 : IsWindowVisible(w) && Title(w,pid).Contains(tag))) {
                found=w;
                return false;
            }
            return true;
        },IntPtr.Zero);
        return found;
    }
    public static string Position(IntPtr w,uint pid) {
        Check(w,pid);
        if(!GetWindowRect(w,out Rect r))throw new Exception("No bounds");
        return String.Format("{0},{1},{2},{3},{4}",r.x,r.y,r.r,r.b,IsIconic(w));
    }
    public static IntPtr Monitor(IntPtr w,uint pid) {
        Check(w,pid);
        return MonitorFromWindow(w,2);
    }
    public static void Move(IntPtr w,uint pid,int x,int y) {
        Check(w,pid);
        if(!SetWindowPos(w,IntPtr.Zero,x,y,0,0,1|4|16))throw new Exception("Cannot move test window");
    }
    public static void Activate(IntPtr w,uint pid,bool minimize) {
        Check(w,pid);
        if(minimize){ShowWindow(w,6);return;}
        if(IsIconic(w)) ShowWindow(w,9);
        SetForegroundWindow(w);
    }
    public static void Press(IntPtr w,uint pid,int index,int key) {
        Check(w,pid);
        if((Mark(w,pid)&1)==0 || !PostMessage(w,0x0312,(IntPtr)index,(IntPtr)((key<<16)|7)))
            throw new Exception("Test hotkey not delivered");
    }
    [DllImport("kernel32.dll")] static extern IntPtr OpenThread(uint access,bool inherit,uint thread);
    [DllImport("kernel32.dll")] static extern uint GetProcessIdOfThread(IntPtr thread);
    [DllImport("kernel32.dll")] static extern uint SuspendThread(IntPtr thread);
    [DllImport("kernel32.dll")] static extern uint ResumeThread(IntPtr thread);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    public static bool DelayedPress(IntPtr holder,uint owner,IntPtr peer,uint pid,IntPtr goal,uint target,int ms) {
        Check(peer,pid);
        Check(goal,target);
        if (owner==pid || pid==target || Mark(peer,pid)==0 || (Mark(holder,owner)&1)==0)
            throw new Exception("Expected three different fixtures");
        uint tid = GetWindowThreadProcessId(peer,out uint actual);
        if(actual!=pid)throw new Exception("Changed fixture");
        IntPtr thread = OpenThread(0x0802,false,tid); // query limited information + suspend/resume
        if(thread==IntPtr.Zero) throw new Exception("Test thread unavailable");
        try {
            if(GetProcessIdOfThread(thread)!=pid || SuspendThread(thread)==uint.MaxValue)
                throw new Exception("Cannot pause test thread");
            try {
                if(!PostMessage(holder,0x0312,IntPtr.Zero,(IntPtr)((0x87<<16)|7)))
                    throw new Exception("Cannot signal test holder");
                System.Threading.Thread.Sleep(ms);
                return GetForegroundWindow()==goal;
            } finally {
                if(ResumeThread(thread)==uint.MaxValue) throw new Exception("Cannot resume test thread");
            }
        } finally { CloseHandle(thread); }
    }
}
'@
Add-Type -AssemblyName System.Windows.Forms
[LFGroup]::Marker = "Terminal.LF.Waiting.$generation"
$oldDpi = [LFGroup]::SetThreadDpiAwarenessContext([IntPtr](-4))
$root = Join-Path ([IO.Path]::GetTempPath()) ('lf-wait-' + [guid]::NewGuid().ToString('N'))
$stem = Join-Path $root "WT-Layout-Fix-1.25.3551.0-lf-attn$generation"
$dirs = @{ A="$stem\terminal-1.25.3551.0"; B="$stem-dual\Left"; C="$stem-dual\Right"; D="$root\outside" }
$clients = @{}
$controllers = @{}
$windows = @{}
$clock = [Diagnostics.Stopwatch]::StartNew()
$null = [IO.Directory]::CreateDirectory($root)

function Wait-For([scriptblock]$Condition, [string]$Label, [int]$TimeoutMs = 4000) {
    $limit = $clock.ElapsedMilliseconds + $TimeoutMs
    do {
        if (& $Condition) { return }
        Start-Sleep -Milliseconds 25
    } while ($clock.ElapsedMilliseconds -lt $limit)
    throw "Timeout waiting for $Label"
}
function Get-ClientId([string]$Role) {
    $child = $clients[$Role]
    $child.Refresh()
    if ($child.HasExited -or $child.Path -ine "$($dirs[$Role])\WindowsTerminal.exe") { throw "Lost fixture $Role" }
    return $child.Id
}
function Get-Holders {
    foreach ($role in 'A','B','C') {
        if ($clients.ContainsKey($role) -and !$clients[$role].HasExited -and $controllers[$role]) {
            if (([LFGroup]::Mark($controllers[$role], (Get-ClientId $role)) -band 1) -eq 1) { $role }
        }
    }
}
function Send-Jump([int]$Index = 0, [int]$Key = 0x87) {
    $holders = @(Get-Holders)
    if ($holders.Count -ne 1) { throw "Expected one test holder, got $holders" }
    $role = $holders[0]
    [LFGroup]::Press($controllers[$role], (Get-ClientId $role), $Index, $Key)
}
function Set-Front([string]$Name) {
    $id = Get-ClientId $Name.Substring(0,1)
    # Establish the starting window using Terminal's own named-window
    # handoff. No command line is sent during the jump being measured.
    $role = $Name.Substring(0,1)
    $number = [int]$Name.Substring(1)
    $first = "$role$($number -band 2)"
    $tab = if ($number -eq 1) { 1 } else { 0 }
    $dir = $dirs[$role]
    $setup = Start-Process -FilePath "$dir\WindowsTerminal.exe" -WorkingDirectory $dir -PassThru `
        -ArgumentList "-w LF-$first focus-tab -t $tab"
    if (!$setup.WaitForExit(8000) -or $setup.ExitCode -ne 0) { throw "Setup failed $Name" }
    Wait-For { [LFGroup]::GetForegroundWindow() -eq $windows[$Name] } "fixture foreground $Name"
    Start-Sleep -Milliseconds 180
}
function Assert-Front([string]$Pane) {
    $role = $Pane.Substring(0,1)
    $id = Get-ClientId $role
    $handle = $windows[$Pane]
    try {
        Wait-For { [LFGroup]::GetForegroundWindow() -eq $handle -and [LFGroup]::Title($handle,$id).Contains("LF-$Pane") } $Pane 1800
    } catch {
        # Report only fixture titles. A timeout with another app in front
        # cannot establish which test pane the shortcut selected.
        $front = [LFGroup]::GetForegroundWindow()
        $actual = 'outside the test windows'
        foreach ($key in $windows.Keys) {
            if ($front -eq $windows[$key]) {
                $activeId = Get-ClientId $key.Substring(0,1)
                $actual = [LFGroup]::Title($front,$activeId)
                break
            }
        }
        Write-Output "Expected $Pane, foreground was $actual"
        throw
    }
}
function Test-Jump([string]$Pane) {
    $begin = $clock.ElapsedMilliseconds
    Send-Jump
    Assert-Front $Pane
    Write-Output "PASS $Pane foreground and selected in $($clock.ElapsedMilliseconds - $begin) ms"
    Start-Sleep -Milliseconds 100
}
function Get-Layout {
    foreach ($key in @('A0','B0','C0','D0')) {
        [LFGroup]::Position($windows[$key], (Get-ClientId $key.Substring(0,1)))
    }
}
function Set-Waits([string[]]$Names) {
    $all = @($windows.Keys | Where-Object { !$clients[$_.Substring(0,1)].HasExited })
    foreach ($pane in $all) {
        [IO.File]::WriteAllText("$root\$pane.request", $(if ($pane -in $Names) {'4'} else {'0'}))
    }
    Wait-For {
        foreach ($pane in $all) {
            if (!(Test-Path -LiteralPath "$root\$pane.done") -or
                [IO.File]::ReadAllText("$root\$pane.done") -ne [IO.File]::ReadAllText("$root\$pane.request")) { return $false }
        }
        return $true
    } 'isolated wait state'
    Start-Sleep -Milliseconds 400
}
function Start-FixtureWindow([string]$Role, [switch]$Split) {
    $dir = $dirs[$Role]
    $exe = "$dir\WindowsTerminal.exe"
    if (!$Split) {
        foreach ($item in $items) {
            $file = Join-Path $dir $item.path
            $null = [IO.Directory]::CreateDirectory((Split-Path $file))
            [IO.File]::Copy((Join-Path $runtime $item.path),$file,$false)
            if ((Get-FileHash -LiteralPath $file).Hash -ine $item.sha256) { throw 'Copy mismatch' }
        }
        $null = [IO.Directory]::CreateDirectory("$dir\settings")
        $guid = '{' + [guid]::NewGuid().ToString() + '}'
        $config = @{
            defaultProfile=$guid; firstWindowPreference='defaultProfile'; windowingBehavior='useNew'
            disableAnimations=$true; confirmCloseAllTabs=$false; showTerminalTitleInTitlebar=$true
            profiles=@{list=@(@{name='Test'; guid=$guid; commandline='cmd.exe /d'; bellStyle='none'; closeOnExit='always'})}
        }
        # Give the outsider the very same chord. Its path must still exclude it.
        $config.actions = @(@{id='User.Wait'; command=@{
            action='globalSummon'; desktop='any'; monitor='any'; toggleVisibility=$false; waitingPane=$true
        }})
        $config.keybindings = @(@{id='User.Wait'; keys='ctrl+alt+shift+f24'})
        $config | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath "$dir\settings\settings.json"
    }
    $n = if ($Split) { 2 } else { 0 }
    $first = "$Role$n"
    $last = "$Role$($n+1)"
    $second = if ($Split) { 'split-pane -V' } else { 'new-tab' }
    $shell = '"{0}\pane.exe"' -f $root
    $arg = "-w LF-$first --size 84,12 new-tab $shell $first ; $second $shell $last"
    $proc = Start-Process -FilePath $exe -WorkingDirectory $dir -ArgumentList $arg -PassThru
    if (!$Split) {
        $clients[$Role] = $proc
        # The process can exist before Windows exposes the image path.
        Wait-For {
            $proc.Refresh()
            if ($proc.HasExited) { throw "Early exit of $Role with code $($proc.ExitCode)" }
            $proc.Path -ieq $exe
        } "image path of $Role" 8000
    } elseif (!$proc.WaitForExit(15000) -or $proc.ExitCode -ne 0) { throw 'Second window handoff failed' }
    $id = Get-ClientId $Role
    Wait-For { (Test-Path "$root\$first.ready") -and (Test-Path "$root\$last.ready") -and
               [LFGroup]::Find($id,"LF-$last") -ne [IntPtr]::Zero } "startup $last" 22000
    $handle = [LFGroup]::Find($id,"LF-$last")
    $windows[$first] = $handle
    $windows[$last] = $handle
    if (!$Split) {
        $controllers[$Role] = [LFGroup]::Find($id,'')
        if (($Role -eq 'D') -ne ($controllers[$Role] -eq [IntPtr]::Zero)) { throw "Membership mismatch $Role" }
    }
    Write-Output "Ready $Role PID $id ($first, $last)"
}
try {
    # A bounded, lightweight console client per pane. The inbox .NET Framework
    # compiler builds it in this fixture only. No shell profiles are loaded.
    Set-Content -LiteralPath "$root\pane.cs" -Value @'
using System;
using System.IO;
using System.Threading;
using System.Runtime.InteropServices;
class Pane {
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int what);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h,out uint mode);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h,uint mode);
    static void Main(string[] args) {
        string name=args[0],root=AppDomain.CurrentDomain.BaseDirectory;
        string pane=Path.Combine(root,name);
        IntPtr output=GetStdHandle(-11);
        uint mode;
        if(!GetConsoleMode(output,out mode) || !SetConsoleMode(output,mode|4))return;
        Console.Title="LF-"+name;
        File.WriteAllText(pane+".ready","ready");
        string sent="";
        for(int i=0;i<3000 && !File.Exists(root+"stop") && !File.Exists(root+"stop-"+name[0]);i++) {
            try {
                if(File.Exists(pane+".request")){
                    string s=File.ReadAllText(pane+".request");
                    if((s=="0" || s=="4") && s!=sent) {
                        Console.Write("\x1b]9;4;"+s+";50\x1b\\");
                        Console.Out.Flush();
                        File.WriteAllText(pane+".done",s);
                        sent=s;
                    }
                }
            } catch(IOException) { }
            Thread.Sleep(80);
        }
    }
}
'@
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe "/out:$root\pane.exe" "$root\pane.cs"
    if ($LASTEXITCODE -ne 0) { throw 'Fixture compile failed' }
    foreach ($role in 'B','C','A','D') { Start-FixtureWindow $role }
    if ((@(Get-Holders) -join '') -ne 'B') { throw 'Left must own the temporary chord' }
    $screens = @([Windows.Forms.Screen]::AllScreens)
    if ($screens.Count -ge 2) {
        $ordered = @($screens | Sort-Object { $_.Bounds.Left })
        [LFGroup]::Move($windows['B0'],(Get-ClientId 'B'),$ordered[0].WorkingArea.Left+50,$ordered[0].WorkingArea.Top+50)
        [LFGroup]::Move($windows['C0'],(Get-ClientId 'C'),$ordered[-1].WorkingArea.Left+50,$ordered[-1].WorkingArea.Top+50)
        if ([LFGroup]::Monitor($windows['B0'],(Get-ClientId 'B')) -eq [LFGroup]::Monitor($windows['C0'],(Get-ClientId 'C'))) {
            throw 'Test windows stayed on the same monitor'
        }
        Write-Output 'PASS different monitors'
    } else { Write-Output 'SKIP second monitor unavailable' }
    Set-Waits @('D0') # Only the unrelated copy waits.
    foreach ($name in 'B1','C1','D1') {
        Set-Front $name
        $before = @(Get-Layout) -join '/'
        Send-Jump
        Start-Sleep -Milliseconds 580
        $expected = if ($name -eq 'D1') { 'B1' } else { $name }
        Assert-Front $expected
        if ((@(Get-Layout) -join '/') -ne $before) { throw "Unexpected move or minimize $name" }
        Write-Output "PASS empty $name -> $expected, same bounds and minimize state"
    }
    Set-Waits @('C0')
    Set-Front 'B1'
    $monitor = [LFGroup]::Monitor($windows['C0'],(Get-ClientId 'C'))
    [LFGroup]::Activate($windows['C0'],(Get-ClientId 'C'),$true)
    Start-Sleep -Milliseconds 300
    Send-Jump -Index 1
    Send-Jump -Key 0x86
    Start-Sleep -Milliseconds 450
    Assert-Front 'B1'
    Test-Jump 'C0'
    if ([LFGroup]::Monitor($windows['C0'],(Get-ClientId 'C')) -ne $monitor) { throw 'Unexpected monitor change' }
    Write-Output 'PASS invalid IDs/chord ignored, sole remote wait restored in place'
    foreach ($pause in 120,600) {
        Set-Front 'B1'
        $early = [LFGroup]::DelayedPress($controllers.B,(Get-ClientId 'B'),$controllers.A,(Get-ClientId 'A'),
                                        $windows.C0,(Get-ClientId 'C'),$pause)
        if ($pause -eq 600 -and !$early) { throw 'Silent peer blocked navigation' }
        Assert-Front 'C0'
        Start-Sleep -Milliseconds 250
        Assert-Front 'C0'
        Write-Output "PASS paused peer for $pause ms, target active before resume = $early"
    }
    foreach ($role in 'A','B','C') { Start-FixtureWindow $role -Split }
    Set-Waits @('A0','A1','A2','A3','B0','B1','B2','B3','C0','C1','C2','C3')
    Set-Front 'C2'
    Assert-Front 'C3'
    Set-Front 'D1'
    Test-Jump 'C3'
    foreach ($round in 1,2) {
        foreach ($role in 'A','B','C') {
            foreach ($n in 0..3) { Test-Jump "$role$n" }
        }
        Write-Output "PASS full round $round"
    }
    # End only the verified disposable holder. This bypasses its normal release.
    $null = Get-ClientId 'B'
    $begin = $clock.ElapsedMilliseconds
    $clients.B.Kill()
    if (!$clients.B.WaitForExit(7000)) { throw 'Holder did not exit' }
    Wait-For { @(Get-Holders).Count -eq 1 } 'automatic takeover' 4000
    Write-Output "PASS takeover by $(Get-Holders) in $($clock.ElapsedMilliseconds - $begin) ms"
    Test-Jump 'A0'
    $holder = @(Get-Holders)[0]
    $other = if ($holder -eq 'A') { 'C' } else { 'A' }
    $path = "$($dirs[$holder])\settings\settings.json"
    $original = [IO.File]::ReadAllText($path)
    [IO.File]::WriteAllText($path, $original.Replace('shift+f24','shift+f23'))
    Wait-For { [LFGroup]::Mark($controllers[$other],(Get-ClientId $other)) -band 1 } 'reload takeover' 6500
    [IO.File]::WriteAllText($path, $original)
    Wait-For { @(Get-Holders).Count -eq 1 -and @(Get-Holders)[0] -eq $other } 'loaded original chord' 6500
    Test-Jump 'A1'
    Write-Output 'PASS settings reload, transfer and rejoin'
    [IO.File]::WriteAllText("$root\stop-$other",'stop')
    if (!$clients[$other].WaitForExit(12000)) { throw 'Orderly exit failed' }
    Wait-For { (@(Get-Holders) -join '') -eq $holder } 'normal exit takeover'
    Set-Front 'D1'
    Send-Jump
    Wait-For { [LFGroup]::GetForegroundWindow() -in @($windows[$holder+'0'],$windows[$holder+'2']) } 'remaining member'
    Write-Output "PASS normal release and navigation by last member $holder"
} catch {
    Write-Output "FAIL $($_.Exception.Message) at $($_.ScriptStackTrace)"
    throw
} finally {
    [IO.File]::WriteAllText("$root\stop",'stop')
    $live = @()
    foreach ($child in $clients.Values) {
        if (!$child.WaitForExit(15000)) { $live += $child.Id }
    }
    $null = [LFGroup]::SetThreadDpiAwarenessContext($oldDpi)
    if ($live.Count) { throw "Fixture still open: $live. Kept $root" }
    Remove-Item -LiteralPath $root -Recurse -Force
}
