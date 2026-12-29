"""Slow real HTTP/TLS upload checks that progress is observable before verification."""
from contextlib import closing
import sys, pathlib, tempfile, threading, time, ssl, hashlib, http.client, secrets,json,os
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'mac'))
import airrelay as mac,link
from verify import running
with tempfile.TemporaryDirectory() as td:
    root=pathlib.Path(td);folder=root/'received';folder.mkdir();key=root/'identity'
    link.certificate(key);token=secrets.token_hex(32)
    link.replace_private(key/'phone.sha256',hashlib.sha256(token.encode()).hexdigest().encode())
    relay=mac.Relay('127.0.0.2',0,folder,32*1024**2,False,directory=key)
    with running(mac.RelayServer(('127.0.0.1',0),relay,'mac')) as local:
        relay.port=local.server_port
        with running(mac.PrivateServer(('127.0.0.2',relay.port),relay)):
            ctx=ssl.create_default_context(cafile=str(key/'receiver.pem'));ctx.check_hostname=False
            def conn():return http.client.HTTPSConnection('127.0.0.2',relay.port,context=ctx,timeout=10)
            def snapshot():return json.loads((key/'reel-events/state.json').read_text())
            def await_state(fn):
                end=time.monotonic()+3
                while time.monotonic()<end:
                    v=snapshot()
                    if v and fn(v[-1]):return v[-1]
                    time.sleep(.03)
                raise AssertionError(snapshot())
            data=os.urandom(3145728)
            with closing(conn()) as c:
                c.putrequest('POST','/api/v2/upload?name=slow.bin')
                c.putheader('X-AirRelay','1');c.putheader('Authorization','Bearer '+token);c.putheader('Content-Length',str(len(data)+32));c.endheaders()
                await_state(lambda row:row['phase']=='transferring')
                c.send(data[:1048576])
                # first chunk may be throttled just after start, send second after interval
                time.sleep(.25);c.send(data[1048576:2097152])
                progress=await_state(lambda row:0<row['done']<row['total'])
                assert progress['path']==''
                c.send(data[2097152:]);c.send(hashlib.sha256(data).digest())
                assert c.getresponse().status==200
            verified=await_state(lambda row:row['phase']=='verified')
            assert pathlib.Path(verified['path']).read_bytes()==data
            with closing(conn()) as c:
                c.request('POST','/api/v2/upload?name=bad.bin',b'bad'+bytes(32),{'Authorization':'Bearer '+token,'X-AirRelay':'1'})
                assert c.getresponse().status==422
            failed=await_state(lambda row:row['phase']=='failed')
            assert failed['path']=='' and not (folder/'bad.bin').exists()
            offer=mac.offer_original(folder/'slow.bin',relay.port)
            with closing(conn()) as c:
                c.request('GET','/api/download?id='+offer['id'],headers={'X-AirRelay':'1','Authorization':'Bearer '+token})
                assert c.getresponse().read()==data
            awaiting=await_state(lambda row:row['phase']=='awaiting')
            assert awaiting['direction']=='send' and awaiting['done']==len(data)
            with closing(conn()) as c:
                c.request('POST','/api/v2/receipt?id='+offer['id'],b'',{'X-AirRelay':'1','Authorization':'Bearer '+token,'X-AirRelay-SHA256':hashlib.sha256(data).hexdigest()})
                assert c.getresponse().status==200
            await_state(lambda row:row['phase']=='verified')
            assert all(not p.name.endswith('.part') for p in folder.iterdir())
            print('PASS: intermediate real upload progress, verified path, failure without saved path, download awaiting receipt, phone acknowledgment.')
    relay.temp.cleanup()
