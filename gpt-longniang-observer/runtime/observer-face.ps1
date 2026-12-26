# Only the active outfit has decoded sprites. Rectangles are measured in
# the original atlas, before WPF applies DPI, mirroring and pose transforms.
$script:obsLayouts=([IO.File]::ReadAllText((Join-Path $script:appDir 'assets\white-layouts.json'),[Text.Encoding]::UTF8)|ConvertFrom-Json)
$script:obsPools=@{};$script:obsLast=@{}
$script:lowQuotaArt=[IO.File]::ReadAllText((Join-Path $script:appDir 'assets\low-quota.json'),[Text.Encoding]::UTF8) | ConvertFrom-Json
# Match the red warning in the details window, using the existing snapshot.
function Test-ObserverLowQuota($Status,[long]$NowMs){
  if(!$Status -or $Status.ok -ne $true -or $Status.queryOk -ne $true -or $Status.error){return $false}
  $at=$Status.observedAt
  if($at -isnot [long] -and $at -isnot [int] -and $at -isnot [double]){return $false}
  if(!($at -gt 0 -and $at -le $NowMs -and ($NowMs - $at) -le 180000L)){return $false}
  foreach($row in $Status.windows){
    if(!$row){continue}
    $left=$row.remaining
    if($left -isnot [int] -and $left -isnot [long] -and $left -isnot [double] -and $left -isnot [decimal]){continue}
    if(!($left -ge 0 -and $left -le 10)){continue}
    $reset=$row.resetsAt
    if($null -ne $reset){
      if($reset -isnot [int] -and $reset -isnot [long] -and $reset -isnot [double]){continue}
      if(!([double]$reset -gt ($NowMs/1000.0))){continue}
    }
    return $true
  }
  return $false
}
function Get-LowQuotaSprite([string]$Id){
  $entry=$script:lowQuotaArt.$Id
  if(!$entry -or $entry.sheet -notin 2,3 -or $entry.box.Count -ne 4){throw 'Missing low-quota frame'}
  $path=Join-Path $script:appDir ('assets\low-quota-'+$entry.sheet+'.png')
  $sheet=Read-WidgetCharacterImage $path
  $box=$entry.box
  $rect=[Windows.Int32Rect]::new($box[0],$box[1],$box[2],$box[3])
  $frame=[Windows.Media.Imaging.CroppedBitmap]::new($sheet,$rect)
  $frame.Freeze()
  return $frame
}
function Get-ObserverDraw([string]$Pool,[object[]]$Items){
  if(!$Items.Count){return $null}
  if(!$script:obsPools.ContainsKey($Pool) -or !$script:obsPools[$Pool].Count){
    $list=[Collections.ArrayList]::new()
    foreach($v in $Items){$null=$list.Add($v)}
    $script:obsPools[$Pool]=$list
  }
  $bag=$script:obsPools[$Pool]
  $i=Get-Random -Minimum 0 -Maximum $bag.Count
  if($bag.Count-gt 1 -and $bag[$i]-eq $script:obsLast[$Pool]){$i=($i+1)%$bag.Count}
  $item=$bag[$i];$bag.RemoveAt($i);$script:obsLast[$Pool]=$item
  return $item
}
function Reset-ObserverFace{
  $script:obsSkin='';$script:obsFaces=$null;$script:obsAtlas=$null
  $script:obsFace='';$script:obsFrame=-1;$script:obsThinkFrame=$null
  $script:obsPokeSerial=0;$script:obsSeenPoke=-1;$script:obsPokeUntil=0
  $script:obsCombo=0;$script:obsLastPoke=0
  $script:obsDoneEpoch=-1;$script:obsUsePrize=$false
  $script:obsFirstTap=$true;$script:obsPendingText=$null
}
Reset-ObserverFace
function Get-ObserverSprite([int]$Slot){
  if($Slot -eq -10){return Get-LowQuotaSprite $script:obsSkin}
  if($Slot -in -8,-9){return Get-DragonSprite $Slot}
  # Each costume owns its own three action images. Never borrow another skin.
  if($Slot -le -5){
    $name=switch($Slot){-5{'tea'} -6{'guard'} -7{'prize'} default{throw 'Invalid action frame'}}
    return Read-WidgetCharacterImage (Join-Path $script:appDir ('assets\'+$script:obsSkin+'-'+$name+'.png'))
  }
  if($Slot-lt 0){
    $name=switch($Slot){-2{'eat'} -3{'poke'} -4{'done'} default{throw 'Invalid bonus frame'}}
    if($script:obsSkin-ne 'white-main'){throw 'Bonus frame belongs to another outfit'}
    return Read-WidgetCharacterImage (Join-Path $script:appDir ('assets\white-'+$name+'.png'))
  }
  $id=$script:obsSkin
  if(!$script:obsAtlas){
    $script:obsAtlas=Read-WidgetCharacterImage (Join-Path $script:appDir ('assets\'+$id+'-atlas.png'))
  }
  $box=$script:obsLayouts.$id[$Slot]
  if($box.Count-ne 4){throw 'Missing sprite coordinates'}
  $rect=[Windows.Int32Rect]::new($box[0],$box[1],$box[2],$box[3])
  $im=[Windows.Media.Imaging.CroppedBitmap]::new($script:obsAtlas,$rect)
  $im.Freeze()
  return $im
}
function Set-ObserverFace([string]$Name){
  if($script:widgetMusic.Enabled){return}
  $id=$script:characterId
  if(!$script:obsLayouts.$id){
    # Classic has a low-quota portrait but no wardrobe animation atlas.
    if(!$script:lowQuotaArt.$id){$script:obsFace='';$script:obsFrame=-1;return}
    if($Name -ne 'dazed'){$Name='idle'}
  }
  if($script:obsSkin-ne $id -or !$script:obsFaces){
    $script:obsSkin=$id;$script:obsAtlas=$null;$script:obsThinkFrame=$null
    $script:obsFaces=@{'-1'=@{image=$script:bitmap;alpha=$script:alphaBitmap;stride=$script:alphaStride;pixels=$script:alphaPixels}}
  }
  $ms=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  $slot=-1
  if($Name -eq 'dazed'){$slot=-10;$script:obsThinkFrame=$null}
  elseif($Name -eq 'cover'){$slot=-8}
  elseif($Name -eq 'peek'){$slot=-9}
  elseif($Name-eq 'eat'){
    if($null-eq $script:obsThinkFrame -or $ms-ge $script:obsThinkUntil -or $script:obsSeenTurn-ne $script:obsBusyStart){
      $choices=if($script:obsLayouts.$id.Count -eq 4){@(0,1,-5)}else{@(0,1,2,-5)};if($id-eq 'white-main'){$choices+=-2}
      $script:obsThinkFrame=Get-ObserverDraw ($id+'.think') $choices
      $script:obsThinkUntil=$ms+(Get-Random -Minimum 18000 -Maximum 30001)
      # A yawn is a short beat. Let her settle into the cheek-resting
      # pose after it instead of holding her mouth open for half a minute.
      if($id -eq 'white-tassel' -and $script:obsThinkFrame -eq 1){$script:obsThinkUntil=$ms+1850}
      $script:obsSeenTurn=$script:obsBusyStart
    }
    $slot=$script:obsThinkFrame
  }elseif($Name-eq 'poke'){
    if($script:obsSeenPoke-ne $script:obsPokeSerial -or $script:obsFace-ne 'poke'){
      # Snapshot before the dialogue consumes the combo on the third tap.
      if($script:obsCombo -ge 3){$script:obsPokeFrame=-7}
      elseif($script:obsCombo -eq 2){$script:obsPokeFrame=-6}
      else{
        $choices=if($script:obsLayouts.$id.Count -eq 4){@(2,3)}else{@(3,4,5)};if($id-eq 'white-main'){$choices+=-3}
        $script:obsPokeFrame=Get-ObserverDraw ($id+'.poke') $choices
      }
      $script:obsSeenPoke=$script:obsPokeSerial
    }
    $slot=$script:obsPokeFrame
  }elseif($Name-eq 'done'){
    # Alternate once per completion bubble, never on its one-second refresh.
    if($script:obsDoneEpoch -ne $script:bubbleEpoch){
      $script:obsDoneEpoch=$script:bubbleEpoch
      $script:obsUsePrize=!$script:obsUsePrize
    }
    $slot=if($script:obsUsePrize){-7}elseif($id-eq 'white-main'){-4}elseif($script:obsLayouts.$id.Count -eq 4){3}else{5}
  }else{$script:obsThinkFrame=$null}
  $key=[string]$slot
  if(!$script:obsFaces.ContainsKey($key)){
    try{
      $im=Get-ObserverSprite $slot
      $a=if($im.Format -eq [Windows.Media.PixelFormats]::Bgra32){$im}else{[Windows.Media.Imaging.FormatConvertedBitmap]::new($im,[Windows.Media.PixelFormats]::Bgra32,$null,0)}
      if(!$a.IsFrozen){$a.Freeze()};$stride=$im.PixelWidth*4;$px=[byte[]]::new($stride*$im.PixelHeight)
      $a.CopyPixels($px,$stride,0)
      $script:obsFaces[$key]=@{image=$im;alpha=$a;stride=$stride;pixels=$px}
    }catch{Write-ObserverError $_;$key='-1';$slot=-1}
  }
  $v=$script:obsFaces[$key]
  if($script:ui.Girl.Source -ne $v.image){
    Remember-ObserverSprite $script:ui.Girl.Source $id $script:obsFrame
  }
  $script:obsFace=$Name;$script:obsFrame=$slot
  if($script:ui.Girl.Source-eq $v.image){return}
  $script:bitmap=$v.image;$script:alphaBitmap=$v.alpha;$script:alphaStride=$v.stride;$script:alphaPixels=$v.pixels
  $script:ui.Girl.Source=$v.image
  if($script:widgetColors){
    foreach($overlay in @($script:widgetColors.halo,$script:widgetColors.tint)){
      if($overlay -and $overlay.OpacityMask){$overlay.OpacityMask.ImageSource=$v.image}
    }
  }
}
function Tick-ObserverFace{
  if($script:def.Hit -and ($script:ui.Girl.IsHitTestVisible -ne [bool]$script:widgetMusic.Enabled)){Set-DragonHitMode}
  if($script:widgetMusic.Enabled){$script:spring.Release=$false;$script:obsFace='';$script:motionKey='music';return}
  if($script:def.Until){
    $face=$script:def.Pose
    Set-ObserverFace $face
    Set-ObserverMotion $face
    return
  }
  $ms=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  if($script:spring.ReleasingUntil -gt $ms -and $script:obsMotion -and $script:obsPokeUntil -le $ms -and $script:window.IsVisible -and ($script:collapsed -or $script:bubbleMode -ne 'completion')){return}
  $busy=@($script:obsData.recent|Where-Object {$_.start -and !$_.end -and $ms-[Math]::Max([long]$_.at,[long]$_.start)-ge 0 -and $ms-[Math]::Max([long]$_.at,[long]$_.start)-lt 75000})
  $script:obsBusyStart=if($busy.Count){($busy|Measure-Object start -Maximum).Maximum}else{0}
  $face=if($script:obsPokeUntil-gt $ms){'poke'}elseif(!$script:collapsed -and $script:bubbleMode-eq 'completion'){'done'}elseif(
    $script:lowQuotaArt.($script:characterId) -and (Test-ObserverLowQuota $script:status $ms)
  ){'dazed'}elseif($busy.Count){'eat'}else{'idle'}
  Set-ObserverFace $face;Set-ObserverMotion $face
}
function Invoke-ObserverPoke{
  try{
    $ms=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $script:obsCombo=[Math]::Max(1,[int]$script:def.Hits)
    $script:obsLastPoke=$ms;$script:obsPokeUntil=$ms+1150
    $script:obsPokeSerial++;$script:motionKey=''
    Tick-ObserverFace
    if(!$script:obsPokeTimer){
      $script:obsPokeTimer=[Windows.Threading.DispatcherTimer]::new()
      $script:obsPokeTimer.Add_Tick({param($s,$e)$s.Stop();try{Tick-ObserverFace}catch{Write-ObserverError $_}})
    }
    $script:obsPokeTimer.Stop()
    $script:obsPokeTimer.Interval=[TimeSpan]::FromMilliseconds(1160)
    $script:obsPokeTimer.Start()
  }catch{Write-ObserverError $_}
}
