// 白龙 · local observer. Only numeric summaries leave this worker.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { Worker, isMainThread, workerData } from 'node:worker_threads';
import { atomicJson } from './usage.mjs';
import { recordLimit, estimateQuota } from './observer-spend.mjs';

export function localDay(date) {
  const d=new Date(date), pad=x=>String(x).padStart(2,'0');
  return [d.getFullYear(),pad(d.getMonth()+1),pad(d.getDate())].join('-');
}
const counter=n=>Number.isSafeInteger(n)&&n>=0;
const fields=['input','cached','output','reasoning','total'];
function zero(){ return {input:0,cached:0,output:0,reasoning:0,total:0}; }
function add(a,b){for(const k of fields)a[k]+=b[k];return a;}
function extract(t){
  if(!t)return null;
  const x={input:t.input_tokens,cached:t.cached_input_tokens??0,output:t.output_tokens,
    reasoning:t.reasoning_output_tokens??0,total:t.total_tokens};
  if(!fields.every(k=>counter(x[k]))||x.cached>x.input||x.reasoning>x.output)return null;
  return x;
}
// Start of a new context invalidates the last measurement, but does not reset
// the cumulative billing counters. Duplicate quota-only samples add zero.
export class Session {
  constructor(key){
    this.key=key;this.last=null;this.at=0;this.context=null;this.turn=null;
    this.start=0;this.end=0;this.samples=[];this.sub=false;this.meta=false;this.forkAt=0;
    this.rates=[];this.cumulative=zero();this.incomplete=false;
  }
  accept(r,cutoff=0){
    const p=r?.payload, at=Date.parse(r?.timestamp);
    if(!Number.isFinite(at))return;
    if(r.type==='session_meta'&&!this.meta){
      this.meta=true;
      this.sub=p?.source==='subagent'||!!p?.source?.subagent;
      if(p?.forked_from_id)this.forkAt=at;
      return;
    }
    if(this.sub)return;
    if(r.type==='compacted'){this.context=null;return;}
    if(r.type!=='event_msg')return;
    if(['thread_rolled_back','context_compacted'].includes(p?.type)){this.context=null;return;}
    if(p?.type==='task_started'){
      this.context=null;this.start=at;this.turn=zero();this.end=0;return;
    }
    if(['turn_aborted','task_complete','turn_complete'].includes(p?.type)){
      this.end=at;return;
    }
    if(p?.type!=='token_count')return;
    const info=p.info, t=extract(info?.total_token_usage);
    if(!t){if(at>=this.forkAt)recordLimit(this,p.rate_limits,at,0);return;}
    const prev=this.last;
    this.last=t;
    if(at<this.forkAt)return;
    if(prev&&prev.total===t.total){recordLimit(this,p.rate_limits,at,0);return;}
    const delta=zero();
    for(const k of fields)delta[k]=t[k]-(prev?.[k]??0);
    // Avoid charging an imported history, a counter reset, or a truncated log
    // to one day. Prefer a single measured sample at such a boundary.
    const single=extract(info.last_token_usage);
    const invalid=fields.some(k=>delta[k]<0)||delta.cached>delta.input||delta.reasoning>delta.output;
    const inc=invalid||(!prev&&single&&single.total<t.total) ? single : delta;
    this.at=at;
    const used=info.last_token_usage?.total_tokens, cap=info.model_context_window;
    this.context=counter(used)&&counter(cap)&&cap>0 ? {used,cap} : null;
    // Carry the whole conversation across counter resets and compaction.
    // A fork may have inherited its parent's initial billing counter.
    const owned=!prev&&!this.forkAt?t:inc;
    if(owned)add(this.cumulative,owned);
    if(!owned||invalid)this.incomplete=true;
    recordLimit(this,p.rate_limits,at,inc?.total||0);
    if(!inc||!inc.total)return;
    if(this.turn&&at>=this.start)add(this.turn,inc);
    if(at>=cutoff)this.samples.push({at,...inc});
  }
  public(){
    return {key:this.key,at:this.at,start:this.start,end:this.end,context:this.context,
      usage:this.cumulative.total?this.cumulative:null,incomplete:this.incomplete,
      turn:this.turn?.total?this.turn:null};
  }
}

const MAX=65536;
const envelope=/^\s*\{[^{}]*?"type"\s*:\s*"(session_meta|compacted|event_msg)"\s*,\s*"payload"\s*:\s*\{\s*(?:"type"\s*:\s*"([^"]+)")?/;
const wanted=new Set(['token_count','task_started','task_complete','turn_complete','turn_aborted','thread_rolled_back','context_compacted']);
class FileTail {
  constructor(file,stat){
    this.session=new Session(path.basename(file,'.jsonl').slice(-12));
    this.ino=stat.ino;this.offset=0;this.pending=Buffer.alloc(0);this.skip=false;this.mtime=0;
  }
  line(raw,cutoff){
    const head=raw.subarray(0,400).toString('utf8');
    const m=head.match(envelope);
    if(!m||m[1]==='event_msg'&&!wanted.has(m[2]))return;
    // Long session headers may include instructions. Only parse the short
    // prefix needed to exclude agent forks. No user/assistant text is emitted.
    if(m[1]==='session_meta'){
      if(!this.session.meta){
        const prefix=raw.subarray(0,8192).toString('utf8');
        this.session.accept({type:m[1],timestamp:head.match(/"timestamp"\s*:\s*"([^"]+)"/)?.[1],
          payload:{source:/"source"\s*:\s*(?:\{\s*)?"subagent"/.test(prefix)?'subagent':null,
            forked_from_id:/"forked_from_id"\s*:\s*"/.test(prefix)}},cutoff);
      }
      return;
    }
    if(m[2]==='token_count'){
      if(raw.length<=MAX)try{this.session.accept(JSON.parse(raw.toString('utf8')),cutoff);}catch{}
    }else{
      this.session.accept({type:m[1],timestamp:head.match(/"timestamp"\s*:\s*"([^"]+)"/)?.[1],payload:{type:m[2]}},cutoff);
    }
  }
  read(file,stat,cutoff,buffer){
    if(this.session.sub||stat.size===this.offset)return;
    const fd=fs.openSync(file,'r');
    try{
      while(this.offset<stat.size&&!this.session.sub){
        const n=fs.readSync(fd,buffer,0,Math.min(buffer.length,stat.size-this.offset),this.offset);
        if(!n)break;
        this.offset+=n;
        let i=0;
        while(i<n){
          const end=buffer.subarray(0,n).indexOf(10,i), part=buffer.subarray(i,end<0?n:end);
          if(!this.skip){
            const data=this.pending.length?Buffer.concat([this.pending,part]):part;
            if(end>=0||data.length>MAX)this.line(data,cutoff);
            if(end<0&&data.length>MAX)this.skip=true;
            this.pending=end<0&&!this.skip?Buffer.from(data):Buffer.alloc(0);
          }
          if(end<0)break;
          this.skip=false;i=end+1;
        }
      }
      this.mtime=stat.mtimeMs;
    }finally{fs.closeSync(fd);}
  }
}
export function summarize(sessions,now=Date.now()){
  sessions=[...new Set(sessions)];
  const days=new Map(),seen=new Set(),list=[];
  for(let i=29;i>=0;i--){
    const d=new Date(now);d.setDate(d.getDate()-i);
    const date=localDay(d);days.set(date,{date,...zero()});
  }
  for(const s of sessions){
    if(s.sub||!s.at)continue;
    list.push(s.public());
    for(const v of s.samples){
      const bucket=days.get(localDay(v.at));
      if(!bucket||v.at>now+60000)continue;
      const key=[v.at,v.input,v.output,v.cached,v.total].join('/');
      if(!seen.has(key)){seen.add(key);add(bucket,v);}
    }
  }
  list.sort((a,b)=>b.at-a.at);
  const estimates=estimateQuota(sessions,now,days,localDay);
  const recent=list.slice(0,10);
  for(const row of recent)row.quota=estimates.get(row.key)||[];
  return {days:[...days.values()],recent,sessions:list.length};
}
export class Scanner {
  constructor(home){
    this.home=home;this.map=new Map();this.buffer=Buffer.alloc(256*1024);
    this.paths=new Map();this.listed=0;
  }
  scan(now=Date.now()){
    const d=new Date(now);d.setHours(0,0,0,0);d.setDate(d.getDate()-29);
    const cutoff=d.valueOf();
    let missing=0;
    if(!this.listed||now-this.listed>=12000){
      const paths=new Map();
      const visit=dir=>{
        let items;
        try{items=fs.readdirSync(dir,{withFileTypes:true});}catch(e){if(e.code!=='ENOENT')missing++;return;}
        for(const item of items){
          const file=path.join(dir,item.name);
          if(item.isDirectory()&&/^\d{2,4}$/.test(item.name))visit(file);
          if(item.isFile()&&/^rollout-[\w-]+\.jsonl$/i.test(item.name)&&!paths.has(item.name)){
            try{if(fs.statSync(file).mtimeMs>=cutoff)paths.set(item.name,file);}catch{missing++;}
          }
        }
      };
      for(const name of ['sessions','archived_sessions'])visit(path.join(this.home,name));
      this.paths=paths;this.listed=now;
      for(const name of this.map.keys())if(!paths.has(name))this.map.delete(name);
    }
    for(const [name,file] of this.paths){
      try{
        const stat=fs.lstatSync(file);
        if(!stat.isFile())continue;
        let tail=this.map.get(name);
        if(!tail||tail.ino!==stat.ino||tail.offset>stat.size||(tail.offset===stat.size&&tail.mtime!==stat.mtimeMs)){
          tail=new FileTail(file,stat);this.map.set(name,tail);
        }
        tail.read(file,stat,cutoff,this.buffer);
      }catch{missing++;this.listed=0;}
    }
    return {...summarize([...this.map.values()].map(x=>x.session),now),missing};
  }
}

export function startObserver(dataDir){
  const worker=new Worker(new URL(import.meta.url),{workerData:{dataDir,observer:true}});
  worker.on('error',()=>{}); // A local stats failure must not take down the quota reader.
  worker.unref();
}
if(!isMainThread&&workerData?.observer){
  const scanner=new Scanner(process.env.CODEX_HOME||path.join(os.homedir(),'.codex'));
  let last='',written=0;
  function tick(){
    try{
      const now=Date.now(), result=scanner.scan(now), value=JSON.stringify(result);
      if(value!==last||now-written>=30000){
        atomicJson(path.join(workerData.dataDir,'observer-local.json'),{at:now,...result});
        last=value;written=now;
      }
    }catch{}
  }
  tick();setInterval(tick,2500);
}
