package local.airrelay.gesture;

import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.security.*;
import java.security.cert.CertificateFactory;
import java.security.cert.X509Certificate;
import java.util.*;
import javax.net.ssl.*;

/** The USB-pinned certificate identifies this Mac. A discovered address is only a hint. */
final class TrustedLink {
    final byte[] der;
    final String token;
    final int port;
    String ip;
    private final SSLSocketFactory factory;
    static final int DISCOVERY_PORT=48770;
    private static final SecureRandom RNG=new SecureRandom();
    static String random(int count){
        byte[] b=new byte[count]; RNG.nextBytes(b); return OriginalBytes.hex(b);
    }
    static byte[] decode(String hex)throws IOException{
        if(hex==null||hex.length()>16384||hex.length()%2!=0||!hex.matches("[a-f0-9]+"))
            throw new IOException("Invalid pairing data");
        byte[] bytes=new byte[hex.length()/2];
        for(int i=0;i<bytes.length;i++)bytes[i]=(byte)Integer.parseInt(hex.substring(2*i,2*i+2),16);
        return bytes;
    }
    String code(String ticket)throws IOException{
        if(ticket==null||ticket.length()!=64)throw new IOException("Bad ticket");
        MessageDigest sha=OriginalBytes.sha();sha.update(der);
        return OriginalBytes.hex(sha.digest(decode(ticket))).substring(0,8).toUpperCase(Locale.ROOT);
    }
    TrustedLink(byte[] certificate,String value,String host,int portNumber)throws Exception{
        if(value==null||!value.matches("[a-f0-9]{64}")||portNumber<1024||portNumber>65535)
            throw new IOException("Invalid saved pairing");
        token=value;ip=host;port=portNumber;der=certificate.clone();
        X509Certificate leaf=(X509Certificate)CertificateFactory.getInstance("X.509")
            .generateCertificate(new ByteArrayInputStream(der));
        leaf.checkValidity();
        if(!MessageDigest.isEqual(der,leaf.getEncoded()))throw new IOException("Invalid certificate");
        KeyStore store=KeyStore.getInstance(KeyStore.getDefaultType());
        store.load(null,null);store.setCertificateEntry("receiver",leaf);
        TrustManagerFactory tm=TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm());
        tm.init(store);
        SSLContext tls=SSLContext.getInstance("TLS");tls.init(null,tm.getTrustManagers(),null);
        factory=tls.getSocketFactory();
    }
    static boolean local(String host){
        if(host==null||!host.matches("[0-9]{1,3}(\\.[0-9]{1,3}){3}"))return false;
        String[] v=host.split("\\.");
        for(String s:v)if((s.length()>1&&s.startsWith("0"))||Integer.parseInt(s)>255)return false;
        int a=Integer.parseInt(v[0]),b=Integer.parseInt(v[1]);
        return a==10||(a==172&&b>=16&&b<=31)||(a==192&&b==168)||(a==169&&b==254);
    }
    private HttpsURLConnection open(String host,int p,String path,String method)throws IOException{
        HttpsURLConnection c=(HttpsURLConnection)new URL("https://"+host+":"+p+path).openConnection(Proxy.NO_PROXY);
        c.setSSLSocketFactory(factory);
        c.setHostnameVerifier((name,session)->{
            try{return host.equals(name)&&MessageDigest.isEqual(der,session.getPeerCertificates()[0].getEncoded());}
            catch(Exception e){return false;}
        });
        c.setRequestMethod(method);c.setUseCaches(false);c.setInstanceFollowRedirects(false);
        c.setConnectTimeout(5500);c.setReadTimeout(120000);c.setRequestProperty("X-AirRelay","1");
        return c;
    }
    String enroll(int usbPort,String ticket)throws Exception{
        if(usbPort<1024||usbPort>65535)throw new IOException("Invalid USB port");
        code(ticket);
        HttpsURLConnection c=open("127.0.0.1",usbPort,"/enroll","POST");
        try{
            c.setReadTimeout(9000);c.setRequestProperty("X-AirRelay-Enrollment",ticket);
            c.setDoOutput(true);c.setFixedLengthStreamingMode(64);
            try(OutputStream out=c.getOutputStream()){out.write(token.getBytes(StandardCharsets.US_ASCII));}
            if(c.getResponseCode()!=200)throw new IOException("USB approval expired. Run pair again.");
            try(InputStream in=c.getInputStream();ByteArrayOutputStream out=new ByteArrayOutputStream()){
                int b;while((b=in.read())!=-1){if(out.size()>1024)throw new IOException("Invalid USB response");out.write(b);}
                return out.toString("UTF-8");
            }
        }finally{c.disconnect();}
    }
    HttpURLConnection request(String path,String method)throws IOException{
        if(!local(ip)&&!isLoopback(ip))throw new IOException("Mac address unavailable");
        HttpsURLConnection c=open(ip,port,path,method);
        c.setRequestProperty("Authorization","Bearer "+token);
        return c;
    }
    private static boolean isLoopback(String h){return h!=null&&h.matches("127\\.0\\.0\\.[1-9]");}
    static final class Revoked extends IOException{
        Revoked(){super("This Mac no longer trusts this phone. Pair again over USB.");}
    }
    private boolean probe(String host)throws IOException{
        String old=ip;ip=host;
        HttpURLConnection c=request("/api/state","GET");
        boolean ok=false;
        try{
            c.setConnectTimeout(1400);c.setReadTimeout(2200);
            int status=c.getResponseCode();
            if(status==401)throw new Revoked();
            ok=status==200;
            return ok;
        }catch(Revoked e){throw e;}
        catch(IOException e){return false;}
        finally{c.disconnect();if(!ok)ip=old;}
    }
    void resolve()throws IOException{resolve(DISCOVERY_PORT,false);}
    void resolve(int udpPort,boolean loopback)throws IOException{
        if((local(ip)||(loopback&&isLoopback(ip)))&&probe(ip))return;
        Set<String> targets=new LinkedHashSet<>();
        if(loopback)targets.add("127.0.0.1");
        else{
            targets.add("255.255.255.255");
            try{
                Enumeration<NetworkInterface> all=NetworkInterface.getNetworkInterfaces();
                while(all!=null&&all.hasMoreElements()){
                    NetworkInterface n=all.nextElement();
                    for(InterfaceAddress a:n.getInterfaceAddresses()){
                        InetAddress broadcast=a.getBroadcast();
                        if(broadcast!=null&&local(a.getAddress().getHostAddress()))targets.add(broadcast.getHostAddress());
                    }
                }
            }catch(SocketException|SecurityException ignored){}
        }
        String nonce=random(12);
        byte[] query=("AR4-FIND "+nonce).getBytes(StandardCharsets.US_ASCII);
        Set<String> tried=new HashSet<>();
        try(DatagramSocket socket=new DatagramSocket()){
            socket.setBroadcast(true);socket.setSoTimeout(200);
            for(int attempt=0;attempt<3&&tried.size()<4;attempt++){
                for(String target:targets){
                    try{socket.send(new DatagramPacket(query,query.length,InetAddress.getByName(target),udpPort));}
                    catch(IOException ignored){}
                }
                long until=System.nanoTime()+650000000L;
                while(System.nanoTime()<until&&tried.size()<4){
                    if(Thread.currentThread().isInterrupted())throw new InterruptedIOException();
                    DatagramPacket response=new DatagramPacket(new byte[180],180);
                    try{socket.receive(response);}catch(SocketTimeoutException e){continue;}
                    String[] fields=new String(response.getData(),0,response.getLength(),StandardCharsets.US_ASCII).split(" ");
                    if(response.getPort()!=udpPort||fields.length!=4||!fields[0].equals("AR4-HERE")||
                        !fields[1].equals(nonce)||!fields[3].equals(String.valueOf(port)))continue;
                    String candidate=fields[2],source=response.getAddress().getHostAddress();
                    if(loopback?!(isLoopback(candidate)&&"127.0.0.1".equals(source)):!(local(candidate)&&candidate.equals(source)))continue;
                    if(tried.add(candidate)&&probe(candidate))return;
                }
            }
        }
        throw new IOException("Mac not found. Keep it awake on the same Wi-Fi or hotspot. You can also enter its Wi-Fi IP in AirRelay.");
    }
}
