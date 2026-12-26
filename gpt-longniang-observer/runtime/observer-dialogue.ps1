# The first tap of each interaction always opens quota. Dialogue comes only
# after that; the user's existing quote file stays untouched.
$script:obsLines=@{
  'white-main'=@('龙角可不是按钮呀！','你又摸到我的呆毛了。','嘘，我在听键盘下雨。','银结歪了，帮我扶一下？','脸颊今天也很软吧？','摸头可以，别碰逆鳞哦。','小龙今日份的好运，分你一半。','我把尾巴收好啦，坐吧。')
  'white-cloud'=@('再戳，云朵要下雨啦。','这朵云说它也想被摸摸。','云朵借你靠五分钟。','刚从天上摘了一团棉花糖。','轻一点，肩上这朵在睡觉。','风来啦，帮我抓住披肩！','你猜哪朵云最像小龙？','给你留了一小片晴天。')
  'white-moon'=@('月牙听见你的愿望啦。','头饰叮了一下，是你吧？','月亮说，今天宜摸龙。','我的小月牙可不卖哦。','抓到一只偷摸祭司的手！','看，水滴里藏着月亮。','今晚的星光，给你留个座。','要不要抽一支月亮签？')
  'white-deer'=@('别把鹿角当衣架呀。','刚才有片叶子落到头上。','森林里的风有点痒。','嘘，小鹿听见你啦。','角上那片金叶是送你的。','你手里藏着松果吗？','又长出一根小树枝啦！','今天想去林间散个步吗？')
  'white-star'=@('帽子歪了，星星要掉啦。','找到你了，我的小行星。','别戳，望远镜要跑焦了。','今晚想看哪一颗星？','星图上怎么多了个指印？','有颗流星刚刚路过。','许个愿吧，我替你保密。','星星也在偷偷看你哦。')
  'white-berry'=@('草莓只剩一颗，分你半颗。','围巾软软的，要试试吗？','再戳一下就收草莓税！','草莓奶油沾到脸上了吗？','蝴蝶结是我自己系的哦。','手好凉，快来捂一捂。','今天是草莓味的抱抱。','红围巾里藏着一块饼干。')
  common=@('在呢在呢，听见啦。','你也歇一小会儿吧。','唔，刚刚好像有人叫我？','再靠近一点点。','偷偷给你比个心。','我可没有打瞌睡哦。','戳一下，回赠一个好心情。','嘿，看到你啦！')
  combo=@('三连戳！捕获一只小龙。','再戳就要咬鼠标啦！','好啦好啦，两边脸都给你摸。','呆毛被你戳成弹簧了！','这次换我戳你一下。','这么熟练，练过吧？')
  thinking=@('等等，我刚数到哪儿了？','脑袋正在冒热气呢。','让我先把这个想法接住！','差一点点，别挠我痒痒。','先记下这一下，等会儿还你。','小龙正在认真动脑筋。')
}
function Get-ObserverFeedback{
  if($script:def.Until){return Get-DragonLine 'again'}
  $id=$script:characterId
  if($script:dragonWords.$id){
    if($script:def.Hits -eq 3){return Get-DragonLine 'third'}
    if($script:obsBusyStart -and (Get-Random -Maximum 3) -eq 0){return Get-DragonLine 'busy'}
    return Get-DragonLine 'pet'
  }
  $pool=if($script:obsLines.ContainsKey($script:characterId)){$script:characterId}else{'common'}
  if($script:obsCombo-ge 3){$pool='combo';$script:obsCombo=0}
  elseif($script:obsBusyStart -and (Get-Random -Maximum 5)-eq 0){$pool='thinking'}
  elseif((Get-Random -Maximum 5)-eq 0){$pool='common'}
  return Get-ObserverDraw ('line.'+$pool) $script:obsLines[$pool]
}
function Get-ObserverQuote{
  if($script:obsPendingText){$line=$script:obsPendingText;$script:obsPendingText=$null;return $line}
  if($script:def.Until){
    $script:def.StageText=$false;$script:def.Dots=0L;$script:def.Tail=''
    return Get-DragonLine 'again'
  }
  return Get-WidgetBubbleQuote $script:dataDir
}
function Stop-ObserverReply{
  if($script:obsReplyTimer){$script:obsReplyTimer.Stop()}
  $script:obsQueuedText=$null;$script:obsQuotaUntil=0
}
function Invoke-ObserverTap{
  if($script:collapsed -or $script:obsFirstTap -or $script:bubbleMode-eq 'completion'){
    Stop-ObserverReply
    $script:obsFirstTap=$false;$script:obsCombo=1
    Show-Quota
    # Only rapid follow-up taps wait. The quota fades in over the first
    # 120 ms and stays readable before a queued response replaces it.
    $script:obsQuotaUntil=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()+320
    return
  }
  if($script:bubbleMode-eq 'quote' -and $script:bubbleTapAdvance){Hide-Quota;return}
  $delay=$script:obsQuotaUntil-[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
  if($delay-gt 0 -and $script:bubbleMode-eq 'quota'){
    if($script:bubbleTapAdvance -and $script:obsQueuedText){Hide-Quota;return}
    $script:obsQueuedText=Get-ObserverFeedback
    if(!$script:obsReplyTimer){
      $script:obsReplyTimer=[Windows.Threading.DispatcherTimer]::new([Windows.Threading.DispatcherPriority]::Input)
      $script:obsReplyTimer.Add_Tick({param($s,$e)
        $s.Stop()
        try{
          if(!$script:collapsed -and $script:bubbleMode-eq 'quota' -and $script:obsQueuedText){
            $script:obsPendingText=$script:obsQueuedText
            Stop-ObserverReply
            Switch-Scene 'quote'
          }else{Stop-ObserverReply}
        }catch{Write-ObserverError $_}
      })
    }
    $script:obsReplyTimer.Stop()
    $script:obsReplyTimer.Interval=[TimeSpan]::FromMilliseconds($delay)
    $script:obsReplyTimer.Start()
    return
  }
  Stop-ObserverReply
  $script:obsPendingText=Get-ObserverFeedback
  Switch-Scene 'quote'
}


$script:quoteLayoutHints['三连戳！捕获一只小龙。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['再戳就要咬鼠标啦！']=@{fontSize=32;width=188}
$script:quoteLayoutHints['好啦好啦，两边脸都给你摸。']=@{fontSize=30;width=236}
$script:quoteLayoutHints['呆毛被你戳成弹簧了！']=@{fontSize=32;width=188}
$script:quoteLayoutHints['这次换我戳你一下。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['这么熟练，练过吧？']=@{fontSize=32;width=188}
$script:quoteLayoutHints['在呢在呢，听见啦。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['你也歇一小会儿吧。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['唔，刚刚好像有人叫我？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['再靠近一点点。']=@{fontSize=32;width=236}
$script:quoteLayoutHints['偷偷给你比个心。']=@{fontSize=32;width=156}
$script:quoteLayoutHints['我可没有打瞌睡哦。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['戳一下，回赠一个好心情。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['嘿，看到你啦！']=@{fontSize=32;width=236}
$script:quoteLayoutHints['等等，我刚数到哪儿了？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['脑袋正在冒热气呢。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['让我先把这个想法接住！']=@{fontSize=32;width=220}
$script:quoteLayoutHints['差一点点，别挠我痒痒。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['先记下这一下，等会儿还你。']=@{fontSize=32;width=236}
$script:quoteLayoutHints['小龙正在认真动脑筋。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['草莓只剩一颗，分你半颗。']=@{fontSize=32;width=236}
$script:quoteLayoutHints['围巾软软的，要试试吗？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['再戳一下就收草莓税！']=@{fontSize=32;width=188}
$script:quoteLayoutHints['草莓奶油沾到脸上了吗？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['蝴蝶结是我自己系的哦。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['手好凉，快来捂一捂。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['今天是草莓味的抱抱。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['红围巾里藏着一块饼干。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['再戳，云朵要下雨啦。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['这朵云说它也想被摸摸。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['云朵借你靠五分钟。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['刚从天上摘了一团棉花糖。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['轻一点，肩上这朵在睡觉。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['风来啦，帮我抓住披肩！']=@{fontSize=32;width=220}
$script:quoteLayoutHints['你猜哪朵云最像小龙？']=@{fontSize=32;width=188}
$script:quoteLayoutHints['给你留了一小片晴天。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['别把鹿角当衣架呀。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['刚才有片叶子落到头上。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['森林里的风有点痒。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['嘘，小鹿听见你啦。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['角上那片金叶是送你的。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['你手里藏着松果吗？']=@{fontSize=32;width=188}
$script:quoteLayoutHints['又长出一根小树枝啦！']=@{fontSize=32;width=188}
$script:quoteLayoutHints['今天想去林间散个步吗？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['龙角可不是按钮呀！']=@{fontSize=32;width=188}
$script:quoteLayoutHints['你又摸到我的呆毛了。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['嘘，我在听键盘下雨。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['银结歪了，帮我扶一下？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['脸颊今天也很软吧？']=@{fontSize=32;width=188}
$script:quoteLayoutHints['摸头可以，别碰逆鳞哦。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['小龙今日份的好运，分你一半。']=@{fontSize=29;width=236}
$script:quoteLayoutHints['我把尾巴收好啦，坐吧。']=@{fontSize=32;width=236}
$script:quoteLayoutHints['月牙听见你的愿望啦。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['头饰叮了一下，是你吧？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['月亮说，今天宜摸龙。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['我的小月牙可不卖哦。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['抓到一只偷摸祭司的手！']=@{fontSize=32;width=220}
$script:quoteLayoutHints['看，水滴里藏着月亮。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['今晚的星光，给你留个座。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['要不要抽一支月亮签？']=@{fontSize=32;width=188}
$script:quoteLayoutHints['帽子歪了，星星要掉啦。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['找到你了，我的小行星。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['别戳，望远镜要跑焦了。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['今晚想看哪一颗星？']=@{fontSize=32;width=188}
$script:quoteLayoutHints['星图上怎么多了个指印？']=@{fontSize=32;width=220}
$script:quoteLayoutHints['有颗流星刚刚路过。']=@{fontSize=32;width=188}
$script:quoteLayoutHints['许个愿吧，我替你保密。']=@{fontSize=32;width=220}
$script:quoteLayoutHints['星星也在偷偷看你哦。']=@{fontSize=32;width=188}
