package local.airrelay.gesture;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

/** The transfer codec only handles bytes. Previews never enter this class. */
final class OriginalBytes {
    private OriginalBytes() {}
    interface Progress { void update(int percent) throws IOException; }
    static MessageDigest sha() {
        try { return MessageDigest.getInstance("SHA-256"); }
        catch (NoSuchAlgorithmException e) { throw new IllegalStateException(e); }
    }
    static String hex(byte[] bytes) {
        StringBuilder result=new StringBuilder(64);
        for (byte b:bytes) { result.append(Character.forDigit((b>>4)&15,16)); result.append(Character.forDigit(b&15,16)); }
        return result.toString();
    }
    static void match(String expected,String actual) throws IOException {
        if(expected==null || !expected.matches("[a-f0-9]{64}") || !expected.equals(actual))
            throw new IOException("File verification failed. Check both app versions and retry.");
    }
    static byte[] copy(InputStream input, OutputStream output, long size, Progress listener) throws IOException {
        if(input==null || size<0) throw new IOException("File size or file stream unavailable");
        MessageDigest digest=sha();
        byte[] buffer=new byte[256*1024];
        long written=0, last=0;
        int n;
        while ((n=input.read(buffer))!=-1) {
            if(Thread.currentThread().isInterrupted())throw new IOException("Cancelled");
            if(n==0)continue;
            if(n>size-written)throw new IOException("File changed while sending. Select again.");
            if(output!=null)output.write(buffer,0,n);
            digest.update(buffer,0,n); written+=n;
            long now=System.nanoTime();
            if(listener!=null && now-last>=100000000L) {
                last=now;
                listener.update((int)Math.min(99,written*100/Math.max(1L,size)));
            }
        }
        if(written!=size)throw new IOException("Incomplete file. Select again.");
        return digest.digest();
    }
    // Only this versioned endpoint accepts the 32-byte integrity trailer.
    // A legacy receiver will refuse the endpoint rather than saving the trailer.
    static String upload(HttpURLConnection c, InputStream in, long size, Progress listener) throws IOException {
        if(size<0 || size>Long.MAX_VALUE-32)throw new IOException("Invalid file length");
        c.setDoOutput(true);
        c.setRequestProperty("Content-Type","application/octet-stream");
        c.setFixedLengthStreamingMode(size+32);
        try(OutputStream out=c.getOutputStream()){
            byte[] hash=copy(in,out,size,listener);
            out.write(hash);
            return hex(hash);
        }
    }
    static void download(HttpURLConnection c,OutputStream out,long size,String expected,Progress progress) throws IOException{
        if(out==null)throw new IOException("Cannot write the selected destination.");
        match(expected,c.getHeaderField("X-AirRelay-SHA256"));
        try(InputStream in=c.getInputStream()){
            match(expected,hex(copy(in,out,size,progress)));
        }
    }
    static void verifySaved(InputStream in,long size,String expected) throws IOException{
        match(expected,hex(copy(in,null,size,null)));
    }
}
