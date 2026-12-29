"""Bounded, local-only event snapshots for native shelf. File content never stored here."""
import os, pathlib, json, time, secrets, threading, subprocess, sys
from collections import deque

class Events:
    def __init__(self, folder, enabled=False, launcher=None):
        self.folder=pathlib.Path(folder)/'reel-events'
        self.folder.mkdir(mode=0o700,parents=True,exist_ok=True)
        self.enabled=enabled
        self.launcher=launcher
        self.lock=threading.Lock()
        self.rows={}
        self.last={}
        self.last_launch=0
        self.write()
    def write(self):
        # Single snapshot: no incomplete JSON or stale event stream. Bound retention.
        tmp=self.folder/'state.tmp'
        try:
            tmp.write_text(json.dumps(list(self.rows.values()),ensure_ascii=False))
            os.replace(tmp,self.folder/'state.json')
        except OSError:pass
    def begin(self,name,total,direction):
        k=secrets.token_hex(12)
        with self.lock:
            self.rows[k]=dict(id=k,name=name,total=total,done=0,phase='transferring',direction=direction,path='',updated=time.time())
            self.prune()
            self.write()
        self.wake()
        return k
    def prune(self):
        ended=[k for k,v in self.rows.items() if v['phase'] in ('verified','failed','awaiting','saved')]
        for k in ended[:-12]:self.rows.pop(k,None);self.last.pop(k,None)
    def wake(self):
        if not self.enabled or not self.launcher:return
        with self.lock:
            if time.monotonic()-self.last_launch<1:return
            self.last_launch=time.monotonic()
        try:subprocess.Popen(['/usr/bin/open','-g',str(self.launcher)],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        except OSError:pass
    def update(self,k,done=None,phase=None,path=None):
        if not k:return
        with self.lock:
            if k not in self.rows:return
            now=time.monotonic()
            if phase is None and now-self.last.get(k,0)<.10:return
            self.last[k]=now
            v=self.rows[k]
            if v['phase']=='verified':return
            if done is not None:v['done']=max(0,min(v['total'],done))
            if phase is not None:v['phase']=phase
            if path is not None:v['path']=str(path)
            v['updated']=time.time()
            self.prune()
            self.write()
