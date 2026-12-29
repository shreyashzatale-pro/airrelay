"""Run: python3 tests/check.py /path/to/AirRelay-Trusted"""
import sys, pathlib, tempfile, shutil, hashlib, secrets, ssl, http.client, threading
from unittest.mock import patch as mock
from types import SimpleNamespace
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
from patch import patch, OLD, FIX
source=pathlib.Path(sys.argv[1])/'mac'/'airrelay.py'
s=source.read_text()
assert patch(patch(s))==patch(s)==patch(s.replace(OLD,FIX))
assert 'default=102400' in patch(s)
try:patch(s.replace('default=2048','default=7'))
except ValueError:pass
else:raise AssertionError('Unexpected source must be rejected')
with tempfile.TemporaryDirectory() as td:
    root=pathlib.Path(td)
    (root/'airrelay.py').write_text(patch(s))
    shutil.copy2(source.with_name('link.py'),root/'link.py')
    sys.path.insert(0,td)
    import airrelay as mac, link
    folder=root/'deleted-downloads'; identity=root/'identity'
    r=mac.Relay(None,0,folder,102400*1024**2,False,directory=identity)
    token=secrets.token_hex(32)
    link.replace_private(identity/'phone.sha256',hashlib.sha256(token.encode('ascii')).hexdigest().encode())
    context=ssl.create_default_context(cafile=str(identity/'receiver.pem')); context.check_hostname=False
    # Exercise receiver through its actual authenticated TLS listener.
    with mac.PrivateServer(('127.0.0.1',0),r) as server:
        r.ip='127.0.0.1'; r.port=server.server_port
        thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
        try:
            body=b'abc'*1500000
            def call(data,headers=None):
                with __import__('contextlib').closing(http.client.HTTPSConnection('127.0.0.1',server.server_port,context=context,timeout=3)) as c:
                    c.request('POST','/api/v2/upload?name=test.bin',data,{'X-AirRelay':'1','Authorization':'Bearer '+token,**(headers or {})})
                    res=c.getresponse();return res.status,res.read()
            status,_=call(body+hashlib.sha256(body).digest())
            assert status==200 and (folder/'test.bin').read_bytes()==body
            print('PASS: Deleted receive folder auto-recreated; 4.5 MB verified')
            with mock.object(mac.shutil,'disk_usage',return_value=SimpleNamespace(free=0)):
                assert call(b'',{'Content-Length':str(80*1024**3+32)})[0]==507
            assert call(b'',{'Content-Length':str(101*1024**3+32)})[0]==413
            print('PASS: 80 GiB header reaches storage check; >100 GiB rejected (no huge disk allocation)')
        finally:server.shutdown();r.temp.cleanup()
print('PASS: Original and previous folder repair supported; unexpected version rejected')
