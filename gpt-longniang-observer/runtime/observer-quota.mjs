// Keep quota claims separate from local token counts. A disk snapshot is
// usable only after account/read positively matched the same account.
export function matchingSnapshot(previous,key,now=Date.now()){
  if(!key||previous?.accountKey!==key||!previous.ok||previous.accountVerified===false||
     !Number.isFinite(previous.observedAt)||previous.observedAt>now||
     now-previous.observedAt>15*60000||!Array.isArray(previous.windows)||!previous.windows.length)return null;
  if(!previous.windows.every(w=>w&&Number.isFinite(w.used)&&w.used>=0&&w.used<=100&&
    Number.isFinite(w.remaining)&&Math.abs(100-w.used-w.remaining)<0.01&&
    (w.resetsAt==null||(Number.isFinite(w.resetsAt)&&w.resetsAt>0&&w.resetsAt<253402272000))))return null;
  return previous;
}
export function due(now,lastRefresh,status,failures){
  const elapsed=now-lastRefresh;
  if(elapsed>=60000)return true;
  if(status?.windows?.some(w=>w.resetsAt&&lastRefresh<w.resetsAt*1000&&now>=w.resetsAt*1000+1200))return true;
  if(!failures||status?.errorCode==='AUTH_MODE_UNSUPPORTED'||status?.queryOk)return false;
  return elapsed>=(failures===1?15000:failures===2?30000:60000);
}
export function measureChange(prev,next){
  if(!next.ok||!next.queryOk||!matchingSnapshot(prev,next.accountKey,next.observedAt))return;
  for(const row of next.windows){
    const old=prev.windows.find(w=>w.kind===row.kind&&w.minutes===row.minutes&&w.resetsAt===row.resetsAt);
    if(!old||!row.resetsAt||row.resetsAt*1000<=next.observedAt)continue;
    if(row.used>old.used){row.change={points:row.used-old.used,from:prev.observedAt,to:next.observedAt};}
    else if(row.used===old.used&&old.change&&next.observedAt-old.change.to<15*60000)row.change=old.change;
  }
}
