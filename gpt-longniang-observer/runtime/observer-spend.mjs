// Each token_count can carry the same ACCOUNT percentage in several chats.
// Walk those readings once per limit and reset. Tokens weight a measured change;
// no money or quota rate is inferred from a token count.
const GAP=15*60000;
export function recordLimit(session,limits,at,tokens) {
  if(!limits || (limits.limit_id!=null && limits.limit_id!=='codex'))return;
  const plan=typeof limits.plan_type==='string'&&/^[a-z0-9_-]{1,32}$/i.test(limits.plan_type)?limits.plan_type.toLowerCase():'';
  const seen=new Set();
  for(const w of [limits.primary,limits.secondary]){
    if(!w)continue;
    const {used_percent:used,window_minutes:minutes,resets_at:reset}=w;
    if(!Number.isInteger(minutes)||minutes<=0||!Number.isInteger(reset)||reset*1000<=at ||
       !Number.isFinite(used)||used<0||used>100||seen.has(minutes))continue;
    seen.add(minutes);
    session.rates.push({key:session.key,at,minutes,plan,reset,used,tokens});
  }
}
const clean=n=>Math.round(n*1e6)/1e6;
export function estimateQuota(sessions, now, days, localDay){
  const streams=new Map(),reports=new Map();
  for(const s of sessions){
    if(s.sub || !s.at)continue;
    for(const q of s.rates||[]){
      if(q.at>now+60000)continue;
      const group=q.plan+'/'+q.minutes;
      if(!streams.has(group))streams.set(group,[]);
      streams.get(group).push(q);
    }
  }
  for(const stream of streams.values()){
    stream.sort((a,b)=>a.at-b.at || a.used-b.used);
    const cycles=new Map();
    for(let i=0;i<stream.length;){
      const q=stream[i];
      // The client's second-resolution reset timestamp can wobble by one second.
      let c=cycles.get(q.reset) || cycles.get(q.reset-1) || cycles.get(q.reset+1) ||
            cycles.get(q.reset-2) || cycles.get(q.reset+2);
      if(!c){
        c={at:0,high:q.used,weights:new Map(),members:new Set()};
        cycles.set(q.reset,c);
      }
      const broken=!c.at || q.at-c.at>GAP;
      if(broken)c.weights.clear();
      let peak=q.used;
      // Merge simultaneous updates before assigning a change.
      do{
        const v=stream[i++];
        peak=Math.max(peak,v.used);
        if(!reports.has(v.key))reports.set(v.key,new Map());
        const summary=reports.get(v.key);
        const id=v.plan+'/'+v.minutes;
        if(!summary.has(id))summary.set(id,{
          minutes:v.minutes,plan:v.plan,points:0,observed:0,cycles:0,shared:false,readings:0,partial:false,
          first:v.at,last:v.at,reset:v.reset
        });
        const row=summary.get(id);
        if(!c.members.has(row)){c.members.add(row);row.cycles++;}
        row.readings++;row.last=v.at;row.reset=v.reset;
        if(broken && c.at)row.partial=true;
        if(!broken && v.tokens>0)c.weights.set(row,(c.weights.get(row)||0)+v.tokens);
      }while(i<stream.length && stream[i].at===q.at && Math.abs(stream[i].reset-q.reset)<=2);
      const delta=clean(peak-c.high);
      if(!broken && delta>0){
        const day=days.get(localDay(q.at));
        if(day){
          day.limits??=[];
          let bucket=day.limits.find(v=>v.plan===q.plan&&v.minutes===q.minutes&&Math.abs(v.reset-q.reset)<=2);
          if(!bucket){
            bucket={plan:q.plan,minutes:q.minutes,reset:q.reset,points:0};
            day.limits.push(bucket);
          }
          bucket.points=clean(bucket.points+delta);
        }
        let total=0;
        for(const n of c.weights.values())total+=n;
        for(const [row,n] of c.weights){
          row.points+=delta*(n/total);
          row.observed+=delta;
          if(c.weights.size>1)row.shared=true;
        }
        c.weights.clear();
      }
      c.at=q.at;c.high=Math.max(peak,c.high);
    }
  }
  for(const [key,byWindow] of reports){
    const list=[...byWindow.values()].sort((a,b)=>a.minutes-b.minutes);
    for(const row of list){row.points=clean(row.points);row.observed=clean(row.observed);}
    reports.set(key,list);
  }
  return reports;
}
