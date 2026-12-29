"""Run the production transport locally with temporary certificates, ports and files."""
import hashlib, http.client, os, pathlib, secrets, shutil, ssl, subprocess, sys, tempfile, threading, json
from contextlib import contextmanager
P=pathlib.Path
ROOT=P(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'mac'))
import airrelay as mac,link

@contextmanager
def running(server):
    with server:
        threading.Thread(target=server.serve_forever,daemon=True).start()
        try:yield server
        finally:server.shutdown()

def main():
    with tempfile.TemporaryDirectory() as tmp:
        work=P(tmp);save=work/'downloads';save.mkdir();key=work/'identity'
        _,der=link.certificate(key)
        _,bad=link.certificate(work/'different')
        assert der!=bad and not link.current(key)
        args=['javac'] if shutil.which('javac') else ['java','-m','jdk.compiler/com.sun.tools.javac.Main']
        subprocess.run(args+['-d',tmp,str(ROOT/'android/OriginalBytes.java'),str(ROOT/'android/TrustedLink.java'),
                        str(ROOT/'tests/MediaProbe.java'),str(ROOT/'tests/PairProbe.java')],check=True)
        def java(cls,*args):
            subprocess.run(['java','-cp',tmp,'local.airrelay.gesture.'+cls,*map(str,args)],check=True,timeout=30)
        def probe(mode,token,ip,port,udp,*args):
            java('PairProbe',mode,bad.hex() if mode=='wrong' else der.hex(),token,ip,port,udp,*args)
        token=secrets.token_hex(32)
        with running(link.Enrollment(key)) as session:
            def pair(mode,value,ticket):probe(mode,value,'',8770,session.server_port,ticket,session.code)
            pair('reject',token,'a'*64)
            assert not link.current(key)
            pair('pair',token,session.ticket)
            assert session.done.wait(2) and link.trusted(token,key)
            pair('reject',secrets.token_hex(32),session.ticket)
            assert link.trusted(token,key) and not ((key/'phone.sha256').stat().st_mode&0o077)
        print('PASS  One-use USB enrollment, matching code, invalid ticket and replay blocked',flush=True)
        files=[P(x).resolve() for x in sys.argv[1:]]
        for name,data in [('résumé 01.pdf',b'%PDF-1.5\n'+os.urandom(4096)+b'\n%%EOF'),('empty.txt',b''),('archive.bin',os.urandom(1100000))]:
            p=work/name;p.write_bytes(data);files.append(p)
        ip='127.0.0.2'
        for cycle in range(2):
            relay=mac.Relay(None,0,save,64*1024**2,False,directory=key)
            assert relay.cert==der
            with running(mac.RelayServer(('127.0.0.1',0),relay,'mac')) as srv:
                port=relay.port=srv.server_port
                network=mac.Interfaces(relay,loops=True,udp=0)
                try:
                    network.change(ip)
                    assert network.remote and network.listener,relay.warning
                    udp=network.listener.sock.getsockname()[1]
                    probe('find',token,'',port,udp,ip)
                    probe('find',token,ip,port,1,ip)
                    probe('wrong',token,ip,port,udp)
                    probe('revoked',secrets.token_hex(32),ip,port,udp)
                    if cycle==0:
                        old=ip;ip='127.0.0.3';network.change(None);network.change(ip)
                        udp=network.listener.sock.getsockname()[1]
                        probe('find',token,old,port,udp,ip)
                        print('PASS  UDP discovery, cached IP, changed IP, wrong Mac and unauthorized token',flush=True)
                        for src in files:
                            expected=hashlib.sha256(src.read_bytes()).hexdigest()
                            entry=mac.offer_original(src,port)
                            java('MediaProbe',der.hex(),token,entry['id'],expected,src,work/'phone-copy',ip,port)
                            assert (work/'phone-copy').read_bytes()==src.read_bytes()==relay.incoming[-1]['path'].read_bytes()
                            assert relay.outgoing[-1]['acked']
                            print('PASS  Bidirectional bytes + verified receipt',src.suffix,src.stat().st_size,flush=True)
                        context=ssl.create_default_context(cafile=str(key/'receiver.pem'))
                        context.check_hostname=False # private temporary trust store for the numeric test address
                        c=http.client.HTTPSConnection(ip,port,context=context,timeout=3)
                        c.request('POST','/api/v2/upload?name=bad.jpg',b'broken'+bytes(32),
                                  {'X-AirRelay':'1','Authorization':'Bearer '+token})
                        assert c.getresponse().status==422
                        c.close()
                        assert not (save/'bad.jpg').exists() and not list(save.glob('*.part'))
                        print('PASS  Corrupt upload rejected before saving',flush=True)
                    else:
                        item=mac.offer_original(files[-1],port)
                        link.unlink_phone(key)
                        probe('revoked',token,ip,port,udp)
                        with running(link.Enrollment(key)) as session:
                            new=secrets.token_hex(32)
                            pair('pair',new,session.ticket)
                        assert not relay.state('phone')['incoming']
                        probe('revoked',token,ip,port,udp)
                        probe('find',new,ip,port,udp,ip)
                        print('PASS  Saved pairing after restart, revocation, replacement and queue isolation',flush=True)
                finally:
                    network.close();relay.temp.cleanup()
if __name__=='__main__':main()
