# WPF retained animations: no timer-based per-frame work on the UI script.
function Start-ObserverTrack($object,$property,[int]$length,$points,[bool]$repeat=$true){
  $anim=[Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new()
  $anim.Duration=[TimeSpan]::FromMilliseconds($length)
  $anim.FillBehavior=[Windows.Media.Animation.FillBehavior]::Stop
  if($repeat){$anim.RepeatBehavior=[Windows.Media.Animation.RepeatBehavior]::Forever}
  [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($anim,30)
  foreach($key in $points){
    $time=[Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($length*$key[0]))
    $ease=[Windows.Media.Animation.KeySpline]::new(.4,0,.56,1)
    $anim.KeyFrames.Add([Windows.Media.Animation.SplineDoubleKeyFrame]::new($key[1],$time,$ease))|Out-Null
  }
  $anim.Freeze()
  $object.BeginAnimation($property,$anim)
}
function Set-ObserverMotion([string]$State){
  if($script:widgetMusic.Enabled){$script:motionKey='music';return}
  if(!$script:obsMotion -or !$script:window.IsVisible){$State='off'}
  $g=$script:ui.Girl
  # Keep the observer's public state; only the WPF tracks follow the sprite.
  $pose=$State
  if($State -eq $script:obsFace){
    switch($script:obsFrame){
      -5 {$pose='tea'}
      -6 {$pose='guard'}
      -7 {$pose='prize'}
    }
  }
  $key=$State+'|'+$pose+'|'+$g.Width
  if($key-eq $script:motionKey){return}
  $script:motionKey=$key;$script:motionState=$State
  $dy=[Windows.Media.TranslateTransform]::YProperty
  $angle=[Windows.Media.RotateTransform]::AngleProperty
  if($script:obsTilt){$script:obsTilt.BeginAnimation($angle,$null);$script:obsDrift.BeginAnimation($dy,$null)}
  if($script:obsSquash){
    $script:obsSquash.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty,$null)
    $script:obsSquash.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty,$null)
  }
  $group=[Windows.Media.TransformGroup]::new()
  $tilt=[Windows.Media.RotateTransform]::new(0)
  $drift=[Windows.Media.TranslateTransform]::new()
  $script:obsSquash=[Windows.Media.ScaleTransform]::new(1,1)
  $group.Children.Add($script:obsSquash);$group.Children.Add($tilt);$group.Children.Add($drift)
  $script:obsTilt=$tilt;$script:obsDrift=$drift
  foreach($item in @($g,$script:widgetColors.halo,$script:widgetColors.tint)){
    if($item){$item.RenderTransformOrigin=[Windows.Point]::new(.5,.64);$item.RenderTransform=$group}
  }
  $u=$g.Width/208
  switch($pose){
    'tea'{
      # Small sip followed by a long hold. The cup stays level at rest.
      Start-ObserverTrack $drift $dy 3400 @(@(0,0),@(.16,(-2*$u)),@(.32,(-2*$u)),@(.48,$u),@(.62,0),@(1,0))
      Start-ObserverTrack $tilt $angle 3400 @(@(0,0),@(.2,-1.4),@(.32,-1.4),@(.48,.45),@(.62,0),@(1,0))
    }
    'guard'{
      # Duck on the second tap, then recover without moving the window.
      Start-ObserverTrack $drift $dy 570 @(@(0,0),@(.22,(3*$u)),@(.65,(-1.8*$u)),@(1,0)) $false
      Start-ObserverTrack $tilt $angle 570 @(@(0,0),@(.22,-2.6),@(.65,1.3),@(1,0)) $false
      Start-ObserverTrack $script:obsSquash ([Windows.Media.ScaleTransform]::ScaleYProperty) 570 @(@(0,1),@(.22,.97),@(.65,1.01),@(1,1)) $false
    }
    'prize'{
      # One two-beat lift per celebration, with a smaller second bounce.
      Start-ObserverTrack $drift $dy 960 @(@(0,0),@(.12,$u),@(.36,(-6*$u)),@(.55,0),@(.74,(-2.4*$u)),@(1,0)) $false
      Start-ObserverTrack $tilt $angle 960 @(@(0,0),@(.36,1.7),@(.55,-.8),@(.74,.5),@(1,0)) $false
    }
    'idle'{
      Start-ObserverTrack $drift $dy 4400 @(@(0,0),@(.50,(-2.5*$u)),@(1,0))
    }
    'eat'{
      # One bite per 680 ms. The bubble and all its controls remain fixed.
      Start-ObserverTrack $drift $dy 680 @(@(0,0),@(.35,$u),@(.70,(-2*$u)),@(1,0))
      Start-ObserverTrack $script:obsSquash ([Windows.Media.ScaleTransform]::ScaleXProperty) 680 @(@(0,1),@(.35,1.02),@(.70,.99),@(1,1))
      Start-ObserverTrack $script:obsSquash ([Windows.Media.ScaleTransform]::ScaleYProperty) 680 @(@(0,1),@(.35,.98),@(.70,1.02),@(1,1))
    }
    'poke'{
      Start-ObserverTrack $tilt $angle 380 @(@(0,-2),@(.45,2),@(1,0)) $false
      Start-ObserverTrack $drift $dy 380 @(@(0,(1.5*$u)),@(.45,(-3*$u)),@(1,0)) $false
    }
    'done'{
      Start-ObserverTrack $drift $dy 550 @(@(0,0),@(.5,(-3*$u)),@(1,0))
      Start-ObserverTrack $tilt $angle 550 @(@(0,-1),@(.5,1.35),@(1,-1))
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
