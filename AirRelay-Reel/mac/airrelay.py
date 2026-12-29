#!/usr/bin/env python3
import hashlib, http.client, link, signal, ssl, reel
import argparse, collections, hmac, ipaddress, json, mimetypes, os, pathlib
import re, secrets, shutil, socket, subprocess, sys, tempfile, threading, time, queue
from contextlib import closing
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs, quote, unquote

PAGE = r'''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="color-scheme" content="dark"><title>AirRelay</title>
<style>
:root{--accent:#b49aff;--accent2:#8d6be7;--glow:#b49aff36;--ink:#eae9f3;--muted:#a6a5bc;--bg:#0d101b;--panel:#171b2b;--line:#ffffff18;--edge:40px;color-scheme:dark}
*{box-sizing:border-box}body{margin:0;background:radial-gradient(ellipse at 45% -10%,var(--glow),transparent 55%),var(--bg);color:var(--ink);font-size:15px;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;min-height:100vh}button,input,select{font:inherit}button{color:inherit;cursor:pointer}button:disabled{opacity:.4;cursor:default}button:focus-visible,input:focus-visible,select:focus-visible{outline:2px solid var(--accent);outline-offset:3px}
main{max-width:1000px;margin:0 auto;padding:26px 24px 48px}.top{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:26px}.brand{display:flex;align-items:center;gap:10px;font-size:23px;font-weight:800;letter-spacing:-1px}.logo{height:36px;width:36px;border-radius:13px;background:linear-gradient(145deg,var(--accent),var(--accent2));display:grid;place-items:center;color:#151320;font-size:25px;box-shadow:0 0 30px var(--glow)}.status{display:flex;align-items:center;gap:8px;border:1px solid var(--line);background:#ffffff08;padding:8px 12px;border-radius:999px;font-size:12px;white-space:nowrap}.dot{height:8px;width:8px;border-radius:50%;background:#777}.dot.on{background:#78f3bf;box-shadow:0 0 14px #78f3bf88}.subtle{color:var(--muted);font-size:13px;line-height:1.55}
.hero{border-radius:25px;padding:24px;background:linear-gradient(135deg,#21253a, #171a28);border:1px solid var(--line);position:relative;overflow:hidden}.hero h1{font-size:clamp(25px,4.6vw,42px);letter-spacing:-1.5px;margin:0 0 6px;line-height:1.12}.hero p{margin:0;color:var(--muted);line-height:1.5}.pairrow{display:flex;align-items:center;gap:14px;margin-top:20px;flex-wrap:wrap}.device{flex:1;background:#ffffff08;border:1px solid var(--line);padding:15px;border-radius:18px;display:flex;align-items:center;gap:12px;min-width:120px}.symbol{width:44px;height:44px;display:grid;place-items:center;font-size:24px;border-radius:14px;background:var(--glow);color:var(--accent)}.device strong{display:block;font-size:15px}.device small{color:var(--muted);font-size:12px}.bridge{font-size:23px;color:var(--accent)}.connection{display:flex;flex-wrap:wrap;align-items:center;gap:8px;margin-top:16px;padding:13px 14px;background:#0d101a95;border:1px solid var(--line);border-radius:14px;color:var(--muted);font-size:13px;overflow-wrap:anywhere}.connection strong{color:var(--ink);letter-spacing:1px}.connection span{color:var(--accent);user-select:all}
.layout{display:grid;grid-template-columns:1.35fr 1fr;gap:16px;margin-top:18px}.panel{background:var(--panel);border:1px solid var(--line);border-radius:22px;padding:20px;min-width:0}.panel h2{font-size:19px;letter-spacing:-.4px;margin:0 0 4px}.head{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:14px}.btn{padding:11px 14px;border-radius:13px;background:#ffffff09;border:1px solid var(--line);font-weight:650;white-space:nowrap}.btn:hover{background:#ffffff15}.primary{background:var(--accent);color:#141121;border:none}.primary:hover{background:var(--accent2)}.mini{font-size:12px;padding:8px 10px}.drop{border:1px dashed #b49aff66;border-radius:18px;min-height:134px;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:16px;background:#ffffff04;cursor:pointer;text-align:center;transition:.2s}.drop:hover,.drop.over{border-color:var(--accent);background:var(--glow)}.drop .plus{display:grid;place-items:center;background:var(--glow);color:var(--accent);height:38px;width:38px;border-radius:12px;font-size:24px;margin-bottom:10px}.drop strong{font-size:15px}.drop small{color:var(--muted);margin-top:4px}.shelf{display:grid;grid-template-columns:repeat(auto-fill,minmax(112px,1fr));gap:10px;margin:13px 0 0}.tile{position:relative;min-width:0;padding:10px;border-radius:15px;background:#ffffff08;border:1px solid var(--line);touch-action:none;user-select:none;cursor:grab;transition:border .15s}.tile:active{cursor:grabbing;border-color:var(--accent)}.thumb{height:72px;display:grid;place-items:center;background:#0d111e;border-radius:10px;overflow:hidden;color:var(--accent);font-size:25px;margin-bottom:8px}.thumb img{width:100%;height:100%;object-fit:cover}.fn{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-weight:650;font-size:12px}.size{font-size:11px;color:var(--muted);margin-top:3px}.remove{position:absolute;top:4px;right:4px;border:1px solid #ffffff30;background:#151827e8;width:27px;height:27px;border-radius:9px;font-size:16px;display:grid;place-items:center}.sendbar{display:flex;align-items:center;gap:10px;justify-content:space-between;margin-top:14px;flex-wrap:wrap}.empty{color:var(--muted);font-size:13px;text-align:center;padding:25px 8px}.item{display:flex;align-items:center;gap:10px;border-bottom:1px solid var(--line);padding:12px 0;min-width:0}.item:last-child{border:0}.doc{height:39px;width:39px;display:grid;place-items:center;flex-shrink:0;border-radius:12px;background:var(--glow);color:var(--accent);font-size:21px}.doc img{width:100%;height:100%;object-fit:cover;border-radius:12px}.detail{min-width:0;flex:1}.detail strong{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:13px}.detail .subtle{font-size:11px;line-height:1.5}.progresswrap{margin-top:13px;background:#ffffff09;padding:12px;border-radius:14px}.progressbg{height:6px;background:#ffffff15;border-radius:5px;margin-top:8px;overflow:hidden}.progressfill{height:100%;width:0;background:var(--accent);transition:width .15s}.settings{display:flex;align-items:center;gap:11px;flex-wrap:wrap;margin-top:18px;padding:16px 18px;border-radius:18px;border:1px solid var(--line);color:var(--muted);font-size:13px}.settings select{background:#171b2b;color:var(--ink);border:1px solid var(--line);border-radius:10px;padding:7px}.settings label{display:flex;align-items:center;gap:7px}.settings input{accent-color:var(--accent)}.login{max-width:420px;margin:80px auto;padding:28px;background:var(--panel);border:1px solid var(--line);border-radius:24px}.login h1{font-size:28px;letter-spacing:-1px}.login input{width:100%;letter-spacing:4px;background:#0d101b;border:1px solid var(--line);border-radius:12px;padding:15px;margin:18px 0 10px;color:var(--ink);font-size:22px;text-align:center}.login .btn{width:100%}.error{color:#ffaaa7;min-height:20px}.toast{position:fixed;left:50%;bottom:25px;transform:translateX(-50%);max-width:90vw;background:#252c40;border:1px solid var(--line);box-shadow:0 15px 50px #0007;padding:13px 18px;border-radius:13px;font-weight:600;font-size:13px;z-index:20;transition:opacity .2s;text-align:center}.edge{position:fixed;top:0;bottom:0;width:var(--edge);pointer-events:none;display:none;z-index:5;background:linear-gradient(90deg,var(--accent),transparent);opacity:.5}.edge.left{left:0}.edge.right{right:0;transform:scaleX(-1)}body.dragging .edge.active{display:block}.ghost{pointer-events:none;position:fixed;z-index:30;width:116px;padding:10px;border-radius:15px;background:#272840;border:2px solid var(--accent);box-shadow:0 12px 35px var(--glow);transform:translate(-50%,-50%) rotate(-7deg);text-align:center}.burst{position:fixed;inset:0;z-index:25;pointer-events:none;display:grid;place-items:center;overflow:hidden}.flycard{padding:16px 20px;min-width:200px;max-width:82vw;background:#252843f0;border:1px solid var(--accent);box-shadow:0 15px 60px var(--glow);border-radius:22px;text-align:center;animation:arrive 1.55s cubic-bezier(.13,.82,.17,1) both}.flycard.out{animation:depart 1.55s ease both}.flycard img{display:block;max-height:140px;max-width:190px;object-fit:contain;margin:0 auto 12px;border-radius:12px}.flycard .mark{font-size:30px;margin-bottom:7px;color:var(--accent)}.flycard strong{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.flycard small{color:var(--muted)}.particle{position:absolute;width:var(--s);height:var(--s);border-radius:50%;background:radial-gradient(circle at 30% 25%,#ffffff95,var(--glow) 35%,transparent 70%);border:1px solid var(--accent);box-shadow:0 0 16px var(--glow);animation:particle 1.45s ease-out both;left:50%;top:50%}@keyframes arrive{0%{transform:translateX(var(--from)) scale(.55);opacity:0}35%,75%{transform:translateX(0) scale(1);opacity:1}100%{transform:translateY(-20px) scale(.92);opacity:0}}@keyframes depart{0%{transform:translateX(0);opacity:1}45%{transform:translateX(0) scale(1);opacity:1}100%{transform:translateX(var(--from)) scale(.4);opacity:0}}@keyframes particle{0%{transform:translate(-50%,-50%) scale(.2);opacity:0}20%{opacity:.9}100%{transform:translate(var(--dx),var(--dy)) scale(1.2);opacity:0}}[hidden]{display:none!important}
@media(max-width:680px){main{padding:17px 14px 36px}.top{margin-bottom:17px}.layout{grid-template-columns:1fr;gap:12px;margin-top:12px}.hero{padding:18px}.panel{padding:16px}.device{padding:10px;min-width:0;gap:8px}.symbol{width:35px;height:35px;font-size:20px}.device strong{font-size:13px}.device small{font-size:10px}.pairrow{gap:8px}.bridge{font-size:17px}.brand{font-size:21px}.status{padding:7px 9px}.connection{font-size:12px}.shelf{grid-template-columns:repeat(auto-fill,minmax(95px,1fr))}.thumb{height:65px}}@media(prefers-reduced-motion:reduce){*,*:before,*:after{animation-duration:.01ms!important;transition-duration:.01ms!important}}

.burst .flycard{position:relative;overflow:hidden;z-index:2;padding:16px 22px;border-radius:22px;background:#131829fa;box-shadow:0 14px 50px #060915aa,0 0 40px var(--glow)}
.burst .flycard:after{content:'';position:absolute;inset:-40%;pointer-events:none;background:linear-gradient(105deg,transparent 40%,#ffffff28 50%,transparent 60%);transform:translateX(-100%);animation:relaySheen 1s .25s ease-out forwards}
.burst .flycard small{display:block;margin-top:5px;color:#93ebcd}
.burst .particle{left:50%;top:50%;z-index:1;background:radial-gradient(circle at 27% 25%,#f8ffffc5,transparent 33%),radial-gradient(circle at 60% 40%,#fff0 50%,var(--tint));border-color:var(--tint);animation:relayBloom 1.48s ease-out both;animation-delay:var(--lag)}
@keyframes relayBloom{0%{transform:translate(-50%,-50%) scale(.25);opacity:0}32%{opacity:.92;transform:translate(var(--mx),var(--my)) scale(.94)}100%{opacity:0;transform:translate(var(--dx),var(--dy)) scale(1.06)}}
@keyframes relaySheen{to{transform:translateX(100%)}}
@keyframes arrive{0%{transform:translateX(var(--from)) scale(.55) rotate(-7deg);opacity:0}31%{transform:translateX(0) scale(1.05);opacity:1}44%,79%{transform:translateX(0) scale(1);opacity:1}100%{transform:translateY(-26px) scale(.9);opacity:0}}
</style></head>
<body>
<div id="edgeL" class="edge left"></div><div id="edgeR" class="edge right"></div>
<main><header class="top"><div class="brand"><span class="logo">↝</span> AirRelay</div><div class="status"><span id="dot" class="dot"></span><span id="status">Connecting…</span></div></header>
<section id="login" hidden><p id="loginError">Reload the Mac panel.</p></section>
<div id="app" hidden>
<section class="hero"><h1>Send it across.</h1><p>Share files directly between your Mac and phone over the same private network.</p>
<div class="pairrow"><div class="device"><div class="symbol">▰</div><div><strong>MacBook</strong><small id="macState">Local server</small></div></div><div class="bridge">⇄</div><div class="device"><div class="symbol">▯</div><div><strong>Android</strong><small id="phoneState">Waiting</small></div></div></div>
<div id="pairInfo" class="connection" hidden>Mac Wi-Fi <span id="phoneURL"></span> · <strong id="pairCode"></strong></div></section>
<div class="layout"><section class="panel"><div class="head"><div><h2>Send files</h2><div class="subtle" id="direction">Choose files to send</div></div><button class="btn mini" id="choose" type="button">＋ Add</button></div>
<input hidden type="file" id="fileInput" multiple><div id="drop" class="drop" role="button" tabindex="0"><span class="plus">+</span><strong>Choose or drop files</strong><small>Photos, videos, documents and more</small></div>
<div class="shelf" id="shelf"></div><div class="sendbar"><span class="subtle" id="swipeHint">Swipe a file towards the edge to send</span><button class="btn primary" id="sendAll" disabled>Send all ↗</button></div>
<div class="progresswrap" id="prog" hidden><div class="subtle" id="progressLabel"></div><div class="progressbg"><div class="progressfill" id="progressFill"></div></div></div></section>
<section class="panel"><div class="head"><div><h2>Incoming</h2><div class="subtle" id="incomingHint"></div></div></div><div id="incoming"></div><div class="head" style="margin-top:24px"><div><h2>Outgoing</h2><div class="subtle" id="outHint"></div></div></div><div id="outgoing"></div></section></div>
<div class="settings"><strong>Appearance</strong><label>Color <select id="theme"><option value="violet">Violet</option><option value="mint">Mint</option><option value="blue">Ocean</option><option value="gold">Amber</option></select></label><label>Send edge <select id="edge"><option value="right">Right</option><option value="left">Left</option></select></label><label><input type="checkbox" id="motion" checked> Animations</label></div><p class="subtle">Local session only · No cloud, no account. Keep this page and the Mac server running while sharing.</p>
</div></main><div id="toast" class="toast" hidden role="status"></div>
<script>
'use strict';
const $=id=>document.getElementById(id);
let role='', files=[], busy=false, known=new Set(), initial=true, historyLocal=[], stateTimer, edgeDir='right', toastTimer, refreshing=false, listKeys={};
const themeColors={violet:['#b49aff','#8d6be7','#b49aff36'],mint:['#83ebbc','#40ad8c','#83ebbc36'],blue:['#82c9ff','#4899e4','#82c9ff36'],gold:['#ffca83','#e39d48','#ffca8336']};
function pref(key,val){try{if(val!==undefined)localStorage.setItem('ar-'+key,val);return localStorage.getItem('ar-'+key)}catch(e){return null}}
function theme(v){let a=themeColors[v]||themeColors.violet;['--accent','--accent2','--glow'].forEach((k,i)=>document.documentElement.style.setProperty(k,a[i]));pref('theme',v)}
function setEdge(v){edgeDir=v==='left'?'left':'right';$('edge').value=edgeDir;$('edgeL').classList.toggle('active',edgeDir==='left');$('edgeR').classList.toggle('active',edgeDir==='right');$('swipeHint').textContent='Drag or swipe a tile toward the '+edgeDir+' edge';pref('edge',edgeDir)}
function fmt(n){if(n<1024)return n+' B';if(n<1048576)return (n/1024).toFixed(1)+' KB';if(n<1073741824)return (n/1048576).toFixed(1)+' MB';return (n/1073741824).toFixed(2)+' GB'}
function el(tag,cls,txt){let a=document.createElement(tag);if(cls)a.className=cls;if(txt!==undefined)a.textContent=txt;return a}
function button(txt,handler,cls='btn mini'){let b=el('button',cls,txt);b.type='button';b.addEventListener('click',handler);return b}
function toast(msg){$('toast').textContent=msg;$('toast').hidden=false;clearTimeout(toastTimer);toastTimer=setTimeout(()=>$('toast').hidden=true,3500)}
function animate(name,kind,imgURL){if(!$('motion').checked||matchMedia('(prefers-reduced-motion: reduce)').matches){toast(name+' · '+kind);return}let layer=el('div','burst');let card=el('div','flycard'+((kind==='Sent'||kind==='Ready on phone')?' out':''));card.style.setProperty('--from',edgeDir==='left'?'-100vw':'100vw');for(let i=0;i<15;i++){let p=el('i','particle');let a=Math.PI*2*i/15,r=Math.min(innerWidth*.44,210)+Math.random()*50;p.style.setProperty('--mx',(.72*Math.cos(a)*r-17*Math.sin(a))+'px');p.style.setProperty('--my',(.58*Math.sin(a)*r+17*Math.cos(a))+'px');p.style.setProperty('--tint',['#b49aff','#75f4ca','#74c7ff'][i%3]);p.style.setProperty('--lag',((i%4)*.035)+'s');p.style.setProperty('--dx',Math.cos(a)*r+'px');p.style.setProperty('--dy',Math.sin(a)*r+'px');p.style.setProperty('--s',(15+Math.random()*40)+'px');layer.append(p)}if(imgURL){let image=el('img');image.src=imgURL;image.alt='';card.append(image)}else card.append(el('div','mark',(kind==='Sent'||kind==='Ready on phone')?'↗':'✓'));card.append(el('strong','',name),el('small','',kind));layer.append(card);document.body.append(layer);setTimeout(()=>layer.remove(),1600)}
async function api(url,options={}){let r=await fetch(url,{cache:'no-store',...options,headers:{'X-AirRelay':'1',...(options.headers||{})}});let data=await r.json();if(!r.ok)throw Error(data.error||'Request failed');return data}
function addFiles(list){for(let f of list){if(files.some(x=>x.file.name===f.name&&x.file.size===f.size&&x.file.lastModified===f.lastModified))continue;let item={id:Math.random().toString(36).slice(2),file:f,url:/^image\/(jpeg|png|gif|webp)$/.test(f.type)?URL.createObjectURL(f):null};files.push(item)}renderShelf()}
function removeFile(id,afterAnimation=false){let a=files.find(x=>x.id===id);if(a&&a.url){if(afterAnimation)setTimeout(()=>URL.revokeObjectURL(a.url),1800);else URL.revokeObjectURL(a.url)}files=files.filter(x=>x.id!==id);renderShelf()}
function renderShelf(){$('shelf').replaceChildren();for(let item of files){let t=el('div','tile');t.draggable=false;t.setAttribute('aria-label',item.file.name+'; swipe to send');let thumb=el('div','thumb');if(item.url){let image=el('img');image.src=item.url;image.draggable=false;image.alt='';thumb.append(image)}else thumb.textContent='▤';let rem=button('×',()=>removeFile(item.id),'remove');rem.disabled=busy;rem.setAttribute('aria-label','Remove '+item.file.name);t.append(thumb,el('div','fn',item.file.name),el('div','size',fmt(item.file.size)),rem);t.title=item.file.name;t.addEventListener('pointerdown',e=>startSwipe(e,item,t));$('shelf').append(t)}$('sendAll').disabled=busy||!files.length}
function startSwipe(e,item,tile){if(e.button!==0||busy||e.target.closest('button'))return;let sx=e.clientX,sy=e.clientY,ghost=null;tile.setPointerCapture(e.pointerId);let moved=false;
function move(ev){if(Math.hypot(ev.clientX-sx,ev.clientY-sy)>12&&!moved){moved=true;document.body.classList.add('dragging');ghost=el('div','ghost',item.file.name.slice(0,30));document.body.append(ghost)}if(ghost){ghost.style.left=ev.clientX+'px';ghost.style.top=ev.clientY+'px'}}
function finish(ev){tile.removeEventListener('pointermove',move);tile.removeEventListener('pointerup',finish);tile.removeEventListener('pointercancel',finish);document.body.classList.remove('dragging');if(ghost)ghost.remove();let delta=(ev.clientX-sx)*(edgeDir==='right'?1:-1);let atEdge=edgeDir==='right'?ev.clientX>=window.innerWidth-50:ev.clientX<=50;if(ev.type==='pointerup'&&moved&&delta>45&&(atEdge||delta>Math.min(155,window.innerWidth*.33)))send([item])}
tile.addEventListener('pointermove',move);tile.addEventListener('pointerup',finish);tile.addEventListener('pointercancel',finish)}
function upload(item){return new Promise((resolve,reject)=>{let xhr=new XMLHttpRequest();xhr.open('POST','/api/upload?name='+encodeURIComponent(item.file.name));xhr.setRequestHeader('X-AirRelay','1');xhr.setRequestHeader('Content-Type','application/octet-stream');xhr.upload.onprogress=e=>{let pct=e.lengthComputable?Math.round(e.loaded/e.total*100):0;$('progressFill').style.width=pct+'%';$('progressLabel').textContent=item.file.name+' · '+pct+'%'};xhr.onload=()=>{try{let j=JSON.parse(xhr.responseText);if(xhr.status!==200)throw Error(j.error||'Upload failed');resolve(j)}catch(e){reject(e)}};xhr.onerror=()=>reject(Error('Connection lost'));xhr.onabort=()=>reject(Error('Upload canceled'));xhr.send(item.file)})}
async function send(items){if(busy||!items.length)return;busy=true;renderShelf();$('prog').hidden=false;for(let item of items){$('progressFill').style.width='0%';$('progressLabel').textContent='Preparing '+item.file.name;try{let result=await upload(item);if(role==='phone'){historyLocal.unshift({id:result.id,name:result.name,size:result.size,status:'Saved on Mac'});animate(result.name,'Sent',item.url);removeFile(item.id,true)}else{animate(result.name,'Ready on phone',item.url);removeFile(item.id,true)}await refresh()}catch(e){toast(e.message+' — '+item.file.name)}}busy=false;$('prog').hidden=true;renderShelf()}
function fileRow(entry,mode){let row=el('div','item'),doc=el('div','doc');if(entry.preview&&mode==='in'&&entry.size<12582912){let img=el('img');img.src='/api/preview?id='+encodeURIComponent(entry.id);img.alt='';doc.append(img)}else doc.textContent='▤';let detail=el('div','detail');let status=entry.status||'';detail.append(el('strong','',entry.name),el('div','subtle',fmt(entry.size)+' · '+status));row.append(doc,detail);
if(mode==='in'&&role==='phone'){let a=el('a','btn mini','Download');a.href='/api/download?id='+encodeURIComponent(entry.id);a.setAttribute('download',entry.name);a.style.textDecoration='none';a.style.color='inherit';row.append(a)}
if(mode==='in'&&role==='mac'){row.append(button('Finder',async()=>{try{await api('/api/reveal?id='+encodeURIComponent(entry.id),{method:'POST'})}catch(e){toast(e.message)}}))}
if(mode==='out'&&role==='mac'){row.append(button('Remove',async()=>{try{await api('/api/remove?id='+encodeURIComponent(entry.id),{method:'POST'});await refresh()}catch(e){toast(e.message)}}))}
return row}
function renderList(node,list,mode){let key=JSON.stringify(list);if(listKeys[mode]===key)return;listKeys[mode]=key;node.replaceChildren();if(!list.length){node.append(el('div','empty',mode==='in'?'No received files yet':'Nothing sent yet'));return}for(let entry of list)node.append(fileRow(entry,mode))}
async function refresh(){if(refreshing)return;refreshing=true;try{let s=await api('/api/state');$('dot').classList.toggle('on',s.peerOnline);$('status').textContent=s.peerOnline?'Devices connected':'Waiting for peer';$('phoneState').textContent=(role==='phone'||s.peerOnline)?'Paired':'Not connected';$('macState').textContent='Online';$('pairCode').textContent=s.pin||'';$('phoneURL').textContent=s.url||'';if(role==='mac'&&s.receiveFolder)$('incomingHint').textContent='Saved to '+s.receiveFolder;let incoming=s.incoming||[];for(let entry of incoming){if(!known.has(entry.id)&&(!initial)&&!(role==='mac'&&s.nativeOverlay)){animate(entry.name,role==='mac'?'Received on Mac':'Incoming file',entry.preview&&entry.size<12582912?'/api/preview?id='+encodeURIComponent(entry.id):null)}known.add(entry.id)}initial=false;renderList($('incoming'),incoming,'in');renderList($('outgoing'),role==='phone'?historyLocal:s.outgoing,'out')}catch(e){$('dot').classList.remove('on');$('status').textContent='Disconnected'}finally{refreshing=false}}
function showApp(r){role=r;$('login').hidden=true;$('app').hidden=false;$('pairInfo').hidden=role!=='mac';$('direction').textContent=role==='mac'?'Mac → Android':'Android → Mac';$('incomingHint').textContent=role==='mac'?'Saved in Downloads / AirRelay':'Tap Download to save to your phone';$('outHint').textContent=role==='mac'?'Available to download until removed or stopped':'This session';$('theme').value=pref('theme')||'violet';theme($('theme').value);setEdge(pref('edge')||(role==='mac'?'left':'right'));$('motion').checked=pref('motion')!=='off';clearInterval(stateTimer);refresh();stateTimer=setInterval(refresh,1500)}
$('theme').onchange=()=>theme($('theme').value);$('edge').onchange=()=>setEdge($('edge').value);$('motion').onchange=()=>pref('motion',$('motion').checked?'on':'off');
$('choose').onclick=()=> $('fileInput').click();$('drop').onclick=()=> $('fileInput').click();$('drop').onkeydown=e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();$('fileInput').click()}};$('fileInput').onchange=e=>{addFiles(e.target.files);e.target.value=''};$('drop').ondragover=e=>{e.preventDefault();$('drop').classList.add('over')};$('drop').ondragleave=()=> $('drop').classList.remove('over');$('drop').ondrop=e=>{e.preventDefault();$('drop').classList.remove('over');addFiles(e.dataTransfer.files)};document.addEventListener('dragover',e=>e.preventDefault());document.addEventListener('drop',e=>e.preventDefault());$('sendAll').onclick=()=>send([...files]);
(async()=>{try{let data=await api('/api/session');if(data.role)showApp(data.role);else{$('login').hidden=false;$('status').textContent='Reload this page'}}catch(e){$('login').hidden=false;$('status').textContent='Offline';$('loginError').textContent='Could not reach the Mac server. Reload once connected.'}})();
</script></body></html>'''

def clean_name(name):
    name = name.replace('\\','/').split('/')[-1]
    name = re.sub(r'[\x00-\x1f\x7f]', '_', name).strip(' .')
    if not name: name='file'
    stem, ext=os.path.splitext(name)
    stem=stem.encode('utf-8')[:160].decode('utf-8','ignore') or 'file'
    ext=ext.encode('utf-8')[:30].decode('utf-8','ignore')
    return stem+ext

def unique_save(temp,folder,name):
    p=pathlib.Path(name)
    for n in range(10000):
        final=folder/(name if n==0 else f'{p.stem} ({n}){p.suffix}')
        try:
            os.link(temp, final)
            return final
        except FileExistsError: continue
    raise OSError('Too many duplicate filenames')

def image_type(name):
    t=mimetypes.guess_type(name)[0]
    return t if t in ('image/jpeg','image/png','image/gif','image/webp') else None

class Relay:
    def __init__(self, ip, port, folder, max_bytes, notify, directory=link.ROOT):
        self.ip, self.port, self.folder, self.max_bytes, self.notify = ip,port,folder,max_bytes,notify
        self.directory=directory
        self.context,self.cert=link.certificate(directory)
        self.local_token=secrets.token_urlsafe(32)
        self.phone_seen=0
        self.mac_seen=0
        self.lock=threading.RLock()
        self.upload_slots=threading.BoundedSemaphore(2)
        self.incoming=[]
        self.outgoing=[]
        self.temp=tempfile.TemporaryDirectory(prefix='airrelay-')
        self.queue=pathlib.Path(self.temp.name)
        self.overlay_queue=None
        shelf=pathlib.Path(__file__).with_name('AirRelayShelf.app')
        self.events=reel.Events(directory,notify and sys.platform=='darwin' and shelf.is_dir(),shelf)

        helper=pathlib.Path(__file__).with_name('AirRelayOverlay')
        if notify and sys.platform=='darwin' and not shelf.is_dir() and helper.is_file() and os.access(helper,os.X_OK):
            self.overlay_queue=queue.Queue(maxsize=16)
            threading.Thread(target=self.overlay_worker,args=(helper,),daemon=True).start()
    def state(self,role):
        now=time.monotonic()
        with self.lock:
            def safe(entry,status):
                return dict(id=entry['id'],name=entry['name'],size=entry['size'],sha256=entry['sha256'],preview=bool(image_type(entry['name'])),status=status)
            if role=='mac':
                self.mac_seen=now
                return dict(receiveFolder=str(self.folder),nativeOverlay=self.overlay_queue is not None or self.events.enabled,peerOnline=now-self.phone_seen<8 and self.phone_seen>0,pin='Trusted phone' if link.current(self.directory) else 'Run the pair command over USB',url=self.ip or 'Waiting for Wi-Fi',incoming=[safe(i,'Verified on Mac' if i.get('verified') else 'Saved on Mac') for i in reversed(self.incoming)],outgoing=[safe(i, 'Verified on phone' if i.get('acked') else 'Transfer sent' if i.get('downloaded') else 'Ready for phone') for i in reversed(self.outgoing)])
            self.phone_seen=now
            owner=link.current(self.directory)
            return dict(peerOnline=True,incoming=[safe(i,'Verified on phone' if i.get('acked') else 'Transfer sent' if i.get('downloaded') else 'Ready to download') for i in reversed(self.outgoing) if owner and i.get("owner")==owner],outgoing=[])
    def notify_mac(self,name,path=None,edge="right",mode="received"):
        if self.events.enabled:return
        if self.notify and sys.platform=='darwin':
            if path and self.overlay_queue is not None:
                try:
                    self.overlay_queue.put_nowait((name,path,edge,mode))
                    return
                except queue.Full: pass
            self.simple_notice(name,mode)
    def overlay_worker(self,helper):
        while True:
            name,path,edge,mode=self.overlay_queue.get()
            try:
                # Serial previews avoid stacking windows when sharing multiple files.
                r=subprocess.run([str(helper),str(path),edge,mode,str(self.folder),name],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=20)
                if r.returncode!=0: self.simple_notice(name,mode)
            except (OSError,subprocess.TimeoutExpired): self.simple_notice(name,mode)
            finally: self.overlay_queue.task_done()
    def simple_notice(self,name,mode):
        script='on run argv\n display notification (item 1 of argv) with title "AirRelay" subtitle (item 2 of argv)\nend run'
        try: subprocess.Popen(['/usr/bin/osascript','-e',script,name,'Verified on phone' if mode=='delivered' else 'File received'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        except OSError: pass

class RelayServer(ThreadingHTTPServer):
    daemon_threads=True
    allow_reuse_address=True
    def __init__(self, address, relay, role):
        self.relay,self.role=relay,role
        super().__init__(address,Handler)

class PrivateServer(link.TLSMixin,RelayServer):
    def __init__(self,address,relay):
        self.context=relay.context
        super().__init__(address,relay,'phone')
    def verify_request(self,request,client_address):
        return link.private(client_address[0]) or client_address[0].startswith('127.')

class Handler(BaseHTTPRequestHandler):
    protocol_version='HTTP/1.0'
    server_version='AirRelay'
    sys_version=''
    def setup(self):
        super().setup()
        self.connection.settimeout(120)
    def log_message(self,*args): pass
    @property
    def relay(self): return self.server.relay
    @property
    def role(self): return self.server.role
    def valid_host(self):
        host=self.headers.get('Host','').lower()
        return host in ({f'127.0.0.1:{self.relay.port}',f'localhost:{self.relay.port}'} if self.role=='mac' else {f'{self.relay.ip}:{self.relay.port}'})
    def common(self):
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Referrer-Policy','no-referrer')
        self.send_header('X-Frame-Options','DENY')
        self.send_header('Content-Security-Policy',"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' blob: data:; connect-src 'self'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'")
    def reply(self, code, data, content_type='application/json',cookie=None):
        body=json.dumps(data,ensure_ascii=False).encode('utf-8') if content_type=='application/json' else data
        self.send_response(code)
        self.common()
        self.send_header('Content-Type',content_type)
        self.send_header('Content-Length',str(len(body)))
        if cookie: self.send_header('Set-Cookie',f'ar={cookie}; Path=/; HttpOnly; SameSite=Strict')
        self.end_headers()
        try: self.wfile.write(body)
        except (BrokenPipeError,ConnectionResetError): pass
    def error(self,code,msg):
        return self.reply(code,{'error':msg})
    def cookie(self):
        for item in self.headers.get('Cookie','').split(';'):
            k,sep,v=item.strip().partition('=')
            if k=='ar' and sep: return v
        return ''
    def authorized(self):
        token=self.cookie()
        if not token.isascii():return False
        with self.relay.lock:
            if self.role=='mac': return bool(token) and hmac.compare_digest(token,self.relay.local_token)
            if not isinstance(self.connection,ssl.SSLSocket):return False
            auth=self.headers.get('Authorization','')
            return auth.startswith('Bearer ') and link.trusted(auth[7:],self.relay.directory)
    def origin_ok(self):
        # Require a custom same-origin header for API modifications; cross-origin
        # scripts cannot add it without a CORS preflight, which is never allowed.
        origin=self.headers.get('Origin')
        return self.headers.get('X-AirRelay')=='1' and (not origin or origin == 'http://'+self.headers.get('Host',''))
    def query(self):
        return parse_qs(urlsplit(self.path).query,keep_blank_values=True)
    def do_GET(self):
        if not self.valid_host(): return self.error(403,'Invalid host')
        path=urlsplit(self.path).path
        if path=='/health' and self.role=='mac':
            return self.reply(200,dict(state='ready' if self.relay.ip else 'waiting for Wi-Fi',folder=str(self.relay.folder),warning=getattr(self.relay,'warning','')))
        if path=='/' and self.role=='mac':
            return self.reply(200,PAGE.encode(), 'text/html; charset=utf-8', self.relay.local_token if self.role=='mac' else None)
        if path=='/api/session':
            if self.role=='phone' and self.authorized(): self.relay.phone_seen=time.monotonic()
            if self.headers.get('X-AirRelay')!='1': return self.error(403,'Invalid request')
            return self.reply(200,{'role':self.role if self.authorized() else None})
        if not self.authorized(): return self.error(401,'Pair with Mac first')
        if path=='/api/state':
            if self.headers.get('X-AirRelay')!='1': return self.error(403,'Invalid request')
            return self.reply(200,self.relay.state(self.role))
        if path in ('/api/download','/api/preview'):
            return self.file_response(path)
        return self.error(404,'Not found')
    def do_POST(self):
        if not self.valid_host() or not self.origin_ok(): return self.error(403,'Invalid request')
        path=urlsplit(self.path).path

        if not self.authorized(): return self.error(401,'Pair with Mac first')
        if path=='/api/upload' and self.role=='mac': return self.upload()
        if path=='/api/v2/upload': return self.upload(verified=True)
        if self.role=='phone' and path=='/api/v2/receipt':
            fid=self.query().get('id',[''])[0]
            reported=self.headers.get('X-AirRelay-SHA256','')
            with self.relay.lock:
                entry=next((i for i in self.relay.outgoing if i['id']==fid),None)
                if not entry or entry['owner']!=link.current(self.relay.directory):return self.error(404,'File no longer offered')
                if reported!=entry['sha256']:return self.error(422,'Original checksum mismatch')
                if not entry.get('downloaded') and not entry.get('readers'):
                    return self.error(409,'The file has not been requested')
                if not entry.get('acked'):
                    entry['acked']=True
                    self.relay.events.update(entry.get('event'),entry['size'],'verified')
                    # The staging path is opaque. Pass the display name separately.
                    self.relay.notify_mac(entry['name'],entry['path'],'left','delivered')
            return self.reply(200,{'ok':True})
        if self.role!='mac': return self.error(403,'Mac only')
        if path in ('/api/reveal','/api/remove'):
            fid=self.query().get('id',[''])[0]
            with self.relay.lock:
                arr=self.relay.incoming if path=='/api/reveal' else self.relay.outgoing
                entry=next((x for x in arr if x['id']==fid),None)
                if not entry: return self.error(404,'File is no longer available')
                if path=='/api/remove':
                    if entry.get('readers',0): return self.error(409,'A download is in progress')
                    try: entry['path'].unlink(missing_ok=True)
                    except OSError: return self.error(500,'Could not remove transfer')
                    arr.remove(entry)
                else:
                    if sys.platform!='darwin': return self.error(501,'Finder is available on macOS')
                    try: subprocess.Popen(['/usr/bin/open','-R',str(entry['path'])])
                    except OSError: return self.error(500,'Could not open Finder')
            return self.reply(200,{'ok':True})
        return self.error(404,'Not found')
    def upload(self,verified=False):
        name=clean_name(self.query().get('name',['file'])[0])
        try: length=int(self.headers.get('Content-Length','-1'))
        except ValueError: return self.error(400,'Invalid size')
        if length<0: return self.error(411,'File size required')
        if verified:
            if length<32:return self.error(400,'Missing integrity trailer')
            length-=32
        if length>self.relay.max_bytes: return self.error(413,f'File exceeds the {self.relay.max_bytes//1048576} MB limit')
        owner=link.current(self.relay.directory)
        if self.role=='mac' and not owner: return self.error(409,'Pair your phone over USB first')
        folder=self.relay.folder if self.role=='phone' else self.relay.queue
        if shutil.disk_usage(folder).free < length+16*1048576: return self.error(507,'Not enough free storage')
        if not self.relay.upload_slots.acquire(blocking=False): return self.error(429,'Two transfers are already in progress')
        tmp=None; event=None; success=False
        try:
            if self.role=='phone':event=self.relay.events.begin(name,length,'receive')
            with tempfile.NamedTemporaryFile(dir=folder,prefix='.airrelay-',suffix='.part',delete=False) as f:
                tmp=pathlib.Path(f.name)
                digest=hashlib.sha256()
                remain=length
                while remain:
                    if self.role=='phone' and not self.authorized():return self.error(403,'Access revoked')
                    chunk=self.rfile.read(min(remain,1024*1024))
                    if not chunk: raise OSError('Transfer interrupted')
                    f.write(chunk)
                    digest.update(chunk)
                    remain-=len(chunk)
                    self.relay.events.update(event,length-remain)
            self.relay.events.update(event,length,'verifying')
            if verified and self.rfile.read(32)!=digest.digest():
                tmp.unlink(missing_ok=True)
                return self.error(422,'File checksum did not match. Nothing saved.')
            if verified:
                # Reopen the staged file and verify the actual data before the atomic link.
                disk=hashlib.sha256()
                with tmp.open('rb') as saved:
                    for block in iter(lambda:saved.read(1024*1024),b''):disk.update(block)
                if disk.digest()!=digest.digest():
                    tmp.unlink(missing_ok=True)
                    return self.error(422,'Disk verification failed. Nothing saved.')
            fid=secrets.token_urlsafe(18)
            if self.role=='phone':
                if not self.authorized():return self.error(403,'Access revoked')
                target=unique_save(tmp,folder,name)
                tmp.unlink(missing_ok=True)
                name=target.name
            else:
                target=folder/(fid+pathlib.Path(name).suffix)
                os.replace(tmp,target)
            entry=dict(owner=owner,id=fid,name=name,size=length,path=target,sha256=digest.hexdigest(),verified=verified)
            with self.relay.lock:
                if self.role=='phone': self.relay.incoming.append(entry); self.relay.phone_seen=time.monotonic()
                else: self.relay.outgoing.append(entry)
            self.relay.events.update(event,length,'verified' if verified else 'saved',target)
            success=True
            if self.role=='phone': self.relay.notify_mac(name,target,'left' if self.query().get('edge',['right'])[0]=='left' else 'right','verified' if verified else 'received')
            return self.reply(200,{'id':fid,'name':name,'size':length,'sha256':digest.hexdigest(),'verified':verified})
        except (OSError,ConnectionError):
            if tmp:
                try: tmp.unlink(missing_ok=True)
                except OSError: pass
            return self.error(500,'Transfer interrupted or storage unavailable')
        finally:
            if not success:self.relay.events.update(event,phase='failed')
            if tmp:
                try: tmp.unlink(missing_ok=True)
                except OSError: pass
            self.relay.upload_slots.release()
    def file_response(self,path):
        fid=self.query().get('id',[''])[0]
        with self.relay.lock:
            if path=='/api/download' and self.role!='phone': return self.error(403,'Download on paired phone')
            arr=self.relay.outgoing if self.role=='phone' else self.relay.incoming
            entry=next((x for x in arr if x['id']==fid),None)
            if not entry or (self.role=='phone' and entry['owner']!=link.current(self.relay.directory)):return self.error(404,'Transfer not available')
            kind=image_type(entry['name']) if path=='/api/preview' else 'application/octet-stream'
            if not kind: return self.error(404,'No preview available')
            try: f=entry['path'].open('rb')
            except OSError: return self.error(404,'File missing')
            entry['readers']=entry.get('readers',0)+1
        completed=False; event=None; sent=0
        try:
            if path=='/api/download':
                event=self.relay.events.begin(entry['name'],entry['size'],'send')
                with self.relay.lock:entry['event']=event
            self.send_response(200);self.common();self.send_header('Content-Type',kind)
            self.send_header('Content-Length',str(os.fstat(f.fileno()).st_size))
            if path=='/api/download':
                self.send_header('X-AirRelay-SHA256',entry['sha256'])
                self.send_header('Content-Disposition',"attachment; filename*=UTF-8''"+quote(entry['name'],safe=''))
            self.end_headers()
            with f:
                while True:
                    if self.role=='phone' and not self.authorized():return
                    chunk=f.read(1024*1024)
                    if not chunk: break
                    self.wfile.write(chunk)
                    sent+=len(chunk);self.relay.events.update(event,sent)
            self.wfile.flush()
            completed=True
            self.relay.events.update(event,sent,'awaiting')
        except (OSError,ConnectionError): pass
        finally:
            if not completed:self.relay.events.update(event,phase='failed')
            with self.relay.lock:
                entry['readers']-=1
                if completed and path=='/api/download': entry['downloaded']=True

def offer_original(path,port):
    """Offer an on-disk original to the Android app through the running Mac listener."""
    file=pathlib.Path(path).expanduser()
    if not file.is_file():raise ValueError('Choose a regular file.')
    def connect():return http.client.HTTPConnection('127.0.0.1',port,timeout=120)
    with closing(connect()) as local:
        local.request('GET','/')
        start=local.getresponse()
        token=start.getheader('Set-Cookie','').split(';',1)[0]
        start.read()
        if start.status!=200 or not token.startswith('ar='):raise ValueError('Start the AirRelay receiver first.')
    with file.open('rb') as stream, closing(connect()) as local:
        count=os.fstat(stream.fileno()).st_size
        local.putrequest('POST','/api/v2/upload?name='+quote(file.name,safe=''))
        local.putheader('Content-Length',str(count+32))
        local.putheader('Content-Type','application/octet-stream')
        local.putheader('X-AirRelay','1')
        local.putheader('Cookie',token)
        local.endheaders()
        digest=hashlib.sha256()
        left=count
        while left:
            block=stream.read(min(1024*1024,left))
            if not block:raise ValueError('The source changed during the transfer.')
            local.send(block);digest.update(block);left-=len(block)
        if stream.read(1):raise ValueError('The source changed during the transfer.')
        local.send(digest.digest())
        reply=local.getresponse()
        info=json.loads(reply.read())
        if reply.status!=200:raise ValueError(info.get('error','Cannot queue this file.'))
        if not info.get('verified') or info.get('sha256')!=digest.hexdigest():
            raise ValueError('The staged file could not be verified.')
        return info

class Interfaces:
    def __init__(self,relay,loops=False,udp=link.DISCOVERY_PORT):
        self.relay=relay
        self.remote=self.listener=None
        self.loops=loops
        self.udp=udp
        self.relay.ip=None
        self.relay.warning=''
    def change(self,addr):
        if addr and not link.private(addr) and not (self.loops and addr.startswith('127.')):addr=None
        if addr==self.relay.ip and (not addr or self.listener):return
        if self.remote and self.relay.ip!=addr:
            old=self.remote
            self.remote=None
            self.relay.ip=None
            old.shutdown();old.server_close()
            if self.listener:self.listener.close();self.listener=None
        if not addr:return
        if not self.remote:
            try:self.remote=PrivateServer((addr,self.relay.port),self.relay)
            except OSError as e:
                self.relay.warning='Waiting to bind the Wi-Fi listener: '+str(e);return
            self.relay.ip=addr
            threading.Thread(target=self.remote.serve_forever,daemon=True).start()
        if not self.listener:
            try:
                self.listener=link.Discovery(addr,self.relay.port,self.relay.directory,self.udp,self.loops)
                self.relay.warning=''
            except OSError:self.relay.warning='Automatic discovery unavailable. Use your Mac Wi-Fi address in AirRelay.'
    def close(self):self.change(None)

def main():
    p=argparse.ArgumentParser(description='AirRelay — private hotspot file sharing')
    p.add_argument('action',choices=['start','folder','send','pair','revoke','status','init'],nargs='?',default='start')
    p.add_argument('files',nargs='*',help='One or more originals for the send command')
    p.add_argument('--ip',help='Mac Wi-Fi IPv4 address (normally automatic)')
    p.add_argument('--port',type=int,default=8770)
    p.add_argument('--max-mb',type=int,default=2048,help='Per-file limit in MB (default 2048)')
    p.add_argument('--folder',default=str(pathlib.Path.home()/'Downloads'/'AirRelay'),help='Mac receive folder')
    p.add_argument('--open',action='store_true',help='Open optional Mac-to-phone browser panel')
    p.add_argument('--no-notify',action='store_true',help='Disable macOS notifications')
    args=p.parse_args()
    os.umask(0o077)
    if args.action=='init':link.certificate();return
    if args.action=='pair':
        try:link.pair_usb()
        except (RuntimeError,subprocess.SubprocessError,OSError) as e:
            sys.exit('Pairing failed. Check USB debugging and the AirRelay APK. '+(str(e) if isinstance(e,RuntimeError) else type(e).__name__))
        return
    if args.action=='revoke':
        link.unlink_phone()
        print('Phone access revoked. Pair over USB to authorize a phone again.')
        return
    if args.action=='status':
        print('Trusted phone:' if link.current() else 'No trusted phone.', 'yes' if link.current() else '')
        print('Wi-Fi:',link.wifi_ip(link.wifi_device()) or 'Waiting for a private IPv4 network')
        try:
            with closing(http.client.HTTPConnection('127.0.0.1',args.port,timeout=2)) as c:
                c.request('GET','/health')
                info=json.loads(c.getresponse().read())
                print('Receiver:',info['state'],'·',info['folder'])
                if info.get('warning'):print(info['warning'])
        except (OSError,ValueError,KeyError,http.client.HTTPException):print('Receiver is stopped or another app is using the port.')
        return
    if args.action=='send':
        if not link.current():sys.exit('Pair your phone over USB first.')
        if not args.files:p.error('Pass one or more paths to send.')
        for item in args.files:
            try:
                info=offer_original(item,args.port)
                print('Ready for Android ·',info['name'],'·',info['size'],'bytes')
            except (OSError,ValueError,http.client.HTTPException) as exc:
                sys.exit(f'{item}: {exc}. Check the running receiver and per-file size limit.')
        print('On Android open AirRelay, then From MacBook → Download. Keep the receiver running until verified.')
        return
    if args.files:p.error('Use send to offer files.')
    folder=pathlib.Path(args.folder).expanduser().resolve()
    try:
        folder.mkdir(mode=0o700,parents=True,exist_ok=True)
        with tempfile.TemporaryFile(dir=folder):pass
    except PermissionError:
        folder=pathlib.Path.home()/'AirRelay'/'Received'
        folder.mkdir(mode=0o700,parents=True,exist_ok=True)
        print('Downloads unavailable. Saving to',folder,flush=True)
    if args.action=='folder':
        try:
            with closing(http.client.HTTPConnection('127.0.0.1',args.port,timeout=2)) as c:
                c.request('GET','/health')
                reported=json.loads(c.getresponse().read())['folder']
                if reported==str(pathlib.Path.home()/'AirRelay'/'Received'):folder=pathlib.Path(reported)
        except (OSError,ValueError,KeyError,http.client.HTTPException):pass
        if sys.platform=='darwin':subprocess.run(['/usr/bin/open',str(folder)],check=False)
        else:print(folder)
        return
    if not 1024<=args.port<=65535 or not 1<=args.max_mb<=102400:sys.exit('Invalid port or maximum size.')
    if args.ip and not link.private(args.ip):sys.exit('Choose the private Wi-Fi address.')
    relay=Relay(None,args.port,folder,args.max_mb*1048576,not args.no_notify)
    device=link.wifi_device()
    stopped=threading.Event()
    for sig in (signal.SIGINT,signal.SIGTERM):
        signal.signal(sig,lambda *unused:stopped.set())
    try:local=RelayServer(('127.0.0.1',args.port),relay,'mac')
    except OSError:sys.exit('Port in use. Stop the earlier AirRelay receiver or run airrelay-gesture status.')
    threading.Thread(target=local.serve_forever,daemon=True).start()
    endpoints=Interfaces(relay)
    if args.open and sys.platform=='darwin':subprocess.Popen(['/usr/bin/open','http://127.0.0.1:'+str(args.port)])
    print('AirRelay Trusted running. Received files:',folder,flush=True)
    try:
        while not stopped.is_set():
            endpoints.change(args.ip or link.wifi_ip(device))
            stopped.wait(4)
    finally:
        endpoints.close()
        local.shutdown();local.server_close()
        relay.temp.cleanup()

if __name__=='__main__': main()
