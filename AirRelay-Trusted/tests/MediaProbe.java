package local.airrelay.gesture;
import java.io.*;
import java.net.*;
import java.nio.file.*;
import java.util.regex.*;
/** Drives the same binary codec used in both Android screens on a desktop JVM. */
public class MediaProbe {
    public static void main(String[] args) throws Exception {
        TrustedLink link=new TrustedLink(TrustedLink.decode(args[0]),args[1],args[6],Integer.parseInt(args[7]));
        String id=args[2],expected=args[3];
        Path source=Paths.get(args[4]),dest=Paths.get(args[5]);
        long n=Files.size(source);
        String name=URLEncoder.encode(source.getFileName().toString(),"UTF-8");
        HttpURLConnection c=link.request("/api/v2/upload?name="+name,"POST");
        try(InputStream in=Files.newInputStream(source)){
            String sender=OriginalBytes.upload(c,in,n,pct->{});
            OriginalBytes.match(expected,sender);
            if(c.getResponseCode()!=200)throw new IOException("Upload "+c.getResponseCode());
            String receipt=new BufferedReader(new InputStreamReader(c.getInputStream(),"UTF-8")).readLine();
            if(!receipt.contains(sender)||!receipt.contains("\"verified\": true"))throw new IOException("Unverified");
        } finally {c.disconnect();}
        c=link.request("/api/download?id="+id,"GET");
        try(OutputStream out=Files.newOutputStream(dest)){
            OriginalBytes.download(c,out,n,expected,pct->{});
        } finally {c.disconnect();}
        try(InputStream in=Files.newInputStream(dest)){OriginalBytes.verifySaved(in,n,expected);}
        c=link.request("/api/v2/receipt?id="+id,"POST");
        c.setRequestProperty("X-AirRelay-SHA256",expected);c.setDoOutput(true);c.setFixedLengthStreamingMode(0);
        c.getOutputStream().close();
        if(c.getResponseCode()!=200)throw new IOException("Missing receipt");c.disconnect();
        boolean rejected=false;
        try { OriginalBytes.verifySaved(new ByteArrayInputStream(new byte[]{1,2,3}),3,expected); }
        catch(IOException good){rejected=true;}
        if(!rejected)throw new AssertionError("Altered file accepted.");
    }
}
