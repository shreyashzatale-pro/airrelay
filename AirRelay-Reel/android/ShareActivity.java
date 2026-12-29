package local.airrelay.gesture;

import android.app.Activity;
import android.content.ClipData;
import android.content.Intent;
import android.database.Cursor;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.OpenableColumns;
import android.view.View;
import android.widget.*;
import org.json.JSONObject;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URLEncoder;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Direct, user-initiated Android Sharesheet target. No overlay or foreground service. */
public final class ShareActivity extends Activity {
    private static final int BG=0xff0d101b, PANEL=0xff191e2e, INK=0xfff1effb, ACCENT=0xffb49aff, MUTED=0xffaaaac0, GREEN=0xff85eab9;
    private final ExecutorService io=Executors.newSingleThreadExecutor();
    private final Handler handler=new Handler(Looper.getMainLooper());
    private final ArrayList<Uri> selected=new ArrayList<>();
    private final HashSet<String> acknowledged=new HashSet<>();
    private LinearLayout controls;
    private TextView title, message, count, detail;
    private ProgressBar progress;
    private TransferOrbit motion;
    private final ExecutorService art=Executors.newSingleThreadExecutor();
    private Button retry, cancel, changePair, sendNow;
    private GestureCard gesture;
    private volatile HttpURLConnection activeConnection;
    private volatile boolean cancelled, destroyed;
    private boolean busy=false, finished=false;
    private TrustedLink link;

    private int dp(float v){return Math.round(v*getResources().getDisplayMetrics().density);}
    private GradientDrawable shape(int color,int rad){GradientDrawable d=new GradientDrawable();d.setColor(color);d.setCornerRadius(dp(rad));return d;}
    private TextView label(String value,int size,int color,boolean bold){TextView t=new TextView(this);t.setText(value);t.setTextSize(size);t.setTextColor(color);if(bold)t.setTypeface(Typeface.DEFAULT,Typeface.BOLD);return t;}
    private LinearLayout column(){LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.VERTICAL);return l;}
    private Button action(String value,boolean primary){Button b=new Button(this);b.setText(value);b.setAllCaps(false);b.setTextSize(15);b.setMinHeight(dp(48));b.setTextColor(primary?0xff171226:INK);b.setBackground(shape(primary?ACCENT:0xff2b3045,12));return b;}
    private void gap(LinearLayout l,int h){View v=new View(this);l.addView(v,new LinearLayout.LayoutParams(1,dp(h)));}
    private void ui(Runnable r){runOnUiThread(()->{if(!destroyed&&!cancelled)r.run();});}
    @Override public void onCreate(Bundle saved){
        super.onCreate(saved);
        getWindow().setStatusBarColor(BG);getWindow().setNavigationBarColor(BG);


        if(saved!=null){ArrayList<String> completed=saved.getStringArrayList("acknowledged");if(completed!=null)acknowledged.addAll(completed);}
        collect(getIntent());
        buildScreen();
        if(selected.isEmpty()){
            title.setText("No file selected");message.setText("Open Gallery or File Manager, choose a file, tap Share, then choose AirRelay.");
            retry.setVisibility(View.GONE);cancel.setText("Close");
        }else if(saved!=null){
            // Do not automatically repeat a potentially interrupted upload after system recreation.
            title.setText("Transfer interrupted");message.setText("Retry remaining files. Any unacknowledged file may already be saved on the Mac.");
            if(gesture!=null)gesture.setVisibility(View.GONE);sendNow.setVisibility(View.GONE);retry.setVisibility(View.VISIBLE);changePair.setVisibility(View.VISIBLE);
        }else{
            title.setText("Send to MacBook");message.setText("Drag the preview into the MacBook target.");
        }
    }
    @Override protected void onSaveInstanceState(Bundle out){
        synchronized(acknowledged){out.putStringArrayList("acknowledged",new ArrayList<>(acknowledged));}super.onSaveInstanceState(out);
    }
    private void collect(Intent i){
        if(i==null)return;
        LinkedHashSet<Uri> uris=new LinkedHashSet<>();
        if(Intent.ACTION_SEND.equals(i.getAction())){
            Uri u=i.getParcelableExtra(Intent.EXTRA_STREAM);if(u!=null)uris.add(u);
        }else if(Intent.ACTION_SEND_MULTIPLE.equals(i.getAction())){
            ArrayList<Uri> list=i.getParcelableArrayListExtra(Intent.EXTRA_STREAM);if(list!=null)uris.addAll(list);
        }else{return;}
        ClipData clip=i.getClipData();if(clip!=null)for(int j=0;j<clip.getItemCount();j++){Uri u=clip.getItemAt(j).getUri();if(u!=null)uris.add(u);}
        // Only URIs explicitly granted by the sending app. No storage scans or permission escalation.
        for(Uri u:uris)if(u!=null&&"content".equals(u.getScheme()))selected.add(u);
    }
    private void buildScreen(){
        ScrollView scroll=new ScrollView(this);scroll.setFillViewport(true);scroll.setBackgroundColor(BG);
        LinearLayout outer=column();outer.setPadding(dp(20),dp(36),dp(20),dp(28));scroll.addView(outer);setContentView(scroll);
        outer.addView(label("↝ AirRelay",26,INK,true));gap(outer,24);
        LinearLayout card=column();card.setPadding(dp(20),dp(21),dp(20),dp(21));card.setBackground(shape(PANEL,22));outer.addView(card);
        title=label("Send to MacBook",26,INK,true);card.addView(title);gap(card,8);
        message=label("Choose how to send",14,MUTED,false);card.addView(message);gap(card,16);
        if(!selected.isEmpty()){
            gesture=new GestureCard(this,selected.get(0),selected.size(),art,()->start());
            card.addView(gesture,new LinearLayout.LayoutParams(-1,dp(302)));gap(card,12);
        }
        motion=new TransferOrbit(this);card.addView(motion,new LinearLayout.LayoutParams(-1,dp(120)));
        count=label(selected.size()+" selected file"+(selected.size()==1?"":"s"),14,INK,true);card.addView(count);
        detail=label("",13,MUTED,false);gap(card,7);card.addView(detail);
        progress=new ProgressBar(this,null,android.R.attr.progressBarStyleHorizontal);progress.setMax(100);
        progress.setProgressTintList(android.content.res.ColorStateList.valueOf(ACCENT));gap(card,9);card.addView(progress,new LinearLayout.LayoutParams(-1,dp(9)));
        progress.setVisibility(View.GONE);gap(card,14);
        controls=column();
        sendNow=action("Send now",true);sendNow.setVisibility(selected.isEmpty()?View.GONE:View.VISIBLE);
        sendNow.setOnClickListener(v->{if(gesture!=null)gesture.commit();else start();});controls.addView(sendNow);gap(controls,8);
        retry=action("Retry remaining files",true);retry.setVisibility(View.GONE);retry.setOnClickListener(v->start());controls.addView(retry);
        changePair=action("Connection settings",false);changePair.setVisibility(View.GONE);
        changePair.setOnClickListener(v->{if(!busy)startActivity(new Intent(this,MainActivity.class));});
        controls.addView(changePair);
        gap(controls,9);cancel=action("Cancel",false);cancel.setOnClickListener(v->stop());controls.addView(cancel);card.addView(controls);
        gap(outer,15);outer.addView(label("Only the files you selected are sent. Keep this screen open until transfer completes.",13,MUTED,false));
        gap(outer,9);outer.addView(label("Private hotspot · No cloud service · No background Android service",12,MUTED,false));
    }
    private HttpURLConnection open(String path,String method)throws Exception{
        checkCancelled();HttpURLConnection c=link.request(path,method);activeConnection=c;return c;
    }
    private void close(HttpURLConnection c){c.disconnect();if(activeConnection==c)activeConnection=null;}
    private void checkCancelled()throws IOException{if(cancelled||Thread.currentThread().isInterrupted())throw new IOException("Cancelled");}
    private JSONObject response(HttpURLConnection c)throws Exception{
        int code=c.getResponseCode();InputStream stream=code>=200&&code<300?c.getInputStream():c.getErrorStream();
        ByteArrayOutputStream out=new ByteArrayOutputStream();
        if(stream!=null)try(InputStream in=stream){byte[] b=new byte[4096];int n;while((n=in.read(b))!=-1){checkCancelled();out.write(b,0,n);if(out.size()>1024*1024)throw new IOException("Invalid response");}}
        JSONObject j;try{j=new JSONObject(out.toString("UTF-8"));}catch(Exception e){throw new IOException("Mac returned HTTP "+code);}
        if(code<200||code>=300)throw new IOException(j.optString("error","HTTP "+code));return j;
    }
    private void showFailure(String why){
        motion.stop();busy=false;title.setText("Transfer paused");message.setText(why);progress.setVisibility(View.GONE);
        retry.setVisibility(View.VISIBLE);changePair.setVisibility(View.VISIBLE);
        count.setText(acknowledged.size()+" / "+selected.size()+" files saved");
    }
    private void start(){
        if(busy||finished||cancelled)return;
        busy=true;if(gesture!=null)gesture.setVisibility(View.GONE);sendNow.setVisibility(View.GONE);retry.setVisibility(View.GONE);changePair.setVisibility(View.GONE);
        title.setText("Finding your MacBook…");message.setText("Checking the saved connection on your local network.");
        io.execute(()->{
            try{
                link=PairStore.load(this);link.resolve();checkCancelled();
                PairStore.remember(this,link);sendRemaining();
            }catch(Exception e){ui(()->showFailure(e.getMessage()==null?"Check your hotspot and Mac receiver.":e.getMessage()));}
        });
    }
    private static final class Meta {String name="Selected file";long length=-1;}
    private Meta meta(Uri u){
        Meta m=new Meta();try(Cursor c=getContentResolver().query(u,new String[]{OpenableColumns.DISPLAY_NAME,OpenableColumns.SIZE},null,null,null)){
            if(c!=null&&c.moveToFirst()){int n=c.getColumnIndex(OpenableColumns.DISPLAY_NAME),s=c.getColumnIndex(OpenableColumns.SIZE);
                if(n>=0&&!c.isNull(n))m.name=c.getString(n);if(s>=0&&!c.isNull(s))m.length=c.getLong(s);}
        }catch(Exception ignored){}
        return m;
    }
    private String esc(String s)throws Exception{return URLEncoder.encode(s,"UTF-8").replace("+","%20");}
    private InputStream source(Uri uri)throws IOException{InputStream in=getContentResolver().openInputStream(uri);if(in==null)throw new IOException("The selected file cannot be opened");return in;}
    private String upload(Uri u,Meta m)throws Exception{
        File staged=null;
        try{
            long length=m.length;
            if(length<0){
                // Only unknown-size providers need a temporary cache copy.
                staged=File.createTempFile("airrelay-share-",".part",getCacheDir());
                try(InputStream in=source(u);OutputStream out=new FileOutputStream(staged)){
                    byte[] b=new byte[262144];long sum=0;int n;
                    while((n=in.read(b))!=-1){checkCancelled();sum+=n;if(sum>2147483648L)throw new IOException("Unknown-size file exceeds the 2 GB temporary limit");out.write(b,0,n);}
                }length=staged.length();
            }
            final long total=length;
            HttpURLConnection c=open("/api/v2/upload?name="+esc(m.name)+"&edge=right","POST");
            try{
                String hash;
                try(InputStream in=staged==null?source(u):new FileInputStream(staged)){
                    hash=OriginalBytes.upload(c,in,total,pct->{
                        checkCancelled();
                        ui(()->{motion.progress(pct);progress.setProgress(pct);detail.setText(m.name+" · "+pct+"%");});
                    });
                }
                ui(()->detail.setText("Checking the copy on your Mac…"));
                JSONObject j=response(c);
                OriginalBytes.match(hash,j.optString("sha256"));
                if(!j.optBoolean("verified")||j.optLong("size",-1)!=total)throw new IOException("Mac could not confirm the file");
                checkCancelled();return j.optString("name",m.name);
            }finally{close(c);}
        }finally{if(staged!=null)staged.delete();}
    }
    private void sendRemaining(){
        try{
            int total=selected.size();
            for(Uri uri:selected){
                checkCancelled();synchronized(acknowledged){if(acknowledged.contains(uri.toString()))continue;}
                Meta m=meta(uri);
                final int previous; synchronized(acknowledged){previous=acknowledged.size();}
                ui(()->{motion.begin(uri,false,art);title.setText("Sending to MacBook…");message.setText("Original file · No compression");count.setText(total==1?"Sending 1 file":previous+" / "+total+" files saved");detail.setText(m.name+" · Preparing");progress.setVisibility(View.VISIBLE);progress.setProgress(0);});
                String saved=upload(uri,m);
                final int sent;synchronized(acknowledged){acknowledged.add(uri.toString());sent=acknowledged.size();}
                ui(()->{motion.verified();count.setText(total==1?"1 file saved":sent+" / "+total+" files saved");detail.setText("✓ "+saved);progress.setProgress(100);});
            }
            ui(()->{
                busy=false;finished=true;title.setText("Verified on MacBook");title.setTextColor(GREEN);
                message.setText("The original and saved copy match.");detail.setText(selected.size()+" file"+(selected.size()==1?"":"s")+" received");
                progress.setProgress(100);retry.setVisibility(View.GONE);changePair.setVisibility(View.GONE);cancel.setText("Done");
                Toast.makeText(this,"AirRelay: "+selected.size()+" file(s) saved on Mac",Toast.LENGTH_SHORT).show();
                handler.postDelayed(()->{if(!isFinishing())finish();},1750);
            });
        }catch(Exception e){ui(()->showFailure("Transfer stopped: "+e.getMessage()+". Retry will send only files not acknowledged by the Mac."));}
    }
    private void stop(){
        cancelled=true;HttpURLConnection c=activeConnection;if(c!=null)c.disconnect();finish();
    }
    @Override public void onBackPressed(){stop();}
    @Override protected void onDestroy(){
        destroyed=true;cancelled=true;art.shutdownNow();handler.removeCallbacksAndMessages(null);
        HttpURLConnection c=activeConnection;if(c!=null)c.disconnect();io.shutdownNow();super.onDestroy();
    }
}
