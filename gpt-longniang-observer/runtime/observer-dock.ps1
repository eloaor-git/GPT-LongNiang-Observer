# Position the visible sprite in physical pixels; the transparent canvas is free
# to cross the edge. The sprite's baseline is independent of the bubble.
function Initialize-ObserverDock{
  $script:obsMotion=$settings.observerMotion-ne $false
  $script:obsDockX='free';$script:obsDockY='free';$script:obsBelow=$false
  $script:obsSnap=$true;$script:obsEvery=0;$script:obsNext=0;$script:obsPosKey=''
  if($settings.observerX-in @('left','right','free')){$script:obsDockX=$settings.observerX}
  elseif($script:anchor-in @('left','right')){$script:obsDockX=$script:anchor}
  if($settings.observerY-in @('top','bottom','free')){$script:obsDockY=$settings.observerY}
  elseif([Math]::Abs([double]$script:offsetBottom)-lt 16){$script:obsDockY='bottom'}
  if($settings.observerSnap-is [bool]){$script:obsSnap=$settings.observerSnap}
  $script:obsRecheck=($script:obsSnap -and $settings.observerDockVersion-ne 2)
  if($settings.observerMinutes-in @(5,15,30,60)){$script:obsEvery=[int]$settings.observerMinutes}
  Reset-ObserverWardrobe
}
function Reset-ObserverWardrobe{
  $script:obsNext=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()+60000L*$script:obsEvery
}
function Invoke-ObserverWardrobe{
  $choices=@(Get-WidgetCharacters $script:appDir $script:dataDir|Where-Object {$_.id-like 'white-*' -and $_.id-ne $script:characterId})
  if($choices.Count){
    $pick=Get-Random -InputObject $choices
    $null=Set-WidgetCharacter $pick.id
    $script:obsPokeUntil=0;Tick-ObserverFace
  }
  Reset-ObserverWardrobe
}
function Tick-ObserverWardrobe([long]$ms){
  if($script:def.Until -or $script:def.Hits){return}
  if($script:obsEvery -and $ms-ge $script:obsNext -and !$script:drag -and $script:collapsed -and !$script:context.IsOpen -and !(Test-WidgetUpdateEditor) -and !(Test-WidgetMusicActive)){
    Reset-ObserverWardrobe
    try{Invoke-ObserverWardrobe}catch{Write-ObserverError $_}
  }
}
function Add-ObserverDockMenu{
  $entry=Add-SettingsSubmenu '随机换装与贴边' {
    Add-SettingsAction '立即随机换一套' {try{Invoke-ObserverWardrobe}catch{Write-ObserverError $_}} -Description '从白龙衣橱里随机选择，跳过当前这套'
    Add-SettingsSection '定时换装' -Divider
    $script:obsTimeOptions=@()
    foreach($n in 0,5,15,30,60){
      $caption=if($n){"每 $n 分钟"}else{'关闭定时换装'}
      $it=Add-SettingsAction $caption {param($s,$e)
        $script:obsEvery=[int]$s.Tag
        foreach($b in $script:obsTimeOptions){$b.IsChecked=[int]$b.Tag-eq $script:obsEvery}
        Reset-ObserverWardrobe;Save-Settings
      } -Checkable -ReturnItem
      $it.Tag=$n;$it.IsChecked=$n-eq $script:obsEvery;$script:obsTimeOptions+=,$it
    }
    Add-SettingsSection '动效与位置' -Divider
    Add-ObserverMotionMenu
    $script:obsSnapItem=Add-SettingsAction '拖近边缘时吸附' {param($s,$e)$script:obsSnap=[bool]$s.IsChecked
      $script:obsRecheck=$script:obsSnap
      if(!$script:obsSnap){$script:obsDockX='free';$script:obsDockY='free'}
      Save-Settings
    } -Checkable -ReturnItem
    $script:obsSnapItem.IsChecked=$script:obsSnap
    foreach($pair in @(@('左上角','left top'),@('右上角','right top'),@('左下角','left bottom'),@('右下角','right bottom'))){
      $it=Add-SettingsAction $pair[0] {param($s,$e)
        if(Test-WidgetMusicActive){Stop-WidgetMusic}
        $a=$s.Tag.Split(' ');$script:obsDockX=$a[0];$script:obsDockY=$a[1]
        $script:anchor=$a[0];$script:side=$a[0];$script:obsPosKey='';$script:lastPosition=$null
        Set-Facing;Tick-Widget;Save-Settings
      } -ReturnItem
      $it.Tag=$pair[1]
    }
  } -ReturnItem
  $script:context.Items.Remove($entry);$script:context.Items.Insert(1,$entry)
}
function Get-ObserverEdges($frame,$bounds,[double]$dpi,[int]$x,[int]$y,[switch]$Dragging){
  # Use the sprite rectangle, not the transparent WPF stage. During drag,
  # catch the last 36 DIPs. On release use the outer quarters of each axis.
  $dx1=$x+$bounds[0]-$frame.Left;$dx2=$frame.Right-$x-$bounds[2]
  $dy1=$y+$bounds[1]-$frame.Top;$dy2=$frame.Bottom-$y-$bounds[3]
  $width=$frame.Right-$frame.Left;$height=$frame.Bottom-$frame.Top
  $spareX=$dx1+$dx2;$spareY=$dy1+$dy2
  $mx=[Math]::Min(36.0*$dpi,0.32*$spareX)
  $my=[Math]::Min(36.0*$dpi,0.32*$spareY)
  if(!$Dragging){
    $mx=[Math]::Max($mx,$width*.25-($bounds[2]-$bounds[0])*.5-.01)
    $my=[Math]::Max($my,$height*.25-($bounds[3]-$bounds[1])*.5-.01)
  }
  $edgeX=if([Math]::Min($dx1,$dx2)-gt $mx){'free'}elseif($dx1-lt $dx2){'left'}else{'right'}
  $edgeY=if([Math]::Min($dy1,$dy2)-gt $my){'free'}elseif($dy1-lt $dy2){'top'}else{'bottom'}
  if(!$Dragging -and !$script:followHost){
    # Apply the quarter-screen catch distance to the destination monitor
    # only, and never turn a shared seam into a persistent dock.
    $area=Get-ObserverDropArea $frame $bounds $x $y
    if($edgeX-ne 'free' -and $area.$edgeX-ne $frame.$edgeX){$edgeX='free'}
    if($edgeY-ne 'free' -and $area.$edgeY-ne $frame.$edgeY){$edgeY='free'}
  }
  return @($edgeX,$edgeY)
}
function Get-ObserverDropArea($frame,$bounds,[int]$x,[int]$y){
  $v=[GptWidgetHostFollower]::DockArea([GptWidgetHostFollower]::Displays(),$x,$y,[int[]]$bounds)
  if(!$v){return $frame}
  if($script:followHost){
    $v[0]=[Math]::Max($v[0],[int]$frame.Left);$v[1]=[Math]::Max($v[1],[int]$frame.Top)
    $v[2]=[Math]::Min($v[2],[int]$frame.Right);$v[3]=[Math]::Min($v[3],[int]$frame.Bottom)
  }
  if($v[2]-$v[0]-lt $bounds[2]-$bounds[0] -or $v[3]-$v[1]-lt $bounds[3]-$bounds[1]){return $frame}
  return @{Left=$v[0];Top=$v[1];Right=$v[2];Bottom=$v[3]}
}
function Get-ObserverDragPosition($frame,[double]$dpi,[int]$x,[int]$y){
  $rawX=$x;$rawY=$y
  $b=Get-WidgetCharacterPixelBounds $dpi
  $area=Get-ObserverDropArea $frame $b $x $y
  $edge=Get-ObserverEdges $area $b $dpi $x $y -Dragging
  if($edge[0]-eq 'left'){$x=$area.Left-$b[0]}elseif($edge[0]-eq 'right'){$x=$area.Right-$b[2]}
  if($edge[1]-eq 'top'){
    $gap=[Math]::Min(36.0*$dpi,.30*($area.Bottom-$area.Top-$b[3]+$b[1]))
    $y=$area.Top-$b[1]+[int]$gap
  }elseif($edge[1]-eq 'bottom'){$y=$area.Bottom-$b[3]}
  # A gradual pull replaces the old jump when the pointer crosses the threshold.
  $span=[Math]::Max(1.0,36.0*$dpi)
  $wx=[Math]::Max(0.0,1.0-[Math]::Abs($x-$rawX)/$span)
  $wy=[Math]::Max(0.0,1.0-[Math]::Abs($y-$rawY)/$span)
  if($edge[1]-eq 'top'){$wy=0.0}
  return @(([int]($rawX+($x-$rawX)*.6*$wx*$wx)),([int]($rawY+($y-$rawY)*.6*$wy*$wy)))
}
function Stop-ObserverGlide{
  if($script:obsGlide){$script:obsGlide.Cancel();$script:obsGlide=$null}
}
function Start-ObserverGlide($area,$bounds,$dpi,$x,$y){
  Stop-ObserverGlide
  if(!$script:obsMotion -or !$area -or !$script:obsSnap){return $false}
  $destX=$x;$destY=$y
  if($script:obsDockX-eq 'left'){$destX=$area.Left-$bounds[0]}
  if($script:obsDockX-eq 'right'){$destX=$area.Right-$bounds[2]}
  if($script:obsDockY-eq 'top'){
    $gap=[Math]::Min(36.0*$dpi,.30*($area.Bottom-$area.Top-$bounds[3]+$bounds[1]))
    $destY=$area.Top-$bounds[1]+[int]$gap
  }
  if($script:obsDockY-eq 'bottom'){$destY=$area.Bottom-$bounds[3]}
  $dx=$destX-$x;$dy=$destY-$y
  $distance=[Math]::Sqrt($dx*$dx+$dy*$dy)/$dpi
  if($distance-lt 1.5){return $false}
  # Match the reference easing on the widget's current monitor. No disk
  # writes or per-frame PowerShell actions while the window is moving.
  $script:obsGlide=[ObserverGlide]::new($script:widgetHandle,$x,$y,$dx,$dy,[Action]{
    $script:obsGlide=$null
    try{Tick-Widget;Save-Settings}catch{Write-ObserverError $_}
  })
  try{$script:obsGlide.Start()}catch{Stop-ObserverGlide;Write-ObserverError $_;return $false}
  return $true
}
function Lock-ObserverDrop($DropPoint=$null){
  $area=$null
  $script:obsDockX='free';$script:obsDockY='free'
  $frame=if(!$script:followHost -and $null-ne $DropPoint){
    [Windows.Forms.Screen]::FromPoint($DropPoint).WorkingArea
  }else{Get-WidgetPlacementFrame}
  $dpi=Get-WidgetPlacementDpi
  $r=New-Object GptWidgetNative+Rect;[GptWidgetNative]::GetWindowRect($script:widgetHandle,[ref]$r)|Out-Null
  $b=Get-WidgetCharacterPixelBounds $dpi
  if(!$script:followHost){
    # Keep dragging continuous across the seam. At release the pointer
    # chooses the destination even when the grab is near the leading edge.
    $width=$r.Right-$r.Left
    $r.Left=[Math]::Max($frame.Left-$b[0],[Math]::Min($frame.Right-$b[2],$r.Left))
    $r.Right=$r.Left+$width
    $r.Top=[Math]::Max($frame.Top-$b[1],[Math]::Min($frame.Bottom-$b[3],$r.Top))
  }
  $side=if(($r.Left+($b[0]+$b[2])/2)-lt ($frame.Left+$frame.Right)/2){'left'}else{'right'}
  if($script:obsSnap){
    $area=if($script:followHost){Get-ObserverDropArea $frame $b $r.Left $r.Top}else{$frame}
    $edges=Get-ObserverEdges $area $b $dpi $r.Left $r.Top
    $script:obsDockX=$edges[0];$script:obsDockY=$edges[1]
    if($script:obsDockX-ne 'free'){$side=$script:obsDockX}
  }
  $script:side=$side;Set-Facing
  $after=Get-WidgetCharacterPixelBounds $dpi
  $x=$r.Left+$b[0]-$after[0]
  $script:anchor=$script:obsDockX;$script:offsetLeft=($x-$frame.Left)/$dpi
  $script:offsetRight=($frame.Right-$x-$r.Right+$r.Left)/$dpi
  $anchorH=[int]($script:anchorHeight*$script:displayScale*$dpi)
  $script:offsetBottom=($frame.Bottom-$r.Top-$anchorH)/$dpi
  if(!$script:followHost){$script:desktopTop=$r.Top;$script:desktopLeft=$x}
  $script:obsPosKey='';$script:lastPosition=$null
  if(Start-ObserverGlide $area $after $dpi $x $r.Top){return}
  Tick-Widget
}
function Get-ObserverFit($frame,[double]$dpi,[double]$size){
  if(!(Test-WidgetPlacementFrame $frame $dpi)){return $size}
  # Reserve enough for the avatar plus the speech balloon, even with
  # independent scales. Reclaim unused space if either is relatively small.
  $designH=48+(208*$script:scale+176*$script:bubbleScale)/$size
  $designW=40+[Math]::Max(208*$script:scale,268*$script:bubbleScale)/$size
  return [Math]::Min($size,[Math]::Min(($frame.Right-$frame.Left)/$dpi/$designW,($frame.Bottom-$frame.Top)/$dpi/$designH))
}
function Get-ObserverPose($frame,[double]$dpi,[double]$factor,[double]$size,[double]$ratio,[double]$x,[double]$y,[string]$side,[string]$lockX,[string]$lockY){
  # Reserve space above AND below the same resting pose. The native window
  # and the WPF image must never move in opposite directions on a flip.
  $a=208*$size;$extent=$a*$factor
  $gx=if($side-eq 'left'){14.0}else{364-$a}
  $left=$x+$gx*$factor;$top=$y+(414-$a)*$factor
  $minX=[double]$frame.Left;$maxX=$frame.Right-$extent
  $minY=[double]$frame.Top;$maxY=$frame.Bottom-$extent
  if($lockX-eq 'left'){$left=$minX}elseif($lockX-eq 'right'){$left=$maxX}
  if($lockY-eq 'top'){$top=$minY+[Math]::Min(36.0*$dpi,.30*($maxY-$minY))}elseif($lockY-eq 'bottom'){$top=$maxY}
  $left=[Math]::Max($minX,[Math]::Min($maxX,[double]$left))
  $top=[Math]::Max($minY,[Math]::Min($maxY,[double]$top))
  $above=($top-$frame.Top)/$factor;$under=($frame.Bottom-$top-$extent)/$factor
  $below=$above-lt $under
  $gy=414-$a
  $ox=$left-$gx*$factor;$oy=$top-$gy*$factor
  $room=[Math]::Max($above,$under)
  # Mirror only the outline vertically. Text remains upright. Map available
  # horizontal space back into the original, unmirrored 350-unit canvas.
  $lo=($frame.Left-$ox)/$factor-14;$hi=($frame.Right-$ox)/$factor-14
  if($side-eq 'left'){$temp=$hi;$hi=350-$lo;$lo=350-$temp}
  $lo=[Math]::Max(-8.0,$lo);$hi=[Math]::Min(358.0,$hi)
  $b=[Math]::Min($ratio,[Math]::Min(($hi-$lo-10)/264,($room-9)/182))
  $b=[Math]::Max(0.01,$b)
  $bx=[Math]::Max($lo+5-24*$b,[Math]::Min($hi-5-286*$b,350-$a/2-230*$b))
  $by=if($below){$gy+$a+8+7*$b}else{$gy-8-176*$b}
  return @{x=[int][Math]::Round($ox);y=[int][Math]::Round($oy);girl=$gy-64;bx=$bx;by=$by-64;b=$b;below=$below}
}

function Set-ObserverPose($frame,[double]$dpi,[double]$x,[double]$y){
  $full=Get-WidgetLayoutScale
  $cs=$script:scale/$full;$bs=$script:bubbleScale/$full
  $factor=$dpi*$script:displayScale
  if($script:obsRecheck){
    $script:obsRecheck=$false
    $sz=208*$cs
    $left=if($script:side-eq 'left'){14.0}else{364-$sz}
    $b=@(($left*$factor),((414-$sz)*$factor),(($left+$sz)*$factor),(414*$factor))
    $edges=Get-ObserverEdges $frame $b $dpi $x $y
    if($script:obsDockX-eq 'free' -and $edges[0]-ne 'free'){
      $script:obsDockX=$edges[0];$script:anchor=$edges[0];$script:side=$edges[0];Set-Facing
    }
    if($script:obsDockY-eq 'free'){$script:obsDockY=$edges[1]}
    $script:obsSaveSnap=$true
  }
  $p=Get-ObserverPose $frame $dpi $factor $cs $bs $x $y $script:side $script:obsDockX $script:obsDockY
  $script:obsBelow=$p.below
  $key="$($p.girl)|$($p.bx)|$($p.by)|$($p.b)|$cs|$($p.below)"
  if($script:obsPosKey-ne $key){
    $script:obsPosKey=$key
    $u=$script:ui
    # Set-WidgetIndependentLayout owns the avatar and its menu position.
    [Windows.Controls.Canvas]::SetLeft($u.Bubble,$p.bx)
    [Windows.Controls.Canvas]::SetTop($u.Bubble,$p.by)
    $u.Bubble.LayoutTransform=[Windows.Media.ScaleTransform]::new($p.b,$p.b)
    $u.BubbleShape.RenderTransform=if($p.below){[Windows.Media.ScaleTransform]::new(1,-1,155,85)}else{[Windows.Media.Transform]::Identity}
    $dir=if($p.below){-1}else{1}
    $base=if($p.below){$p.girl+208*$cs}else{$p.girl}
    foreach($bubbleName in 'Tail','TailNear'){
      $t=$u[$bubbleName];$near=$bubbleName-eq 'TailNear'
      $w=if($near){11*$p.b}else{17*$p.b}
      $tx=if($near){350-208*$cs-15*$p.b}else{350-208*$cs-32*$p.b}
      $ty=$base+$dir*$(if($near){32*$p.b}else{10*$p.b})-$w*.4
      $t.Width=$w;$t.Height=$w*.78
      [Windows.Controls.Canvas]::SetLeft($t,$tx);[Windows.Controls.Canvas]::SetTop($t,$ty)
    }
    $script:ui.Root.RenderTransformOrigin=[Windows.Point]::new(.5,($p.girl+104*$cs)/350.0)
    $script:window.UpdateLayout();$script:lastPosition=$null
  }
  return $p
}
