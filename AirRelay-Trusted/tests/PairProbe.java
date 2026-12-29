package local.airrelay.gesture;
import javax.net.ssl.SSLException;
import java.io.IOException;
/** Only used against the test server on the loopback interface. */
public final class PairProbe {
    public static void main(String[] args)throws Exception{
        TrustedLink link=new TrustedLink(TrustedLink.decode(args[1]),args[2],args[3],Integer.parseInt(args[4]));
        int port=Integer.parseInt(args[5]);
        switch(args[0]){
            case "pair":
                if(!args[7].equals(link.code(args[6])))throw new AssertionError("Code mismatch");
                if(!link.enroll(port,args[6]).contains("\"paired\": true"))throw new AssertionError("Enrollment failed");
                break;
            case "reject":
                try{link.enroll(port,args[6]);throw new AssertionError("Reused or invalid ticket accepted");}
                catch(IOException expected){if(!expected.getMessage().contains("expired"))throw expected;}
                break;
            case "find":
                link.resolve(port,true);
                if(!link.ip.equals(args[6]))throw new AssertionError("Address was not updated");
                break;
            case "wrong":
                try{link.request("/api/state","GET").getResponseCode();throw new AssertionError("Wrong Mac accepted");}
                catch(SSLException expected){}
                break;
            case "revoked":
                try{link.resolve(port,true);throw new AssertionError("Token was accepted after revocation");}
                catch(TrustedLink.Revoked expected){}
                break;
            default:throw new AssertionError("Unknown test");
        }
    }
}
