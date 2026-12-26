# All visual transitions use WPF clocks. The transparent hit target, dock and
# speech bubble stay in the original, unanimated coordinate system.
$script:registration=Get-Content -LiteralPath (Join-Path $script:appDir 'assets\white-alignment.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$script:spring=[pscustomobject]@{
  Old=$null; Bridge=$null; Cleanup=$null; OldImage=$null; OldId=''; OldFrame=-1
  Release=$false; ReleasingUntil=0L; LoopScale=$null; LoopTilt=$null; LoopDrift=$null
}
function Start-ObserverTrack($object,$property,[int]$length,$points,[bool]$repeat=$true,[int]$delay=0){
  $anim=[Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new()
  $anim.Duration=[TimeSpan]::FromMilliseconds($length)
  # Before the first composition tick WPF reads the base value. Use the
  # sampled starting pose there as well, then hold the final keyframe.
  if(!$repeat){
    $anim.FillBehavior=[Windows.Media.Animation.FillBehavior]::HoldEnd
    $object.BeginAnimation($property,$null)
    $object.SetValue($property,[double]$points[0][1])
  }
  if($delay){$anim.BeginTime=[TimeSpan]::FromMilliseconds($delay)}
  if($repeat){
    $anim.RepeatBehavior=[Windows.Media.Animation.RepeatBehavior]::Forever
    if($length -ge 3000){[Windows.Media.Animation.Timeline]::SetDesiredFrameRate($anim,30)}
  }
  foreach($key in $points){
    $time=[Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($length*$key[0]))
    $ease=[Windows.Media.Animation.KeySpline]::new(.30,0,.46,1)
    $anim.KeyFrames.Add([Windows.Media.Animation.SplineDoubleKeyFrame]::new($key[1],$time,$ease))|Out-Null
  }
  $anim.Freeze()
  $object.BeginAnimation($property,$anim)
}
function Stop-SpriteBlend {
  $mix=$script:spring
  if(!$mix){return}
  if($mix.Cleanup){$mix.Cleanup.Stop()}
  $alpha=[Windows.UIElement]::OpacityProperty
  foreach($layer in @($mix.Old,$mix.Bridge)){
    if($layer){
      $layer.BeginAnimation($alpha,$null)
      $layer.Source=$null;$layer.Visibility='Collapsed'
      $layer.RenderTransform=[Windows.Media.Transform]::Identity
    }
  }
  $script:ui.Girl.BeginAnimation($alpha,$null)
  $script:ui.Girl.Opacity=1
  $mix.OldImage=$null
}
function Remember-ObserverSprite($image,[string]$id,[int]$slot){
  $mix=$script:spring
  if(!$mix -or $mix.OldImage -or !$image -or !$script:obsMotion -or !$script:window.IsVisible -or $script:widgetMusic.Enabled){return}
  $mix.OldImage=$image;$mix.OldId=$id;$mix.OldFrame=$slot
  # A new input may interrupt the short hold before a frame swap. Carry
  # forward the frame that is actually on screen rather than a hidden one.
  foreach($layer in @($mix.Old,$mix.Bridge)){
    if($layer -and $layer.Source -and $layer.Opacity -gt .55){
      $mix.OldImage=$layer.Source;$mix.OldId=$layer.Tag.Id;$mix.OldFrame=$layer.Tag.Slot
    }
  }
}
function New-SpriteTransform([string]$id,[int]$slot,$springGroup){
  $reg=if($slot -eq -10){$script:lowQuotaArt.$id.align}else{$script:registration.$id.([string]$slot)}
  $group=[Windows.Media.TransformGroup]::new()
  if($reg){
    $unit=$script:ui.Girl.Width/208.0
    $group.Children.Add([Windows.Media.ScaleTransform]::new($reg[0],$reg[1]))
    $group.Children.Add([Windows.Media.TranslateTransform]::new(($reg[2]*$unit),($reg[3]*$unit)))
  }
  $group.Children.Add($springGroup)
  return $group
}
function Add-BlendLayer {
  $layer=[Windows.Controls.Image]::new()
  $layer.IsHitTestVisible=$false;$layer.Visibility='Collapsed'
  $layer.Stretch='Uniform';$layer.Opacity=0
  $layer.RenderTransformOrigin=[Windows.Point]::new(.5,1)
  [Windows.Media.RenderOptions]::SetBitmapScalingMode($layer,'HighQuality')
  $root=$script:ui.Root
  $root.Children.Insert(($root.Children.IndexOf($script:ui.Girl)+1),$layer)
  return $layer
}
function Set-BlendLayer($layer,$image,[string]$id,[int]$slot,$springGroup){
  $g=$script:ui.Girl
  $layer.Width=$g.Width;$layer.Height=$g.Height
  [Windows.Controls.Canvas]::SetLeft($layer,[Windows.Controls.Canvas]::GetLeft($g))
  [Windows.Controls.Canvas]::SetTop($layer,[Windows.Controls.Canvas]::GetTop($g))
  $layer.Source=$image;$layer.Tag=@{Id=$id;Slot=$slot}
  $layer.RenderTransform=New-SpriteTransform $id $slot $springGroup
  $layer.Visibility='Visible'
}
function Set-SpriteExposure($layer,[int]$end,$keys){
  # Share the display clock, never two partially visible faces. The pose
  # itself keeps interpolating while the cel changes at the dip.
  $p=[Windows.UIElement]::OpacityProperty
  $layer.BeginAnimation($p,$null)
  $layer.Opacity=[double]$keys[0][1]
  $anim=[Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new()
  $anim.Duration=[TimeSpan]::FromMilliseconds($end)
  $anim.FillBehavior='HoldEnd'
  foreach($k in $keys){
    $at=[Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($k[0]))
    $null=$anim.KeyFrames.Add([Windows.Media.Animation.DiscreteDoubleKeyFrame]::new($k[1],$at))
  }
  $anim.Freeze()
  $layer.BeginAnimation($p,$anim)
}
function Start-SpriteBlend($springGroup,[int]$handoff,[bool]$exitPeek){
  $mix=$script:spring
  $old=$mix.OldImage;$id=$mix.OldId;$slot=$mix.OldFrame
  Stop-SpriteBlend
  if(!$old -or $old -eq $script:ui.Girl.Source -or !$script:obsMotion -or !$script:window.IsVisible){return}
  if(!$mix.Old){
    $mix.Old=Add-BlendLayer
    $mix.Cleanup=[Windows.Threading.DispatcherTimer]::new()
    $mix.Cleanup.Add_Tick({param($sender,$event)
      # A superseding transition restarts this one-shot timer.
      $sender.Stop()
      Stop-SpriteBlend
    })
  }
  Set-BlendLayer $mix.Old $old $id $slot $springGroup
  if($exitPeek){
    $peek=$script:obsFaces['-9'].image
    if(!$peek){$peek=Get-DragonSprite -9}
    if(!$mix.Bridge){$mix.Bridge=Add-BlendLayer}
    Set-BlendLayer $mix.Bridge $peek $id -9 $springGroup
    $duration=430
    Set-SpriteExposure $mix.Old $duration @(@(0,1),@(112,0))
    Set-SpriteExposure $mix.Bridge $duration @(@(0,0),@(112,1),@(416,0))
    Set-SpriteExposure $script:ui.Girl $duration @(@(0,0),@(416,1))
  }else{
    $duration=$handoff+16
    Set-SpriteExposure $mix.Old $duration @(@(0,1),@($handoff,0))
    Set-SpriteExposure $script:ui.Girl $duration @(@(0,0),@($handoff,1))
  }
  $mix.Cleanup.Interval=[TimeSpan]::FromMilliseconds($duration+95)
  $mix.Cleanup.Start()
}
# Rows contain progress, width, height, angle and vertical displacement
# relative to a 208-DIP avatar. The foot pivot is common to all layers.
function Start-BodySpring([int]$ms,$from,$frames,[double]$unit){
  $channels=@(
    @($script:obsSquash,[Windows.Media.ScaleTransform]::ScaleXProperty),
    @($script:obsSquash,[Windows.Media.ScaleTransform]::ScaleYProperty),
    @($script:obsTilt,[Windows.Media.RotateTransform]::AngleProperty),
    @($script:obsDrift,[Windows.Media.TranslateTransform]::YProperty)
  )
  for($i=0;$i -lt 4;$i++){
    $mul=if($i -eq 3){$unit}else{1.0}
    $track=[Collections.ArrayList]::new()
    $null=$track.Add(@(0,$from[$i]))
    foreach($frame in $frames){$null=$track.Add(@($frame[0],($frame[$i+1]*$mul)))}
    $target=$channels[$i][0];$prop=$channels[$i][1]

    Start-ObserverTrack $target $prop $ms $track $false
  }
}
function Set-ObserverMotion([string]$State){
  $mix=$script:spring
  if($script:widgetMusic.Enabled){$script:motionKey='music';return}
  if(!$script:obsMotion -or !$script:window.IsVisible){$State='off'}
  $g=$script:ui.Girl
  $pose=$State
  if($State -ne 'off' -and $State -eq $script:obsFace){
    switch($script:obsFrame){
      -5 {$pose='tea'}
      -6 {$pose='guard'}
      -7 {$pose='prize'}
    }
  }
  $key="$State|$pose|$($script:obsFrame)|$($script:characterId)|$($g.Width)"
  if($key -eq $script:motionKey -and !$mix.Release -and !$mix.OldImage){return}
  $release=($mix.Release -and $State -ne 'off')
  $mix.Release=$false
  $wasPeek=$script:motionState -eq 'peek'
  $exitPeek=($release -and $mix.OldFrame -eq -8 -and $mix.OldImage -and $script:obsLayouts.($script:characterId))
  $swap=($mix.OldImage -and $mix.OldId -ne $script:characterId)
  $mix.ReleasingUntil=0L
  $script:motionKey=$key;$script:motionState=$State
  $from=@(1.0,1.0,0.0,0.0)
  # Sample the moving pose *before* replacing its clocks. A tap on a rising
  # character starts right there, even when the previous rebound is unfinished.
  if($script:obsSquash -and $mix.LoopScale){
    $from=@(($script:obsSquash.ScaleX*$mix.LoopScale.ScaleX),($script:obsSquash.ScaleY*$mix.LoopScale.ScaleY),
      ($script:obsTilt.Angle+$mix.LoopTilt.Angle),($script:obsDrift.Y+$mix.LoopDrift.Y))
  }
  $script:obsSquash=[Windows.Media.ScaleTransform]::new(1,1)
  $script:obsTilt=[Windows.Media.RotateTransform]::new()
  $script:obsDrift=[Windows.Media.TranslateTransform]::new()
  $mix.LoopScale=[Windows.Media.ScaleTransform]::new(1,1)
  $mix.LoopTilt=[Windows.Media.RotateTransform]::new()
  $mix.LoopDrift=[Windows.Media.TranslateTransform]::new()
  if(!$script:def.Press -or $State -eq 'off'){$script:def.Press=[Windows.Media.ScaleTransform]::new(1,1)}
  $group=[Windows.Media.TransformGroup]::new()
  foreach($tr in @($script:obsSquash,$mix.LoopScale,$script:def.Press,$script:obsTilt,$mix.LoopTilt,$script:obsDrift,$mix.LoopDrift)){
    $group.Children.Add($tr)
  }
  $transform=New-SpriteTransform $script:characterId $script:obsFrame $group
  foreach($item in @($g,$script:widgetColors.halo,$script:widgetColors.tint)){
    if($item){$item.RenderTransformOrigin=[Windows.Point]::new(.5,1);$item.RenderTransform=$transform}
  }
  if($State -eq 'off'){Stop-SpriteBlend;return}
  $unit=$g.Width/208.0
  $handoff=68;$delay=0
  if($release){
    # Uncurl, check the coast is clear, put the prop away, then bounce upright.
    $delay=920
    $mix.ReleasingUntil=(Get-DragonNow)+$delay
    $handoff=126
    Start-BodySpring $delay $from @(
      @(.11,1.035,.886,2.2,0),@(.32,.983,1.012,-3.1,-3),
      @(.44,1.022,.943,-1,0),@(.63,.96,1.055,1.9,-6),
      @(.78,1.025,.967,-.9,0),@(.9,.992,1.013,.36,-1),@(1,1,1,0,0)) $unit
  }elseif($swap){
    $handoff=107;$delay=555
    Start-BodySpring $delay $from @(@(.2,1.05,.90,-2,0),@(.48,.957,1.055,2.2,-5),@(.72,1.017,.974,-.7,0),@(1,1,1,0,0)) $unit
  }else{
    switch($pose){
      'dazed'{
        $handoff=88;$delay=465
        Start-BodySpring $delay $from @(@(.24,.994,1.008,.25,-1.4),@(.56,1.028,.947,1.8,0),@(.82,.999,.994,.85,0),@(1,1.008,.981,1.1,0)) $unit
      }
      'cover'{
        if($wasPeek){
          $handoff=106
          Start-BodySpring 402 $from @(@(.32,1.055,.842,2.2,0),@(.63,.991,.973,-.9,0),@(.84,1.022,.918,.28,0),@(1,1.014,.934,0,0)) $unit
        }else{
          $handoff=50
          Start-BodySpring 555 $from @(@(.23,1.063,.842,-4.2,0),@(.50,.986,.987,1.85,-1.6),@(.73,1.025,.91,-.66,0),@(1,1.014,.934,0,0)) $unit
        }
      }
      'peek'{
        $handoff=90
        Start-BodySpring 530 $from @(@(.14,1.035,.9,1,0),@(.44,.976,1.023,-2.8,-2.5),@(.69,1.014,.953,-.3,0),@(1,1,.974,-1.2,0)) $unit
      }
      'guard'{
        $handoff=74
        Start-BodySpring 460 $from @(@(.21,1.066,.876,-3.7,0),@(.49,.969,1.036,1.7,-2.3),@(.73,1.019,.976,-.55,0),@(1,1,1,0,0)) $unit
      }
      'prize'{
        $handoff=87
        Start-BodySpring 710 $from @(@(.14,1.047,.911,-1.6,0),@(.36,.957,1.05,2.55,-10),@(.56,1.046,.929,-1.55,0),@(.76,.984,1.021,.75,-3.2),@(1,1,1,0,0)) $unit
      }
      'poke'{
        $handoff=58
        Start-BodySpring 444 $from @(@(.16,1.049,.922,-3,0),@(.43,.969,1.047,2.1,-4),@(.69,1.022,.973,-1,0),@(1,1,1,0,0)) $unit
      }
      default{
        if($mix.OldImage){
          $delay=320;$handoff=69
          Start-BodySpring $delay $from @(@(.23,1.026,.952,-.9,0),@(.58,.984,1.022,.78,-2),@(1,1,1,0,0)) $unit
        }elseif([Math]::Abs($from[1]-1) -gt .001 -or [Math]::Abs($from[3]) -gt .02 -or [Math]::Abs($from[2]) -gt .02){
          $delay=160
          Start-BodySpring $delay $from @(,@(1,1,1,0,0)) $unit
        }
      }
    }
  }
  Start-SpriteBlend $group $handoff $exitPeek
  $dy=[Windows.Media.TranslateTransform]::YProperty
  $angle=[Windows.Media.RotateTransform]::AngleProperty
  $sx=[Windows.Media.ScaleTransform]::ScaleXProperty
  $sy=[Windows.Media.ScaleTransform]::ScaleYProperty
  # This costume rests her cheek on her sleeve. Keep the idle / thought
  # arc slow without changing the timing of taps, defense, or release.
  if($script:characterId -eq 'white-tassel' -and $pose -in 'idle','eat','tea'){
    if($pose -eq 'tea'){
      Start-ObserverTrack $mix.LoopDrift $dy 4550 @(@(0,0),@(.29,(-2.7*$unit)),@(.44,(-2.4*$unit)),@(.65,0),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopTilt $angle 4550 @(@(0,0),@(.28,-1.9),@(.46,-1.6),@(.71,.4),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sy 4550 @(@(0,1),@(.2,1.008),@(.6,.986),@(1,1)) $true $delay
    }elseif($pose -eq 'eat' -and $script:obsFrame -eq 1){
      Start-ObserverTrack $mix.LoopScale $sy 1560 @(@(0,1),@(.34,1.026),@(.62,1.02),@(.87,.985),@(1,1)) $false $delay
      Start-ObserverTrack $mix.LoopTilt $angle 1560 @(@(0,0),@(.36,-2.3),@(.6,-2.1),@(.85,.4),@(1,0)) $false $delay
    }else{
      $breath=if($pose -eq 'idle'){5650}else{4800}
      Start-ObserverTrack $mix.LoopDrift $dy $breath @(@(0,0),@(.39,(-1.45*$unit)),@(.86,0),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopTilt $angle $breath @(@(0,0),@(.48,-.96),@(.87,.12),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sy $breath @(@(0,1),@(.36,1.008),@(.85,.997),@(1,1)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sx $breath @(@(0,1),@(.36,.996),@(.85,1.002),@(1,1)) $true $delay
    }
    return
  }
  switch($pose){
    'dazed'{
      # A small, slow nod keeps the indicator readable and out of the way.
      Start-ObserverTrack $mix.LoopTilt $angle 5300 @(@(0,0),@(.43,1.15),@(.76,-.28),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sy 5300 @(@(0,1),@(.48,.988),@(.84,1.004),@(1,1)) $true $delay
    }
    'idle'{
      Start-ObserverTrack $mix.LoopDrift $dy 3800 @(@(0,0),@(.46,(-2.0*$unit)),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sy 3800 @(@(0,1),@(.46,1.013),@(1,1)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sx 3800 @(@(0,1),@(.46,.995),@(1,1)) $true $delay
    }
    'eat'{
      Start-ObserverTrack $mix.LoopDrift $dy 820 @(@(0,0),@(.28,0),@(.61,(-2.8*$unit)),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sx 820 @(@(0,1),@(.29,1.026),@(.61,.985),@(1,1)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sy 820 @(@(0,1),@(.29,.953),@(.61,1.016),@(1,1)) $true $delay
    }
    'tea'{
      Start-ObserverTrack $mix.LoopDrift $dy 3120 @(@(0,0),@(.24,(-3.7*$unit)),@(.4,(-3*$unit)),@(.59,0),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopTilt $angle 3120 @(@(0,0),@(.22,-1.7),@(.43,-1.4),@(.58,.8),@(.75,0),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sy 3120 @(@(0,1),@(.12,.975),@(.26,1.012),@(.54,.981),@(.72,1),@(1,1)) $true $delay
    }
    'done'{
      Start-ObserverTrack $mix.LoopDrift $dy 1300 @(@(0,0),@(.24,(-5*$unit)),@(.45,0),@(.62,(-1.7*$unit)),@(.78,0),@(1,0)) $true $delay
      Start-ObserverTrack $mix.LoopScale $sy 1300 @(@(0,1),@(.1,.969),@(.24,1.024),@(.45,.983),@(.62,1.01),@(.78,1),@(1,1)) $true $delay
    }
  }
}

function Add-ObserverMotionMenu{
  $script:obsMotionItem=Add-SettingsAction '角色动效' {param($s,$e)
    $script:obsMotion=[bool]$s.IsChecked
    Tick-ObserverFace;Save-Settings
  } -Description '待机轻浮、思考伸缩、摸头回弹和贴边滑动' -Checkable -ReturnItem
  $script:obsMotionItem.IsChecked=$script:obsMotion
}
