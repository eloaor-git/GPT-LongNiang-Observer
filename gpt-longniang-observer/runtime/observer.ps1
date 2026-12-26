# Integrated WPF usage observer. Only read status.json and numeric observations.
function Write-ObserverError($Record){
  try{[IO.File]::WriteAllText((Join-Path $script:dataDir 'observer-error.txt'),($Record.Exception.GetType().Name+' '+$Record.Exception.Message+' '+$Record.ScriptStackTrace),[Text.Encoding]::UTF8)}catch{}
}
function Format-ObserverNumber($v){
  if($null-eq $v){return '—'}
  $v=[double]$v
  if($v-ge 1e9){return ($v/1e9).ToString('0.##')+'B'}
  if($v-ge 1e6){return ($v/1e6).ToString('0.##')+'M'}
  if($v-ge 1e3){return ($v/1e3).ToString('0.##')+'k'}
  return $v.ToString('0')
}
function Format-ObserverClock([long]$Seconds,[switch]$Brief){
  if($Seconds-le 0){return '等待刷新'}
  $ts=[TimeSpan]::FromSeconds($Seconds)
  if($Brief){
    if($ts.Days){return ('{0}天{1:D2}时{2:D2}分' -f $ts.Days,$ts.Hours,$ts.Minutes)}
    return ('{0:D2}:{1:D2}:{2:D2}' -f $ts.Hours,$ts.Minutes,$ts.Seconds)
  }
  $d=if($ts.Days){[string]$ts.Days+' 天 '}else{''}
  return $d+('{0:D2}:{1:D2}:{2:D2}' -f $ts.Hours,$ts.Minutes,$ts.Seconds)
}
function Format-ObserverTime($ms,$format='HH:mm:ss'){
  if(!$ms){return '—'}
  return [DateTimeOffset]::FromUnixTimeMilliseconds([long]$ms).ToLocalTime().ToString($format)
}
function Format-ObserverCache($usage){
  if(!$usage -or !$usage.input){return '—'}
  return (100.0*$usage.cached/$usage.input).ToString('0.#')+'%'
}
function Format-ObserverPercent([double]$value){
  if($value-gt 0 -and $value-lt 0.1){return '<0.1%'}
  if($value-lt 100 -and $value-gt 99.9){return '>99.9%'}
  return $value.ToString('0.#')+'%'
}
function Request-ObserverRefresh{
  $ms=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  if($ms-$script:obsRequested-lt 3000){return}
  $script:obsRequested=$ms;Request-Refresh
  if($script:obsWin){$script:od.Sync.Content='刷新中…';$script:od.Sync.IsEnabled=$false}
}
function Initialize-Observer{
  $script:obsWin=$null;$script:obsData=$null;$script:obsStamp=0;$script:obsRange=7;$script:obsRequested=0
  $script:obsKey='';$script:obsDay='';$script:obsLocalFile=Join-Path $script:dataDir 'observer-local.json'
  foreach($key in 'ObserverStrip','ObserverHint','ObserverOpen','ObserverTotals','ObserverTotalsBox'){$script:ui[$key]=$script:window.FindName($key)}
  $script:ui.ObserverOpen.Add_Click({param($s,$e)$e.Handled=$true;Open-Observer})
}
function Add-ObserverMenu{
  $item=Add-SettingsAction '用量观察窗' {Open-Observer} -Description '重置倒计时、会话详情和每日 Token' -ReturnItem
  $script:context.Items.Remove($item);$script:context.Items.Insert(0,$item)
}
function Read-ObserverStats{
  if(![IO.File]::Exists($script:obsLocalFile)){$script:obsData=$null;$script:obsStamp=0;return}
  $stamp=[IO.File]::GetLastWriteTimeUtc($script:obsLocalFile).Ticks
  if($stamp-ne $script:obsStamp){
    try{
      $value=([IO.File]::ReadAllText($script:obsLocalFile,[Text.Encoding]::UTF8)|ConvertFrom-Json)
      if($value.days.Count-eq 30){$script:obsData=$value;$script:obsStamp=$stamp}
    }catch{}
  }
}
function Format-ObserverPoints([double]$v){
  if($v-gt 0 -and $v-lt .01){return '<0.01'}
  return $v.ToString('0.##')
}
function Format-ObserverWindow($q){
  if($q.minutes-eq 10080){return '周'}
  if($q.minutes-eq 300){return '5 小时'}
  return Get-QuotaWindowLabel $q '订阅'
}
function Format-ObserverQuotaSum($r){
  if(!$r.quota){return '暂无读数'}
  $lines=foreach($q in $r.quota){
    $period=if($q.minutes-eq 10080){'每周'}else{Format-ObserverWindow $q}
    $amount=if($q.points-gt 0){(Format-ObserverPoints $q.points)+' 个百分点'}elseif($q.readings-lt 2){'等待读数'}else{'未见增量'}
    $plan=if(@($r.quota|Where-Object {$_.minutes-eq $q.minutes}).Count-gt 1){$q.plan+' '}else{''}
    "$plan$period  $amount"
  }
  return $lines -join [Environment]::NewLine
}
function Get-ObserverTotalsTip($r){
  if(!$r.usage){return ''}
  $u=$r.usage
  $lines=@(('对话共 {0:N0} Token，输入 {1:N0}，输出 {2:N0}' -f $u.total,$u.input,$u.output))
  foreach($q in $r.quota){
    $label=Format-ObserverWindow $q
    $gap=if($q.partial){'，已跳过采样间断'}else{''}
    $lines+=($label+'额度估算 '+(Format-ObserverPoints $q.points)+' 个百分点 · '+$q.cycles+' 个周期，相关账户增量 '+(Format-ObserverPoints $q.observed)+' 个百分点'+$gap)
  }
  if($r.quota){
    $lines+='账户读数每次上升时，按各对话在该段新增的 Token 占比分摊。不同模型、缓存和其他设备会影响估算。'
  }else{$lines+='这段对话缺少可比较的额度记录。'}
  return $lines -join [Environment]::NewLine
}
function Get-ObserverShortTotal($r,$minutes){
  if(!$r.usage){return ''}
  $text=(Format-ObserverNumber $r.usage.total)+' Token'
  $q=@($r.quota|Where-Object {$_.minutes-eq $minutes -and $_.points-gt 0 -and $_.plan-eq $script:status.plan})[0]
  if($q){$text+=' · '+(Format-ObserverWindow $q)+'≈'+(Format-ObserverPoints $q.points)+'%'}
  return $text
}
function Get-ObserverDaySpend($values){
  $sums=@{}
  $status=$script:status
  if(!$status.plan -or $status.accountVerified-eq $false -or !$status.accountKey -or !$status.ok){return '账户增量 · 等待核对'}
  $nowSec=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  foreach($d in $values){
    if(!$d.limits){continue}
    foreach($v in $d.limits){
      if($v.plan-ne $status.plan -or !$v.minutes -or !$v.reset){continue}
      foreach($w in $status.windows){
        if($w.minutes-eq $v.minutes -and $w.resetsAt-gt $nowSec -and [Math]::Abs([double]$w.resetsAt-$v.reset)-le 2){
          $sums[[string]$v.minutes]+=[double]$v.points;break
        }
      }
    }
  }
  if(!$sums.Count){return '本期额度 · 暂无可比增量'}
  $lines=foreach($key in ($sums.Keys|Sort-Object {[long]$_})){
    (Get-QuotaWindowLabel @{minutes=[int]$key} '订阅')+' '+(Format-ObserverPoints $sums[$key])+' 个百分点'
  }
  return '本期观测增量 · '+($lines -join ' / ')
}
function Get-ObserverCompletion{
  $text='回复已完成'
  if(!$script:observerSession){return $text}
  $row=@($script:obsData.recent|Where-Object {$_.key -and $script:observerSession.EndsWith([string]$_.key) -and [Math]::Abs([double]$_.end-$script:observerEndedAt)-lt 1200})[0]
  if($row.turn.total){
    $text='回复完成 · 本轮 '+(Format-ObserverNumber $row.turn.total)
    $text+=[Environment]::NewLine+'对话共 '+(Format-ObserverNumber $row.usage.total)+' Token'
    $q=@($row.quota|Where-Object {$_.points-gt 0 -and $_.plan-eq $script:status.plan})[-1]
    if($q){$text+=[Environment]::NewLine+(Format-ObserverWindow $q)+'额度约 '+(Format-ObserverPoints $q.points)+'%'}
  }
  return $text
}
function Sync-Observer{
  Read-ObserverStats
  $now=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  $state=$script:status
  $rows=@($state.windows|Where-Object {$null-ne $_})
  $stale=$state.error -or $state.queryOk-ne $true -or !$state.observedAt -or ($now-([double]$state.observedAt/1000))-gt 180
  $pending=$script:obsRequested-gt [long]$state.checkedAt -and $now*1000-$script:obsRequested-lt 32000
  $unverified=$state.accountVerified-eq $false
  $anyExpired=@($rows|Where-Object {$_.resetsAt -and $_.resetsAt-le $now}).Count-gt 0
  $script:ui.Header.Text=if(!$rows.Count){if($pending -or !$state -or $state.error -like '正在*'){'正在读取'}else{'暂无额度'}}elseif($anyExpired){'重置待确认'}elseif($stale){'上次剩余'}elseif($unverified){'账户待确认'}elseif($pending){'正在刷新'}else{'剩余额度'}
  $script:ui.ObserverHint.Visibility=if(!$rows.Count){'Visible'}else{'Collapsed'}
  $script:ui.ObserverHint.Text=if($pending){'正在连接 Codex…'}elseif($state.error){[string]$state.error}else{'等待读取订阅额度'}
  $script:ui.ObserverStrip.Visibility=if($rows.Count-eq 1){'Visible'}else{'Collapsed'}
  $active=if($script:obsKey){@($script:obsData.recent|Where-Object {$_.key-eq $script:obsKey})[0]}else{@($script:obsData.recent)[0]}
  $script:obsTotalsTip=Get-ObserverTotalsTip $active
  $script:ui.ObserverTotalsBox.Visibility=if($rows.Count-eq 1 -and $active.usage){'Visible'}else{'Collapsed'}
  $script:ui.ObserverTotals.Text=if($rows.Count-eq 1){Get-ObserverShortTotal $active $rows[0].minutes}else{''}
  $ctx=$active.context
  $script:ui.ObserverStrip.Text=if($stale -or $unverified){'上次读取  '+(Format-ObserverTime $state.observedAt)}elseif($ctx.cap -and ($now*1000-$script:obsData.at)-lt 65000){
    '上下文占用 '+(Format-ObserverPercent (100.0*$ctx.used/$ctx.cap))+'  ·  '+(Format-ObserverNumber $ctx.used)
  }else{'官方读取  '+(Format-ObserverTime $state.observedAt)}
  foreach($row in (Get-QuotaRows)){
    if($row.window -and (!$row.window.resetsAt -or $row.window.resetsAt-gt $now)){$script:ui[$row.prefix+'Left'].Text=Format-ObserverPercent $row.window.remaining}
  }
  if($script:bubbleMode-eq 'completion' -and !$script:collapsed){
    $note=Get-ObserverCompletion
    if($note-ne $script:ui.QuoteText.Tag -and $note-ne $script:ui.QuoteText.Text){$script:ui.QuoteText.Text=$note;Fit-QuoteText;Set-WidgetSceneLayout}
  }
  if(!$script:obsWin){return}
  $o=$script:od
  $o.Sync.Content=if($pending){'刷新中…'}else{'刷新额度'};$o.Sync.IsEnabled=!$pending
  $o.Plan.Text=if($state.planLabel){[string]$state.planLabel}else{'Codex'}
  $o.Source.Text=if(!$rows.Count){'Codex 官方接口'}else{$prefix=if($unverified){'账户待确认'}elseif($stale){'上次读数'}else{'官方读取'};$prefix+'  '+(Format-ObserverTime $state.observedAt)}
  $note=if(!$rows.Count){$script:ui.ObserverHint.Text}elseif($anyExpired){'已到重置时间，正在等待新读数。'}elseif($unverified){'账户待确认，仅展示本次返回值。'}elseif($stale){'上次有效读数，等待核对。请留意更新时间。'}else{''}
  $o.Alert.Text=$note;$o.Alert.Visibility=if($note){'Visible'}else{'Collapsed'}
  $limitKey=[string]$script:statusStamp+'/'+$rows.Count+'/'+$stale
  if($script:obsLimitKey-ne $limitKey){
    $o.Limits.Children.Clear();$script:obsLimits=@()
    foreach($r in $rows){
      $card=[Windows.Markup.XamlReader]::Parse($script:limitXaml)
      $o.Limits.Children.Add($card)|Out-Null
      $map=@{row=$r}
      foreach($key in 'Label','Remaining','Used','Clock','Fixed','Track','Bar','More'){$map[$key]=$card.FindName($key)}
      $map.Label.Text=(Get-QuotaWindowLabel $r '订阅')+'剩余'
      $more=if($r.kind-eq 'individual' -and $null-ne $r.amountRemaining){'个人限额剩余 '+$r.amountRemaining+' / '+$r.total}elseif($r.change.points -and !$stale){(Format-ObserverTime $r.change.from 'HH:mm')+' – '+(Format-ObserverTime $r.change.to 'HH:mm')+'  账户用量增加 '+([double]$r.change.points).ToString('0.##')+' 个百分点'}else{''}
      $map.More.Text=$more
      $script:obsLimits+=,$map
    }
    $script:obsLimitKey=$limitKey
  }
  foreach($m in $script:obsLimits){
    $r=$m.row;$expired=$r.resetsAt -and $r.resetsAt-le $now
    $ink=if($expired -or $stale){'#867E9D'}elseif($r.remaining-le 10){'#B64751'}elseif($r.remaining-le 25){'#B06520'}else{'#7352BC'}
    $m.Remaining.Text=if($expired){'—'}else{Format-ObserverPercent $r.remaining}
    $m.Used.Text=if($expired){'待更新'}else{'账户本期已用 '+(Format-ObserverPercent $r.used)}
    $m.Remaining.Foreground=$ink;$m.Bar.Background=$ink
    $track=if($m.Track.ActualWidth-gt 0){$m.Track.ActualWidth}else{386}
    $m.Bar.Width=if($expired){0}else{[Math]::Round($track*$r.remaining/100,1)}
    $m.Clock.Text=if($expired){'已到重置时间'}elseif($r.resetsAt){(Format-ObserverClock ([long]$r.resetsAt-$now))+' 后重置'}else{'未提供重置时间'}
    $m.Fixed.Text=if($r.resetsAt){(Format-ObserverTime ([long]$r.resetsAt*1000) 'MM/dd HH:mm')+'  本地'}else{''}
    $m.More.Visibility=if($m.More.Text -and !$expired){'Visible'}else{'Collapsed'}
  }
  Update-ObserverSession
  if($script:obsChartKey-ne ([string]$script:obsStamp+'/'+$script:obsRange+'/'+$script:statusStamp+'/'+$anyExpired)){Update-ObserverChart}
  $o.Foot.Text=if(!$script:obsData){'等待本机计数…'}elseif($now*1000-$script:obsData.at-gt 65000 -or $script:obsData.missing){'本机记录可能不完整  ·  上次统计 '+(Format-ObserverTime $script:obsData.at)}else{'本机主会话含归档  ·  缓存计入输入，推理计入输出'}
}
$script:limitXaml=@'
<StackPanel xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Margin="0,8,0,0">
 <Grid>
  <StackPanel Orientation="Horizontal"><TextBlock Name="Label" FontSize="13" VerticalAlignment="Center"/><TextBlock Name="Remaining" FontFamily="Segoe UI" FontWeight="Bold" FontSize="26" Margin="10,-4,0,0"/></StackPanel>
  <TextBlock Name="Used" HorizontalAlignment="Right" VerticalAlignment="Center" Foreground="#706786"/>
 </Grid>
 <Border Background="#EEEAF8" CornerRadius="4" Height="8" Margin="0,5,0,7" ClipToBounds="True"><Grid Name="Track"><Border Name="Bar" HorizontalAlignment="Left" CornerRadius="4"/></Grid></Border>
 <Grid><TextBlock Name="Clock" Foreground="#534678" FontWeight="SemiBold"/><TextBlock Name="Fixed" HorizontalAlignment="Right" Foreground="#756F8D"/></Grid>
 <TextBlock Name="More" Foreground="#73658E" FontSize="11.5" Margin="0,4,0,0"/>
</StackPanel>
'@

function Get-ObserverLabels{
  $labels=@{}
  try{
    $homePath=if($env:CODEX_HOME){$env:CODEX_HOME}else{Join-Path $env:USERPROFILE '.codex'}
    $f=Join-Path $homePath 'session_index.jsonl'
    if([IO.File]::Exists($f) -and (Get-Item -LiteralPath $f).Length-lt 4MB){
      foreach($line in [IO.File]::ReadLines($f,[Text.Encoding]::UTF8)){
        try{$j=$line|ConvertFrom-Json;if($j.id -match '([a-fA-F0-9]{12})$' -and $j.thread_name){
          $id=$Matches[1];$title=([string]$j.thread_name -replace '\s+',' ').Trim()
          $labels[$id]=$title.Substring(0,[Math]::Min(24,$title.Length))
        }}catch{}
      }
    }
  }catch{}
  return $labels
}
function Update-ObserverSession{
  $o=$script:od;$items=@($script:obsData.recent|Where-Object {$null-ne $_})
  $signature=(@($items.key)|Sort-Object)-join '-'
  if(!$o.Pick.IsDropDownOpen -and ($script:obsSignature-ne $signature -or !$o.Pick.Items.Count)){
    $script:obsChanging=$true
    try{
      $script:obsSignature=$signature;$o.Pick.Items.Clear()
      $script:obsTitles=Get-ObserverLabels
      $o.Pick.Items.Add('最近活跃')|Out-Null;$script:obsKeys=@('');$idx=0
      foreach($i in $items){
        $title=$script:obsTitles[$i.key]
        if(!$title){$title='会话 '+$i.key.Substring([Math]::Max(0,$i.key.Length-4))}
        $o.Pick.Items.Add((Format-ObserverTime $i.at 'MM/dd HH:mm')+'  '+$title)|Out-Null
        $script:obsKeys+=,$i.key
        if($i.key-eq $script:obsKey){$idx=$o.Pick.Items.Count-1}
      }
      if($script:obsKey -and !$idx){
        $idx=$o.Pick.Items.Add('所选会话暂无记录');$script:obsKeys+=,$script:obsKey
      }
      $o.Pick.SelectedIndex=$idx
    }finally{$script:obsChanging=$false}
  }
  $r=if($script:obsKey){@($items|Where-Object {$_.key-eq $script:obsKey})[0]}else{$items[0]}
  if(!$o.Pick.IsDropDownOpen -and $o.Pick.Items.Count){
    $s=if($items.Count){$script:obsTitles[$items[0].key]}else{''}
    if(!$s -and $items.Count){$s=Format-ObserverTime $items[0].at}
    $name=if($s){'最近活跃 · '+$s}else{'最近活跃'}
    if($o.Pick.Items[0]-ne $name){$script:obsChanging=$true;try{$o.Pick.Items[0]=$name;if(!$script:obsKey){$o.Pick.SelectedIndex=0}}finally{$script:obsChanging=$false}}
  }
  $usage=$r.usage;$ctx=$r.context
  if($ctx.cap){
    $ratio=[Math]::Min(1.0,[double]$ctx.used/$ctx.cap)
    $o.Ctx.Text=(Format-ObserverNumber $ctx.used)+' / '+(Format-ObserverNumber $ctx.cap)+'   '+(Format-ObserverPercent (100*$ratio))
    $o.Ctx.ToolTip=([long]$ctx.used).ToString('N0')+' / '+([long]$ctx.cap).ToString('N0')+' Token'
    $width=if($o.CtxTrack.ActualWidth){$o.CtxTrack.ActualWidth}else{386}
    $o.CtxBar.Width=[Math]::Round($width*$ratio,1)
    $o.CtxBar.Background=if($ratio-ge .9){'#D57155'}else{'#779CE5'}
  }else{$o.Ctx.Text='等待新读数';$o.Ctx.ToolTip=$null;$o.CtxBar.Width=0}
  $o.TurnLabel.Text=if($r.end){'上轮 Token'}else{'本轮 Token'}
  $o.Turn.Text=Format-ObserverNumber $r.turn.total;$o.Cache.Text=Format-ObserverCache $usage
  $o.Total.Text=if($usage){([long]$usage.total).ToString('N0')}else{'—'}
  $o.Total.FontSize=if($o.Total.Text.Length-gt 12){16}else{21}
  $o.QuotaSum.Text=Format-ObserverQuotaSum $r
  $o.QuotaNote.Text=if(!$r.quota){'当前对话缺少额度记录，仅显示可读取的 Token。'}elseif($r.quota.shared -contains $true){'有并行对话，按新增 Token 占比分摊账户增量。'}else{'按本机账户增量估算，悬停可查看计算依据。'}
  if($r.incomplete){$o.QuotaNote.Text+=' 计数有中断。'}
  $o.Totals.ToolTip=Get-ObserverTotalsTip $r
  $o.Turn.ToolTip=if($r.turn){('本轮 {0:N0}  ·  输入 {1:N0}  ·  输出 {2:N0}' -f $r.turn.total,$r.turn.input,$r.turn.output)}else{$null}
  $o.Total.ToolTip=if($usage){('会话 {0:N0}  ·  输入 {1:N0}  ·  输出 {2:N0}' -f $usage.total,$usage.input,$usage.output)}else{$null}
  $o.Cache.ToolTip=if($usage){('缓存输入 {0:N0} / 总输入 {1:N0}' -f $usage.cached,$usage.input)}else{$null}
  $o.Split.Text=if($usage){'输入 '+(Format-ObserverNumber $usage.input)+'  ·  输出 '+(Format-ObserverNumber $usage.output)+'  ·  推理 '+(Format-ObserverNumber $usage.reasoning)+'  ·  '+(Format-ObserverTime $r.at 'MM/dd HH:mm')}else{'尚无可用会话计数'}
}
function Update-ObserverDay{
  $o=$script:od
  foreach($child in $o.Bars.Children){
    $d=$child.Tag;$selected=$d.date-eq $script:obsDay
    $child.Child.Background=if($selected){'#7453C5'}elseif(!$d.total){'#E4E1EE'}else{'#C6B8F0'}
    $child.Background=if($selected){'#F1EDFC'}else{'Transparent'}
    if(!$selected){continue}
    $o.Day.Text=$d.date.Replace('-',' / ')
    $o.DaySum.Text=if($d.total){([long]$d.total).ToString('N0')+' Token'}else{'无计数记录'}
    $o.DaySpend.Text=Get-ObserverDaySpend @($d)
    $o.DaySplit.Text='输入 '+(Format-ObserverNumber $d.input)+' · 输出 '+(Format-ObserverNumber $d.output)+' · 缓存 '+(Format-ObserverCache $d)+' · 推理 '+(Format-ObserverNumber $d.reasoning)
    $o.DaySplit.ToolTip=('输入 {0:N0}（含缓存 {1:N0}）  ·  输出 {2:N0}（含推理 {3:N0}）' -f $d.input,$d.cached,$d.output,$d.reasoning)
  }
}
function Update-ObserverChart{
  $o=$script:od;$n=$script:obsRange
  foreach($i in 7,14,30){
    $button=$o['D'+$i];$button.Background=if($i-eq $n){'#7453C5'}else{'#F1EFFA'}
    $button.Foreground=if($i-eq $n){'White'}else{'#635889'}
  }
  $days=@($script:obsData.days|Where-Object {$_.date}|Select-Object -Last $n)
  $o.Bars.Children.Clear()
  if(!$days.Count){$o.Day.Text='正在统计本机用量…';$o.DaySum.Text='';$o.DaySplit.Text='';$o.RangeTotal.Text='';$o.RangeSpend.Text='';$o.DaySpend.Text='';return}
  $o.RangeSpend.Text=Get-ObserverDaySpend $days
  if($script:obsDay -notin $days.date -or ($script:obsPrevDate -and $script:obsDay-eq $script:obsPrevDate)){$script:obsDay=$days[-1].date}
  $script:obsPrevDate=$days[-1].date
  $figures=$days|Measure-Object total -Maximum -Sum
  $max=[Math]::Max(1.0,[double]$figures.Maximum)
  $o.From.Text=$days[0].date.Substring(5).Replace('-','/')
  $o.RangeTotal.Text='共 '+(Format-ObserverNumber $figures.Sum);$o.RangeTotal.ToolTip=([long]$figures.Sum).ToString('N0')+' Token'
  foreach($d in $days){
    $box=[Windows.Controls.Border]::new();$box.Tag=$d;$box.Cursor='Hand';$box.CornerRadius=[Windows.CornerRadius]::new(5)
    $box.Padding=[Windows.Thickness]::new($(if($n-eq 7){9}elseif($n-eq 14){4}else{1.5}),0,$(if($n-eq 7){9}elseif($n-eq 14){4}else{1.5}),2)
    $bar=[Windows.Controls.Border]::new();$bar.VerticalAlignment='Bottom';$bar.CornerRadius=[Windows.CornerRadius]::new(4,4,2,2)
    $bar.Height=if($d.total){[Math]::Max(4.0,[Math]::Round(72*$d.total/$max,1))}else{2}
    $box.Child=$bar;$box.ToolTip=$d.date+'   '+([long]$d.total).ToString('N0')+' Token'
    [Windows.Controls.ToolTipService]::SetInitialShowDelay($box,80)
    $box.Add_MouseLeftButtonUp({param($s,$e)$script:obsDay=$s.Tag.date;Update-ObserverDay;$e.Handled=$true})
    $o.Bars.Children.Add($box)|Out-Null
  }
  $expired=@($script:status.windows|Where-Object {$_.resetsAt -and $_.resetsAt-le [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()}).Count-gt 0
  $script:obsChartKey=[string]$script:obsStamp+'/'+$n+'/'+$script:statusStamp+'/'+$expired
  Update-ObserverDay
}

function New-ObserverWindow{
  $script:obsWin=[Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText((Join-Path $script:appDir 'runtime\observer.xaml'),[Text.Encoding]::UTF8))
  $win=$script:obsWin;$script:od=@{}
  foreach($name in ('Shell Scroll Grab Sync ClosePanel Plan Source Limits Alert Pick Ctx CtxTrack CtxBar TurnLabel Turn Total Totals QuotaSum QuotaNote Cache Split RangeTotal RangeSpend D7 D14 D30 Bars From PeriodInfo Day DaySum DaySplit DaySpend Foot' -split ' ')){
    $script:od[$name]=$win.FindName($name)
    if(!$script:od[$name]){throw "Missing control $name"}
  }
  $script:obsChartKey='';$script:obsLimitKey='';$script:obsSignature='';$script:obsChanging=$false
  $script:od.Grab.Add_MouseLeftButtonDown({param($s,$e)if($e.LeftButton-eq 'Pressed'){try{$script:obsWin.DragMove()}catch{}}})
  $script:od.ClosePanel.Add_Click({$script:obsWin.Close()})
  $script:od.Sync.Add_Click({Request-ObserverRefresh})
  $script:od.Pick.Add_SelectionChanged({param($s,$e)
    if(!$script:obsChanging -and $s.SelectedIndex-ge 0){
      $script:obsKey=$script:obsKeys[$s.SelectedIndex]
      try{Update-ObserverSession}catch{Write-ObserverError $_}
    }
  })
  foreach($i in 7,14,30){
    $script:od['D'+$i].Add_Click({param($s,$e)
      $script:obsRange=[int]$s.Tag
      try{Update-ObserverChart}catch{Write-ObserverError $_}
    })
  }
  $win.Add_PreviewKeyDown({param($s,$e)if($e.Key-eq 'Escape'){$s.Close()}})
  $win.Add_Closed({$script:obsWin=$null;$script:od=$null;$script:obsTitles=$null;$script:obsLimits=@()})
  Sync-Observer
}
function Open-Observer{
  try{
    if($script:obsWin){$script:obsWin.Activate()|Out-Null;return}
    New-ObserverWindow
    $win=$script:obsWin
    $area=[System.Windows.Forms.Screen]::FromHandle($script:widgetHandle).WorkingArea
    $dpi=[Math]::Max(1.0,[GptWidgetNative]::GetDpiForWindow($script:widgetHandle)/96.0)
    $script:od.Scroll.MaxHeight=[Math]::Max(180.0,$area.Height/$dpi-112)
    $win.Left=$area.Left/$dpi;$win.Top=$area.Top/$dpi
    $win.Show();$win.UpdateLayout()
    $frame=[GptWidgetNative]::Frame($script:widgetHandle)
    $dpi=[Math]::Max(1.0,[GptWidgetNative]::GetDpiForWindow($script:widgetHandle)/96.0)
    $w=[int]($win.ActualWidth*$dpi);$h=[int]($win.ActualHeight*$dpi)
    $x=if($frame.Left-$w+100*$dpi-gt $area.Left){$frame.Left-$w+100*$dpi}else{$frame.Right-100*$dpi}
    $x=[int][Math]::Max([double]$area.Left,[Math]::Min([double]$x,[double]($area.Right-$w)))
    $y=[int][Math]::Max([double]$area.Top,[Math]::Min([double]($frame.Bottom-$h),[double]($area.Bottom-$h)))
    $handle=[Windows.Interop.WindowInteropHelper]::new($win).Handle
    [GptWidgetNative]::SetWindowPos($handle,[IntPtr]::Zero,$x,$y,0,0,0x15)|Out-Null
    $win.Activate()|Out-Null
    if(!$script:status.ok -or [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()-$script:status.observedAt-gt 45000){Request-ObserverRefresh}
  }catch{Write-ObserverError $_;if($script:obsWin){$script:obsWin.Close()}}
}
