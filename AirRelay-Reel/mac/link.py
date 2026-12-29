"""Persistent identity, short-lived USB enrollment and private network discovery."""
import hashlib, hmac, json, os, pathlib, secrets, socket, ssl, subprocess, tempfile
import threading, time, ipaddress, re, fcntl, ctypes, sys, select, contextlib
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer

ROOT = pathlib.Path(__file__).resolve().parent / "identity"
DEFAULT_PORT = 8770
DISCOVERY_PORT = 48770
def prepare(folder):
    folder.mkdir(mode=0o700,parents=True,exist_ok=True)
    folder.chmod(0o700)

def replace_private(target,data):
    with tempfile.NamedTemporaryFile(dir=target.parent,delete=False) as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
    os.replace(f.name,target)

def certificate(directory=ROOT):
    prepare(directory)
    cert,key=directory/'receiver.pem',directory/'receiver.key'
    with open(directory/'create.lock','a') as guard:
        fcntl.flock(guard,fcntl.LOCK_EX)
        if not cert.exists() or not key.exists():
            with tempfile.TemporaryDirectory(dir=directory) as td:
                p=pathlib.Path(td)
                cfg=p/'certificate.cnf'
                cfg.write_text('[req]\nprompt=no\ndistinguished_name=dn\nx509_extensions=ext\n[dn]\nCN=AirRelay Local Receiver\n[ext]\nsubjectAltName=DNS:airrelay.local,IP:127.0.0.1\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n')
                tool='/usr/bin/openssl' if sys.platform=='darwin' else 'openssl'
                subprocess.run([tool,'req','-x509','-newkey','rsa:2048','-nodes','-sha256','-days','3650',
                    '-config',str(cfg),'-keyout',str(p/'key'),'-out',str(p/'cert')],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
                replace_private(key,(p/'key').read_bytes())
                replace_private(cert,(p/'cert').read_bytes())
                (directory/'phone.sha256').unlink(missing_ok=True)
        ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.minimum_version=ssl.TLSVersion.TLSv1_2
        ctx.load_cert_chain(str(cert),str(key))
        return ctx,ssl.PEM_cert_to_DER_cert(cert.read_text())

def unlink_phone(directory=ROOT):
    (directory/'phone.sha256').unlink(missing_ok=True)

def current(directory=ROOT):
    try:
        v=(directory/'phone.sha256').read_text().strip()
        return v if re.fullmatch('[0-9a-f]{64}',v) else ''
    except OSError:return ''

def trusted(value,directory=ROOT):
    if not re.fullmatch(r'[0-9a-f]{64}',value or ''):return False
    return hmac.compare_digest(current(directory),hashlib.sha256(value.encode('ascii')).hexdigest())

def private(a):
    try:
        x=ipaddress.IPv4Address(a)
        return any(x in n for n in LAN)
    except ValueError:return False
LAN=[ipaddress.ip_network(n) for n in ('10.0.0.0/8','172.16.0.0/12','192.168.0.0/16','169.254.0.0/16')]

def wifi_device():
    try:
        info=subprocess.check_output(['/usr/sbin/networksetup','-listallhardwareports'],text=True,timeout=6)
        m=re.search(r'Hardware Port: (?:Wi-Fi|AirPort)\s*\nDevice: (\S+)',info)
        if m:return m.group(1)
    except (OSError,subprocess.SubprocessError):pass
    return 'en0'

class IfAddr(ctypes.Structure):pass
IfAddr._fields_=[('next',ctypes.POINTER(IfAddr)),('name',ctypes.c_char_p),('flags',ctypes.c_uint),('addr',ctypes.c_void_p)]
def wifi_ip(device):
    # Darwin sockaddr uses an initial length byte, then the address family.
    if sys.platform!='darwin':return None
    libc=ctypes.CDLL(None)
    first=ctypes.POINTER(IfAddr)()
    if libc.getifaddrs(ctypes.byref(first))!=0:return None
    cursor=first
    try:
        while cursor:
            item=cursor.contents
            if item.addr and item.name==device.encode() and item.flags & 1:
                header=ctypes.string_at(item.addr,2)
                if header[1]==socket.AF_INET and header[0]>=8:
                    a=socket.inet_ntoa(ctypes.string_at(item.addr+4,4))
                    if private(a):return a
            cursor=item.next
    finally:libc.freeifaddrs(first)
    return None

class TLSMixin:
    """Complete handshakes in individual workers with a bounded wait."""
    def get_request(self):
        sock,peer=super().get_request()
        sock.settimeout(6)
        try:return self.context.wrap_socket(sock,server_side=True,do_handshake_on_connect=False),peer
        except Exception:sock.close();raise
    def finish_request(self,request,client_address):
        try:request.do_handshake()
        except (ssl.SSLError,OSError):return
        return super().finish_request(request,client_address)

class Enrollment(TLSMixin,ThreadingHTTPServer):
    daemon_threads=True
    def __init__(self,directory,guess=''):
        self.directory=directory
        self.context,self.der=certificate(directory)
        self.ticket=secrets.token_hex(32)
        self.code=hashlib.sha256(self.der+bytes.fromhex(self.ticket)).hexdigest()[:8].upper()
        self.deadline=time.monotonic()+120
        self.done=threading.Event()
        self.used=False
        self.lock=threading.Lock()
        self.guess=guess if private(guess) else ''
        super().__init__(('127.0.0.1',0),EnrollHandler)

class EnrollHandler(BaseHTTPRequestHandler):
    def log_message(self,*a):pass
    def do_POST(self):
        server=self.server
        try:
            n=int(self.headers.get('Content-Length','0'))
            if n!=64:raise ValueError()
            value=self.rfile.read(n)
            if not re.fullmatch(b'[0-9a-f]{64}',value):raise ValueError()
            incoming=self.headers.get('X-AirRelay-Enrollment','')
            if self.path!='/enroll' or not re.fullmatch('[0-9a-f]{64}',incoming) or not hmac.compare_digest(incoming,server.ticket):
                raise ValueError()
        except ValueError:return self.send_error(403)
        with server.lock:
            if server.used or time.monotonic()>server.deadline:return self.send_error(410)
            replace_private(server.directory/'phone.sha256',hashlib.sha256(value).hexdigest().encode())
            server.used=True
            body=json.dumps({'paired':True,'host':server.guess,'port':DEFAULT_PORT}).encode()
            self.send_response(200)
            self.send_header('Cache-Control','no-store')
            self.send_header('Content-Length',str(len(body)))
            self.end_headers()
            self.wfile.write(body);self.wfile.flush()
            server.done.set()

def pair_usb(directory=ROOT):
    # Use one dedicated, transient adb reverse mapping. Never pass a long-term secret in a shell command.
    adb=['adb','-d']
    if subprocess.check_output(adb+['get-state'],text=True,timeout=10).strip()!='device':
        raise RuntimeError('Unlock and authorize exactly one USB phone.')
    guess=wifi_ip(wifi_device()) or ''
    with Enrollment(directory,guess) as session:
        port=session.server_port
        spec='tcp:'+str(port)
        subprocess.run(adb+['reverse','--no-rebind',spec,spec],check=True,timeout=10,stdout=subprocess.DEVNULL)
        threading.Thread(target=session.serve_forever,daemon=True).start()
        try:
            print('Compare this code with the phone:',session.code[:4]+' '+session.code[4:],flush=True)
            print('If it matches, tap Trust this Mac on the connected phone within two minutes.',flush=True)
            # Only hex strings and a system-generated numeric port are passed through adb.
            result=subprocess.run(adb+['shell','am','start','-W','-n','local.airrelay.gesture/.TrustActivity',
                    '--ei','usbPort',str(port),'--es','ticket',session.ticket,'--es','certificate',session.der.hex()],
                    capture_output=True,text=True,timeout=30)
            if result.returncode or 'Error:' in result.stdout+result.stderr or 'Exception' in result.stderr:
                raise RuntimeError('Could not open the trust screen. Install the updated APK and unlock the phone.')
            if not session.done.wait(max(0,session.deadline-time.monotonic())):
                raise RuntimeError('USB setup timed out. Run pair to try again.')
            time.sleep(0.4)
            print('Phone paired. You can disconnect the cable. Keep both devices on the same private network.')
        finally:
            session.shutdown()
            subprocess.run(adb+['reverse','--remove',spec],timeout=10,check=False,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)

class Discovery:
    """Answer AirRelay discovery questions on the local network only. No credentials in UDP."""
    def __init__(self,ip,port,directory,udp_port=DISCOVERY_PORT,loopback_test=False):
        self.ip,self.port,self.directory,self.test=ip,port,directory,loopback_test
        self.sock=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
        self.stop=threading.Event()
        self.sock.settimeout(.8)
        try:self.sock.bind(('127.0.0.1' if loopback_test else '',udp_port))
        except Exception:self.sock.close();raise
        self.thread=threading.Thread(target=self.run,daemon=True)
        self.thread.start()
    def run(self):
        prev=0.0
        while not self.stop.is_set():
            try:
                msg,peer=self.sock.recvfrom(192)
                if not private(peer[0]) and not (self.test and peer[0]=='127.0.0.1'):continue
                if not re.fullmatch(rb'AR4-FIND [0-9a-f]{24}',msg):continue
                now=time.monotonic()
                if now-prev<.06 or not current(self.directory):continue
                prev=now
                out=b'AR4-HERE '+msg[9:]+b' '+self.ip.encode()+b' '+str(self.port).encode()
                self.sock.sendto(out,peer)
            except socket.timeout:continue
            except OSError:break
    def close(self):
        self.stop.set()
        self.sock.close()
        self.thread.join(timeout=1)
