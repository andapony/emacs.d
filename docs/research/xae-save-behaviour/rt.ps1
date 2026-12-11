<#
Runs one experiment against XaeRoundTrip.sln in a fresh headless XAE:
  rt.ps1 <experiment>   dot-sources exp\<experiment>.ps1 with $dte, $sys and helpers in scope.
Skeleton from athanor's controls/xae/xae.ps1.
#>
param([Parameter(Mandatory, Position = 0)][string]$Experiment,
      [string]$Solution = 'C:\src\twincat-dev\XaeRoundTrip\XaeRoundTrip.sln',
      [string]$ProgId = 'TcXaeShell.DTE.17.0', [string]$Share = '\\Mac\cetos')
$ErrorActionPreference = 'Stop'
$clock = [Diagnostics.Stopwatch]::StartNew()
function Step([string]$msg) { Write-Host ("== {0,6:F1}s  {1}" -f $clock.Elapsed.TotalSeconds, $msg) }
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
[ComImport, Guid("00000016-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IOleMessageFilter {
    [PreserveSig] int HandleInComingCall(int dwCallType, IntPtr hTaskCaller, int dwTickCount, IntPtr lpInterfaceInfo);
    [PreserveSig] int RetryRejectedCall(IntPtr hTaskCallee, int dwTickCount, int dwRejectType);
    [PreserveSig] int MessagePending(IntPtr hTaskCallee, int dwTickCount, int dwPendingType);
}
public class RetryFilter : IOleMessageFilter {
    [DllImport("Ole32.dll")] static extern int CoRegisterMessageFilter(IOleMessageFilter newFilter, out IOleMessageFilter oldFilter);
    public static void Register() { IOleMessageFilter old; CoRegisterMessageFilter(new RetryFilter(), out old); }
    public static void Revoke() { IOleMessageFilter old; CoRegisterMessageFilter(null, out old); }
    int IOleMessageFilter.HandleInComingCall(int t, IntPtr h, int c, IntPtr i) { return 0; }
    int IOleMessageFilter.RetryRejectedCall(IntPtr h, int ticks, int type) { return (type == 2 && ticks < 120000) ? 100 : -1; }
    int IOleMessageFilter.MessagePending(IntPtr h, int c, int t) { return 2; }
}
'@
$tcLib = 'C:\Windows\Microsoft.NET\assembly\GAC_MSIL\TCatSysManagerLib\v4.0_3.4.0.0__180016cd49e5e8c3\TCatSysManagerLib.dll'
Add-Type -Path $tcLib
Add-Type -ReferencedAssemblies $tcLib -TypeDefinition @'
using TCatSysManagerLib;
public static class Plc {
    public static string Decl(object o) { return ((ITcPlcDeclaration)o).DeclarationText; }
    public static void SetDecl(object o, string s) { ((ITcPlcDeclaration)o).DeclarationText = s; }
    public static string Impl(object o) { return ((ITcPlcImplementation)o).ImplementationText; }
    public static void SetImpl(object o, string s) { ((ITcPlcImplementation)o).ImplementationText = s; }
    public static string Xml(object o) { return ((ITcXmlDocument)o).DocumentXml; }
}
'@
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'run with -STA' }
if (-not (Test-Path 'Z:\scratch-xae-roundtrip')) { net use Z: $Share | Out-Null }
$root = 'Z:\scratch-xae-roundtrip\XaeRT'
$prj = 'TIPC^XaeRT^XaeRT Project'
function Item([string]$path) { , $sys.LookupTreeItem("$prj^Objects^$path") }
function Hash([string]$f) { (Get-FileHash -Algorithm SHA1 (Join-Path $root "Objects\$f")).Hash.Substring(0, 10) }
function Hashes { Get-ChildItem "$root\Objects" | ForEach-Object { "{0} {1}" -f (Hash $_.Name), $_.Name } }
$dte = $null; $xaePid = $null
try {
    [RetryFilter]::Register()
    Step 'starting XAE'
    $before = @(Get-Process TcXaeShell -ErrorAction SilentlyContinue | ForEach-Object Id)
    $dte = New-Object -ComObject $ProgId
    $dte.SuppressUI = $true; $dte.MainWindow.Visible = $false; $dte.UserControl = $false
    $xaePid = Get-Process TcXaeShell | Where-Object { $_.Id -notin $before } | Select-Object -First 1 -ExpandProperty Id
    Write-Host "##xae pid $xaePid"
    Step "opening $Solution"
    $dte.Solution.Open($Solution)
    $sys = $dte.Solution.Projects.Item(1).Object
    Step "experiment $Experiment"
    . "$PSScriptRoot\exp\$Experiment.ps1"
    Step 'done'
} catch {
    Step "failed: $($_.Exception.Message)"; Write-Host $_.ScriptStackTrace
} finally {
    if ($dte) { Step 'closing XAE'; try { $dte.Quit() } catch { Write-Host "Quit: $($_.Exception.Message)" }
        if ($xaePid) { Wait-Process -Id $xaePid -Timeout 30 -ErrorAction SilentlyContinue } }
    [RetryFilter]::Revoke()
    Step 'exit'
}
