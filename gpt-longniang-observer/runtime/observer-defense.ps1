# Defense uses its own click count. The original three-tap dialogue resets
# its counter as it speaks, and the quota bubble has an independent lifetime.
$script:dragonAssets=Join-Path (Split-Path $PSScriptRoot -Parent) 'assets'
$script:dragonWords=Get-Content -LiteralPath (Join-Path $script:dragonAssets 'white-replies.json') -Raw -Encoding UTF8 | ConvertFrom-Json
# Preserve semantic breaks even in short sentences. The widget validates
# the preferred size against the active WPF font before accepting it.
foreach($caption in (Get-Content -LiteralPath (Join-Path $script:dragonAssets 'white-caption-layouts.json') -Raw -Encoding UTF8 | ConvertFrom-Json)){
  $script:quoteLayoutMap[$caption.text]=$caption.display
  $script:quoteLayoutHints[$caption.display]=@{fontSize=32;width=236}
}
$script:def=[pscustomobject]@{
  Hits=0; Last=0L; Until=0L; Pose=''; Peek=0L; RetreatAt=0L; Dots=0L; Tail=''; TailId=''; StageText=$false
  Base=$null; Atlas=$null; Hit=$null; Meter=$null; Flash=$null; Fx=$null; Bar=$null; Timer=$null
  PairIndex=@{}; WasAudible=$false; Press=$null; NextDue=0L
}
function Get-DragonNow {return [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()}
function Get-DragonLine([string]$Kind){
  $id=$script:characterId
  $bank=$script:dragonWords.$id
  if($bank){return Get-ObserverDraw ("dragon.$id.$Kind") $bank.$Kind}
  if($Kind -eq 'again'){return Get-ObserverDraw 'dragon.other' @('就看一眼。还真没走。','你倒是挺闲。','不接待。')}
  return Get-ObserverDraw 'dragon.common' $script:obsLines.common
}
function Get-DragonPair {
  $id=$script:characterId
  $bank=$script:dragonWords.$id
  if(!$bank){return @('看清楚了？','这叫拒绝。')}
  $index=[int]$script:def.PairIndex[$id]
  $script:def.PairIndex[$id]=($index+1)%$bank.cover.Count
  return $bank.cover[$index]
}
function Set-DragonBase {
  $script:def.Base=@{image=$script:bitmap;pixels=$script:alphaPixels;stride=$script:alphaStride}
  $script:def.Atlas=$null
  # The caller rebuilds the face cache after installing the new base image.
  if($script:def.Until){$script:def.Pose='cover'}
}
function Get-DragonSprite([int]$slot){
  if(!$script:def.Atlas){
    $asset=Join-Path $script:dragonAssets ($script:characterId+'-cover.png')
    $sheet=Read-WidgetCharacterImage $asset
    if($sheet.PixelWidth -ne 800 -or $sheet.PixelHeight -ne 400){throw 'Invalid defensive sprite sheet'}
    $script:def.Atlas=$sheet
  }
  $x=if($slot -eq -8){400}else{0}
  $crop=[Windows.Media.Imaging.CroppedBitmap]::new($script:def.Atlas,[Windows.Int32Rect]::new($x,0,400,400))
  $crop.Freeze()
  return $crop
}
function Sync-DragonLayout {
  if(!$script:def.Hit){return}
  $g=$script:ui.Girl
  $left=[Windows.Controls.Canvas]::GetLeft($g);$top=[Windows.Controls.Canvas]::GetTop($g)
  foreach($item in @($script:def.Hit,$script:def.Fx)){
    [Windows.Controls.Canvas]::SetLeft($item,$left)
    [Windows.Controls.Canvas]::SetTop($item,$top)
  }
  $script:def.Hit.Width=$g.Width;$script:def.Hit.Height=$g.Height
  $script:def.Fx.RenderTransform=[Windows.Media.ScaleTransform]::new(($g.Width/208),($g.Height/208))
}
function Set-DragonHitMode {
  $music=[bool]$script:widgetMusic.Enabled
  if($script:def.Hit){
    $script:def.Hit.Visibility=if($music){'Collapsed'}else{'Visible'}
    $script:ui.Girl.IsHitTestVisible=$music
  }
}
function Initialize-Dragon {
  Set-DragonBase
  # Only this stationary layer receives normal clicks. Keep it before the menu
  # button in the z-order. WM_NCHITTEST tests its original alpha silhouette.
  $u=$script:ui;$root=$u.Root
  $h=[Windows.Shapes.Rectangle]::new()
  $h.Fill=[Windows.Media.BrushConverter]::new().ConvertFromString('#01000000')
  $h.Cursor=[Windows.Input.Cursors]::Hand
  $h.ToolTip='戳一下看额度，连戳十下试试。拖动调整位置，右键设置。'
  $script:def.Hit=$h
  $root.Children.Insert($root.Children.IndexOf($u.MenuButton),$h)
  $fx=[Windows.Controls.Canvas]::new()
  $fx.Width=208;$fx.Height=208;$fx.IsHitTestVisible=$false
  $meter=[Windows.Controls.Canvas]::new()
  $meter.Visibility='Collapsed'
  $meter.Effect=[Windows.Media.Effects.DropShadowEffect]::new()
  $meter.Effect.Color=[Windows.Media.Colors]::White;$meter.Effect.ShadowDepth=0;$meter.Effect.BlurRadius=4
  for($k=0;$k -lt 10;$k++){
    $a=(202+13.6*$k)*[Math]::PI/180
    $b=$a+10.2*[Math]::PI/180
    $pt=[Windows.Point]::new((104+110*[Math]::Cos($a)),(105+110*[Math]::Sin($a)))
    $end=[Windows.Point]::new((104+110*[Math]::Cos($b)),(105+110*[Math]::Sin($b)))
    $fig=[Windows.Media.PathFigure]::new();$fig.StartPoint=$pt
    $seg=[Windows.Media.ArcSegment]::new($end,[Windows.Size]::new(110,110),0,$false,'Clockwise',$true)
    $fig.Segments.Add($seg)
    $geom=[Windows.Media.PathGeometry]::new();$geom.Figures.Add($fig);$geom.Freeze()
    $p=[Windows.Shapes.Path]::new();$p.Data=$geom;$p.Stroke='#9462DF';$p.StrokeThickness=5
    $p.StrokeStartLineCap='Round';$p.StrokeEndLineCap='Round'
    $null=$meter.Children.Add($p)
  }
  $null=$fx.Children.Add($meter);$script:def.Meter=$meter
  $flash=[Windows.Markup.XamlReader]::Parse('<Canvas xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="208" Height="208" Opacity="0" RenderTransformOrigin=".5,.5"><Path Data="M 5,47 L 24,61 M 2,67 L 17,71" Stroke="#9355DE" StrokeThickness="5" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/><Path Data="M 200,39 L 184,57 M 206,61 L 191,68" Stroke="#FDB337" StrokeThickness="5" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/></Canvas>')
  $flash.RenderTransform=[Windows.Media.ScaleTransform]::new(1,1)
  $null=$fx.Children.Add($flash);$script:def.Flash=$flash;$script:def.Fx=$fx
  $root.Children.Insert($root.Children.IndexOf($u.MenuButton),$fx)
  $bar=[Windows.Controls.Border]::new();$bar.Width=3.5;$bar.Height=39;$bar.CornerRadius=[Windows.CornerRadius]::new(2)
  $bar.Background='#9C7EE7';$bar.IsHitTestVisible=$false;$bar.Visibility='Collapsed'
  [Windows.Controls.Canvas]::SetTop($bar,65.5)
  $null=$u.Bubble.Children.Add($bar);$script:def.Bar=$bar
  Sync-DragonLayout;Set-DragonHitMode
  $script:def.Timer=[Windows.Threading.DispatcherTimer]::new([Windows.Threading.DispatcherPriority]::Input)
  $script:def.Timer.Add_Tick({param($s,$e)
    $s.Stop();$script:def.NextDue=0L
    try{Sync-DragonTime (Get-DragonNow);Schedule-DragonBeat}catch{Write-ObserverError $_}
  })
}
function Set-DragonBubble {
  $d=$script:def
  if(!$d.Bar){return $false}
  $on=($d.Until -gt 0 -and !$script:collapsed -and $script:bubbleMode -eq 'quote')
  $d.Bar.Visibility=if($on){'Visible'}else{'Collapsed'}
  if(!$on){return $false}
  Restore-WidgetOriginalColors
  [Windows.Controls.Canvas]::SetLeft($d.Bar,$(if($script:side -eq 'left'){269.0}else{37.5}))
  foreach($name in 'BubbleShape','Tail','TailNear'){
    $script:ui[$name].Fill='#F2EDFF';$script:ui[$name].Stroke='#9677DE'
  }
  $script:ui.QuoteText.Foreground='#412675'
  return $true
}
function Start-DragonFlash {
  if(!$script:obsMotion){return}
  $f=$script:def.Flash
  Start-ObserverTrack $f ([Windows.UIElement]::OpacityProperty) 680 @(@(0,0),@(.31,1),@(1,0)) $false
  foreach($prop in [Windows.Media.ScaleTransform]::ScaleXProperty,[Windows.Media.ScaleTransform]::ScaleYProperty){
    Start-ObserverTrack $f.RenderTransform $prop 680 @(@(0,.84),@(.31,1),@(1,1.13)) $false
  }
}
function Set-DragonPress([bool]$Down){
  if(!$script:def.Press -or !$script:obsMotion){return}
  $sy=[Windows.Media.ScaleTransform]::ScaleYProperty
  $sx=[Windows.Media.ScaleTransform]::ScaleXProperty
  $p=$script:def.Press
  $x=$p.ScaleX;$y=$p.ScaleY
  $p.ScaleX=if($Down){1.04}else{1.0}
  $p.ScaleY=if($Down){.91}else{1.0}
  if($Down){
    Start-ObserverTrack $p $sx 88 @(@(0,$x),@(1,1.04)) $false
    Start-ObserverTrack $p $sy 88 @(@(0,$y),@(1,.91)) $false
  }else{
    Start-ObserverTrack $p $sx 209 @(@(0,$x),@(.56,.994),@(1,1)) $false
    Start-ObserverTrack $p $sy 209 @(@(0,$y),@(.56,1.012),@(1,1)) $false
  }
}
function Schedule-DragonBeat {
  $d=$script:def
  if(!$d.Timer){return}
  $next=if($d.Hits){$d.Last+830L}elseif($d.Dots){$d.Dots}elseif($d.Peek){$d.Peek}
        elseif($d.RetreatAt){[Math]::Min([long]$d.RetreatAt,[long]$d.Until)}else{$d.Until}
  if($d.NextDue -eq $next){return}
  $d.Timer.Stop();$d.NextDue=$next
  if($next){
    $d.Timer.Interval=[TimeSpan]::FromMilliseconds([Math]::Max(1L,[long]($next-(Get-DragonNow))))
    $d.Timer.Start()
  }
}
function Clear-DragonHits {
  $d=$script:def
  $d.Hits=0;$d.Last=0L
  if($d.Meter){$d.Meter.Visibility='Collapsed'}
  $script:obsCombo=0;$script:obsLastPoke=0
}
function Cancel-DragonSpeech([switch]$KeepPose) {
  $d=$script:def
  $d.Dots=0L;$d.Peek=0L;$d.RetreatAt=0L
  $d.Tail='';$d.TailId='';$d.StageText=$false
  Stop-ObserverReply
  $script:obsPendingText=$null
  if($KeepPose){return}
  if($d.Until -and $d.Pose -eq 'peek'){
    $d.Pose='cover'
    Tick-ObserverFace
  }
  Schedule-DragonBeat
}
function Start-DragonRetort([long]$Start){
  # Only a spoken reply exposes her. Keep the independent idle deadline.
  $d=$script:def
  $d.Dots=0L;$d.Peek=0L;$d.Tail='';$d.TailId=''
  $d.RetreatAt=$Start+3800L
  $script:sceneDeadline=$d.RetreatAt
  if($d.Pose -ne 'peek'){
    $d.Pose='peek'
    Tick-ObserverFace
  }
  Schedule-DragonBeat
}
function Say-Dragon([string]$Line){
  Stop-ObserverReply
  $script:obsFirstTap=$false
  $script:obsPendingText=$Line
  Show-Quote
  if(!$script:obsMotion){Set-BubbleState}
}
function Sync-DragonTime([long]$Now){
  $d=$script:def
  if($d.Hits -and ($Now -lt $d.Last -or $Now-$d.Last -ge 830)){Clear-DragonHits}
  if(!$d.Until){return}
  # Expiry wins over overdue subtitles after sleep, visibility changes or blocking dialogs.
  if($Now -ge $d.Until){
    $speaking=(!$script:collapsed -and $script:bubbleMode -eq 'quote')
    # The logical timeout is immediate. A visible release is visual only,
    # cannot extend defense, and is interruptible by the next tap.
    $script:spring.Release=($script:obsMotion -and $script:window.IsVisible -and !$script:widgetMusic.Enabled -and !$script:drag -and $Now-$d.Until -lt 1500)
    $d.Until=0L;$d.Peek=0L;$d.Pose=''
    Cancel-DragonSpeech;Clear-DragonHits
    $script:obsPokeUntil=0L;$script:motionKey=''
    Tick-ObserverFace
    if($speaking){
      if($script:window.IsVisible -and $script:soundOn -and $script:soundVolume -gt 0 -and !$script:context.IsOpen){
        Say-Dragon '我出来透气。别误会。'
      }else{Hide-Quota}
    }
    if($script:obsEvery -and $script:obsNext -le $Now){Reset-ObserverWardrobe}
    Schedule-DragonBeat
    return
  }
  if($d.RetreatAt){
    if($script:collapsed -or $script:bubbleMode -ne 'quote'){
      Cancel-DragonSpeech
    }elseif($Now -ge $d.RetreatAt -or !$script:window.IsVisible){
      Hide-Quota
    }
    return
  }
  if(!$d.Peek){return}
  if($d.StageText -and $d.WasAudible -and (!$script:soundOn -or $script:soundVolume -le 0)){
    Cancel-DragonSpeech
    if(!$script:collapsed -and $script:bubbleMode -eq 'quote'){Hide-Quota}
  }
  if($d.StageText -and ($script:collapsed -or $script:bubbleMode -ne 'quote' -or !$script:window.IsVisible -or $d.TailId -ne $script:characterId)){
    Cancel-DragonSpeech
  }
  if(!$d.Peek){return}
  if($Now -ge $d.Peek){
    $late=$Now-$d.Peek
    $line=$d.Tail
    $play=($d.StageText -and $line -and $late -lt 3800)
    Cancel-DragonSpeech -KeepPose
    if($play){Say-Dragon $line}else{Schedule-DragonBeat}
  }elseif($d.Dots -and $Now -ge $d.Dots){
    $d.Dots=0L
    if($d.StageText -and $script:obsMotion){Say-Dragon '……'}
    Schedule-DragonBeat
  }
}
function Touch-Dragon([long]$Now,[switch]$BreakChain){
  $d=$script:def
  Sync-DragonTime $Now
  if($BreakChain){
    Clear-DragonHits
    if($script:obsQueuedText){Stop-ObserverReply}
  }
  if($d.Until){$d.Until=$Now+60000L}
  Schedule-DragonBeat
}
function Register-DragonInput {
  # Class handlers are limited to WPF windows on this widget's dispatcher.
  # The gallery, usage window, settings and their context menus all count.
  $mouse=[Windows.Input.MouseButtonEventHandler]{
    param($sender,$e)
    try{
      $avatar=$e.OriginalSource -eq $script:def.Hit -and $e.ChangedButton -eq 'Left'
      Touch-Dragon (Get-DragonNow) -BreakChain:(!$avatar)
    }catch{Write-ObserverError $_}
  }
  $keys=[Windows.Input.KeyEventHandler]{param($sender,$e)Touch-Dragon (Get-DragonNow) -BreakChain}
  $wheel=[Windows.Input.MouseWheelEventHandler]{param($sender,$e)Touch-Dragon (Get-DragonNow) -BreakChain}
  foreach($type in [Windows.Window],[Windows.Controls.ContextMenu]){
    [Windows.EventManager]::RegisterClassHandler($type,[Windows.UIElement]::PreviewMouseDownEvent,$mouse,$true)
    [Windows.EventManager]::RegisterClassHandler($type,[Windows.UIElement]::PreviewKeyDownEvent,$keys,$true)
    [Windows.EventManager]::RegisterClassHandler($type,[Windows.UIElement]::PreviewMouseWheelEvent,$wheel,$true)
  }
}
function Start-DragonDefense([long]$Now){
  $d=$script:def
  Clear-DragonHits;Cancel-DragonSpeech
  if($script:obsPokeTimer){$script:obsPokeTimer.Stop()}
  $script:obsPokeUntil=0L
  $pair=Get-DragonPair
  $d.Until=$Now+60000L;$d.Pose='cover'
  $d.Peek=$Now+[Math]::Max(1560,($pair[0].Length*157))
  $d.Dots=0L
  if($script:obsMotion){$d.Dots=$d.Peek;$d.Peek+=410L}
  $d.WasAudible=$script:soundOn -and $script:soundVolume -gt 0
  $d.Tail=$pair[1];$d.TailId=$script:characterId;$d.StageText=$true
  $script:motionKey=''
  Tick-ObserverFace;Start-DragonFlash;Say-Dragon $pair[0]
  Schedule-DragonBeat
}
function Invoke-DragonClick {
  $now=Get-DragonNow
  $d=$script:def
  Touch-Dragon $now
  if($d.Until){
    if($script:collapsed -or $script:bubbleMode -eq 'completion'){
      Cancel-DragonSpeech
      $script:obsFirstTap=$false
      Show-Quota
    }elseif($script:bubbleTapAdvance -and $script:bubbleMode -eq 'quote'){
      Hide-Quota
    }else{
      Cancel-DragonSpeech -KeepPose
      Say-Dragon (Get-DragonLine 'again')
    }
    Schedule-DragonBeat
    return
  }
  $d.Last=$now;$d.Hits++
  if($d.Hits -ge 10){Start-DragonDefense $now;return}
  Schedule-DragonBeat
  if($d.Hits -le 3){
    Invoke-ObserverPoke
    Click-Character
    return
  }
  $d.Meter.Visibility='Visible'
  for($i=0;$i -lt $d.Meter.Children.Count;$i++){
    $d.Meter.Children[$i].Opacity=if($i -lt $d.Hits){1.0}else{.23}
  }
  # Leave both warnings in place between milestones; never let a queued
  # ordinary response (the quota's 320 ms grace period) speak over them.
  if($d.Hits -eq 5){Say-Dragon '手，拿开。'}
  if($d.Hits -eq 8){Say-Dragon '第八下。你选的。'}
}
function Suspend-DragonSpeech {
  Clear-DragonHits;Cancel-DragonSpeech
  Stop-SpriteBlend
  $script:spring.Release=$false;$script:spring.ReleasingUntil=0L
  if(!$script:collapsed -and $script:bubbleMode -eq 'quote'){Hide-Quota}
  Schedule-DragonBeat
}
