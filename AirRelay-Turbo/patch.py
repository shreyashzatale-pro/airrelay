"""Conservative source-only upgrade for the existing AirRelay Trusted receiver."""
import pathlib, sys, os, stat, tempfile, shutil, ast
MARK = '# AirRelay Turbo streaming v1'
OLD = "        if shutil.disk_usage(folder).free < length+16*1048576: return self.error(507,'Not enough free storage')"
FIX = """        # AirRelay folder recovery
        try:
            folder.mkdir(mode=0o700, parents=True, exist_ok=True)
            free = shutil.disk_usage(folder).free
        except OSError:
            return self.error(507, 'Receiving folder unavailable')
        if free < length+16*1048576:
            return self.error(507, 'Not enough free storage')"""
def once(s,a,b):
    if s.count(a)!=1: raise ValueError('Unexpected source around '+a[:70])
    return s.replace(a,b,1)
def patch(s):
    if MARK in s:
        compile(s,'airrelay.py','exec');return s
    if 'class Relay:' not in s or '/api/v2/upload' not in s or 'def offer_original(path,port):' not in s:
        raise ValueError('Not the supported original Trusted receiver')
    if FIX not in s:
        s=once(s,OLD,FIX)
    s=once(s,"from urllib.parse import urlsplit, parse_qs, quote, unquote",
        "from urllib.parse import urlsplit, parse_qs, quote, unquote\n\n"+MARK+"\nTURBO_BLOCK = 4 * 1024 * 1024")
    s=once(s,"default=2048,help='Per-file limit in MB (default 2048)'",
           "default=102400,help='Per-file limit in MiB (default 102400)'")
    for a,b in [
      ('self.rfile.read(min(remain,1024*1024))','self.rfile.read(min(remain,TURBO_BLOCK))'),
      ('saved.read(1024*1024)','saved.read(TURBO_BLOCK)'),
      ('chunk=f.read(1024*1024)','chunk=f.read(TURBO_BLOCK)'),
      ('stream.read(min(1024*1024,left))','stream.read(min(TURBO_BLOCK,left))')]:
        s=once(s,a,b)
    s=once(s,'        left=count\n        while left:',
           '        left=count\n        started=last=time.monotonic()\n        while left:')
    s=once(s,'            local.send(block);digest.update(block);left-=len(block)',
           '''            local.send(block);digest.update(block);left-=len(block)
            now=time.monotonic()
            if sys.stderr.isatty() and (now-last>=1 or left==0):
                last=now
                rate=(count-left)/max(now-started,.001)
                print(f"Preparing Mac offer: {(count-left)*100/max(count,1):.1f}% · {rate/1e6:.1f} MB/s (local staging)",file=sys.stderr,flush=True)''')
    compile(s,'airrelay.py','exec');return s
def main():
    p=pathlib.Path(sys.argv[1])
    dest=pathlib.Path(sys.argv[2])
    if p.is_symlink() or not p.is_file():raise SystemExit('Unexpected or missing receiver')
    s=patch(p.read_text())
    dest.write_text(s)
    os.chmod(dest,stat.S_IMODE(p.stat().st_mode))
    print('Validated original receiver patch: 100 GiB limit, 4 MiB blocks, folder recovery.')
if __name__=='__main__':
    try:main()
    except (OSError,ValueError,SyntaxError) as e:sys.exit(str(e))
