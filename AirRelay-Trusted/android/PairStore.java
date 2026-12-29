package local.airrelay.gesture;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** The phone credential is encrypted under a device-local key. Backup is disabled. */
final class PairStore {
    static final String ALIAS="airrelay.phone.v4";
    static SharedPreferences prefs(Context c){return c.getSharedPreferences("airrelay",Context.MODE_PRIVATE);}
    static boolean paired(Context c){return prefs(c).contains("sealed");}
    static KeyStore store()throws Exception{
        KeyStore ks=KeyStore.getInstance("AndroidKeyStore");ks.load(null);return ks;
    }
    static SecretKey key(boolean create)throws Exception{
        KeyStore ks=store();
        if(ks.containsAlias(ALIAS))return (SecretKey)ks.getKey(ALIAS,null);
        if(!create)throw new IOException("Pair again over USB.");
        KeyGenerator kg=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore");
        kg.init(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return kg.generateKey();
    }
    static synchronized void save(Context c,TrustedLink link)throws Exception{
        Cipher aes=Cipher.getInstance("AES/GCM/NoPadding");
        aes.init(Cipher.ENCRYPT_MODE,key(true));aes.updateAAD(link.der);
        byte[] sealed=aes.doFinal(link.token.getBytes(StandardCharsets.US_ASCII));
        if(!prefs(c).edit().clear().putString("sealed",OriginalBytes.hex(sealed))
            .putString("nonce",OriginalBytes.hex(aes.getIV())).putString("mac",OriginalBytes.hex(link.der))
            .putString("hint",TrustedLink.local(link.ip)?link.ip:"").putInt("port",link.port).commit())
            throw new IOException("Could not save pairing. Check phone storage.");
    }
    static synchronized TrustedLink load(Context c)throws IOException{
        SharedPreferences p=prefs(c);
        if(!paired(c))throw new IOException("Connect by USB and run the AirRelay pair command on your Mac.");
        try{
            byte[] der=TrustedLink.decode(p.getString("mac",""));
            Cipher aes=Cipher.getInstance("AES/GCM/NoPadding");
            aes.init(Cipher.DECRYPT_MODE,key(false),new GCMParameterSpec(128,TrustedLink.decode(p.getString("nonce",""))));
            aes.updateAAD(der);
            String value=new String(aes.doFinal(TrustedLink.decode(p.getString("sealed",""))),StandardCharsets.US_ASCII);
            return new TrustedLink(der,value,p.getString("hint",""),p.getInt("port",8770));
        }catch(Exception e){throw new IOException("Saved pairing unavailable. Re-pair by USB.",e);}
    }
    static synchronized void remember(Context c,TrustedLink link){
        SharedPreferences p=prefs(c);
        if(TrustedLink.local(link.ip)&&!link.ip.equals(p.getString("hint",""))&&
           OriginalBytes.hex(link.der).equals(p.getString("mac","")))p.edit().putString("hint",link.ip).apply();
    }
    static synchronized void forget(Context c)throws Exception{
        if(!prefs(c).edit().clear().commit())throw new IOException("Storage unavailable");
        store().deleteEntry(ALIAS);
    }
}
