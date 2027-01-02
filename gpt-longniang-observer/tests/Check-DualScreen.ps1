# Offline geometry checks. No settings, usage reader or production windows.
param([string]$TestRoot=$PSScriptRoot)
$ErrorActionPreference='Stop'
$app=Split-Path $TestRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Windows.Forms,System.Drawing
. (Join-Path $app 'runtime\host-follow.ps1')
. (Join-Path $app 'runtime\observer-dock.ps1')
$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $app 'widget.ps1'),[ref]$null,[ref]$errors)
if($errors.Count){throw ($errors|Out-String)}
$fn=$ast.Find({param($n)$n-is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name-eq 'Get-WidgetPlacementFrame'},$true)
. ([ScriptBlock]::Create($fn.Extent.Text))
function Assert-Geometry($Actual,$Expected,$Label){
  if(($Actual-join ',')-ne ($Expected-join ',')){throw "$Label expected $Expected got $Actual"}
}
$sideBySide=[int[][]]@(@(-2560,0,0,1440,-2560,0,0,1392),@(0,0,2560,1440,0,0,2560,1392))
$stacked=[int[][]]@(@(0,-1080,1920,0,0,-1080,1920,-48),@(0,0,1920,1080,0,0,1920,1032))
$offset=[int[][]]@(@(-1600,200,0,1200,-1600,200,0,1152),@(0,0,1920,1080,0,0,1920,1032))
$b=[int[]]@(198,248,364,414)
Assert-Geometry ([GptWidgetHostFollower]::DockArea($sideBySide,-310,978,$b)) @(-2560,0,2560,1392) 'negative X at bottom'
Assert-Geometry ([GptWidgetHostFollower]::DockArea($stacked,200,-332,$b)) @(0,-1080,1920,1032) 'vertical seam with taskbar'
Assert-Geometry ([GptWidgetHostFollower]::DockArea($offset,-150,-233,$b)) @(0,0,1920,1032) 'exposed edge on taller screen'
Assert-Geometry ([GptWidgetHostFollower]::DockArea($offset,-150,120,$b)) @(-1600,0,1920,1032) 'crossable overlap'
$parts=[GptWidgetHostFollower]::VisibleParts($sideBySide,-700,10,700,1392,-310,978,378,428)
Assert-Geometry $parts @(0,0,310,414,310,0,378,414) 'full visible span across seam'
Assert-Geometry ([GptWidgetHostFollower]::VisibleParts($stacked,100,-600,1200,600,200,-332,378,428)) @(0,0,378,284,0,332,378,428) 'exclude taskbar pixels'
Assert-Geometry ([GptWidgetHostFollower]::VisibleParts($offset,-50,250,240,600,-150,120,378,428)) @(100,130,150,428,150,130,378,428) 'clip both pieces to host'

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class GptWidgetNative {
 public struct Rect {public int Left,Top,Right,Bottom;}
 public static int X;
 public static void GetWindowRect(IntPtr h,out Rect r){r=new Rect{Left=X,Right=X+378,Top=978,Bottom=1406};}
 [DllImport("gdi32.dll")] public static extern IntPtr CreateRectRgn(int left,int top,int right,int bottom);
 [DllImport("gdi32.dll")] public static extern bool PtInRegion(IntPtr r,int x,int y);
 [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr r);
 [DllImport("user32.dll")] public static extern int GetWindowRgn(IntPtr hwnd,IntPtr r);
}
'@
# Exercise the actual SetWindowRgn call on an unshown, disposable test HWND.
$window=[Windows.Window]::new()
$hwnd=[Windows.Interop.WindowInteropHelper]::new($window).EnsureHandle()
$follower=[GptWidgetHostFollower]::new($hwnd)
$region=[GptWidgetNative]::CreateRectRgn(0,0,0,0)
try{
  $setClip=$follower.GetType().GetMethod('SetClip',[Reflection.BindingFlags]'NonPublic,Instance')
  $null=$setClip.Invoke($follower,(,$parts))
  if(![GptWidgetNative]::GetWindowRgn($hwnd,$region) -or ![GptWidgetNative]::PtInRegion($region,309,320) -or ![GptWidgetNative]::PtInRegion($region,311,320) -or [GptWidgetNative]::PtInRegion($region,311,414)){throw 'Invalid native seam clip'}
}finally{$null=[GptWidgetNative]::DeleteObject($region);$follower.Dispose();$window.Close()}
Write-Output 'PASS: negative, stacked and staggered monitors, taskbar and host clipping, hidden HWND region union'

function Get-WidgetPlacementDpi {1.0}
function Get-WidgetCharacterPixelBounds($dpi){return $script:b}
function Set-Facing {}
function Tick-Widget {}
$script:widgetHandle=[intptr]::Zero
$script:obsSnap=$true;$script:obsMotion=$false
$script:displayScale=1.0;$script:anchorHeight=428
$script:followHost=$true
$frame=@{Left=-900;Top=0;Right=900;Bottom=1392}
# Use the captured geometry only if this deployment actually has the test layout.
$actual=[GptWidgetHostFollower]::Displays()
if($actual.Length-eq 2 -and ($actual[0]-join ',')-eq ($sideBySide[0]-join ',') -and ($actual[1]-join ',')-eq ($sideBySide[1]-join ',')){
  foreach($x in @(-365,-310,-282,-280,-195,-150)){
    $area=Get-ObserverDropArea $frame $b $x 978
    Assert-Geometry @($area.Left,$area.Right) @(-900,900) "host span at $x"
    Assert-Geometry (Get-ObserverDragPosition $frame 1 $x 978) @($x,978) "drag without pull at $x"
    Assert-Geometry (Get-ObserverEdges $area $b 1 $x 978) @('free','bottom') "seam not snapped at $x"
  }
  Assert-Geometry (Get-ObserverEdges $area $b 1 -1098 978) @('left','bottom') 'outside host corner'
  $script:followHost=$false
  foreach($case in @(@(-310,2,-198),@(-250,-2,-364))){
    [GptWidgetNative]::X=$case[0]
    Lock-ObserverDrop ([Drawing.Point]::new($case[1],1300))
    Assert-Geometry @($script:desktopLeft,$script:obsDockX,$script:obsDockY) @($case[2],'free','bottom') 'pointer chooses destination before sprite center'
    Assert-Geometry (Get-WidgetPlacementFrame).Left $(if($case[1]-gt 0){0}else{-2560}) 'no snap back at next tick'
  }
  Assert-Geometry (Get-ObserverEdges (Get-WidgetPlacementFrame) $b 1 -2758 978) @('left','bottom') 'outside desktop corner'
  Write-Output 'PASS: installed dual layout, smooth bottom drag both ways, pointer-first release, next frame, external snaps'
}
