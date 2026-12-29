package local.airrelay.gesture;

import android.app.Activity;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.content.Intent;
import android.content.ClipData;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.provider.OpenableColumns;
import android.util.Size;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.*;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URLEncoder;
import java.util.ArrayList;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class MainActivity extends Activity {
    static final int REQUEST_FILES=101, REQUEST_SAVE=102;
    static final int BG=0xff0d101b, PANEL=0xff191e2e, ACCENT=0xffb49aff, TEXT=0xfff1effb, MUTED=0xffaaaac0, GREEN=0xff85eab9;
    final Handler handler=new Handler(Looper.getMainLooper());
    final ExecutorService io=Executors.newSingleThreadExecutor();
    final ExecutorService thumbnails=Executors.newFixedThreadPool(2);
    final ArrayList<Item> files=new ArrayList<>();
    LinearLayout root, pair, shelf, incoming;
    EditText addressBox;
    Button retry, forget;
    TextView info;
    String override="";
    TextView status, progressText;
    ProgressBar progress;
    TransferOrbit motion;
    volatile TrustedLink link;
    volatile boolean connected=false, busy=false, polling=false;
    String incomingSnapshot="";
    JSONObject pendingDownload;
    boolean destroyed=false, visible=false;
    static class Item {
        final Uri uri; final String name; final long size;
        Item(Uri u,String n,long s){uri=u;name=n;size=s;}
    }

    int dp(float v){return Math.round(v*getResources().getDisplayMetrics().density);}
    GradientDrawable rounded(int color,float radius){
        GradientDrawable d=new GradientDrawable();d.setColor(color);d.setCornerRadius(dp(radius));return d;
    }
    TextView text(String s,int size,int color,boolean bold){
        TextView t=new TextView(this);t.setText(s);t.setTextSize(size);t.setTextColor(color);
        if(bold)t.setTypeface(Typeface.DEFAULT,Typeface.BOLD);return t;
    }
    LinearLayout box(boolean horizontal){
        LinearLayout l=new LinearLayout(this);l.setOrientation(horizontal?LinearLayout.HORIZONTAL:LinearLayout.VERTICAL);return l;
    }
    Button button(String label,boolean primary){
        Button b=new Button(this);b.setText(label);b.setAllCaps(false);b.setTextSize(14);
        b.setTextColor(primary?0xff151122:TEXT);b.setBackground(rounded(primary?ACCENT:0xff2b3045,12));
        b.setPadding(dp(12),dp(8),dp(12),dp(8));b.setMinHeight(dp(46));return b;
    }
    void gap(LinearLayout l,int height){View v=new View(this);l.addView(v,new LinearLayout.LayoutParams(1,dp(height)));}
    void panel(LinearLayout p){p.setPadding(dp(16),dp(16),dp(16),dp(16));p.setBackground(rounded(PANEL,20));}
    void addText(LinearLayout l,String s,int size,int color,boolean bold){l.addView(text(s,size,color,bold));}
    void toast(String s){if(!destroyed)Toast.makeText(this,s,Toast.LENGTH_SHORT).show();}
    void onMain(Runnable r){runOnUiThread(()->{if(!destroyed)r.run();});}

    @Override public void onCreate(Bundle b){
        super.onCreate(b);getWindow().setStatusBarColor(BG);getWindow().setNavigationBarColor(BG);


        ScrollView scroll=new ScrollView(this);scroll.setFillViewport(true);scroll.setBackgroundColor(BG);
        root=box(false);root.setPadding(dp(16),dp(18),dp(16),dp(28));scroll.addView(root);setContentView(scroll);
        LinearLayout header=box(true);header.setGravity(Gravity.CENTER_VERTICAL);
        TextView title=text("↝  AirRelay",25,TEXT,true);header.addView(title,new LinearLayout.LayoutParams(0,-2,1));
        status=text("● Offline",13,MUTED,true);header.addView(status);root.addView(header);gap(root,17);
        pair=box(false);panel(pair);
        info=text("",14,TEXT,false);pair.addView(info);gap(pair,6);
        addressBox=new EditText(this);addressBox.setSingleLine(true);addressBox.setHint("Optional Mac Wi-Fi IP");
        addressBox.setTextColor(TEXT);addressBox.setHintTextColor(MUTED);
        addressBox.setInputType(android.text.InputType.TYPE_CLASS_TEXT|android.text.InputType.TYPE_TEXT_VARIATION_URI);
        pair.addView(addressBox);
        retry=button("Find Mac",true);retry.setOnClickListener(v->{
            String typed=addressBox.getText().toString().trim();
            if(!typed.isEmpty()&&!TrustedLink.local(typed)){toast("Enter only the private Wi-Fi IPv4 address");return;}
            if(busy)return;
            override=typed;link=null;info.setText("Looking for your Mac…");
            if(!polling)poll();else toast("Trying after this check");
        });pair.addView(retry);gap(pair,5);
        forget=button("Forget Mac",false);forget.setOnClickListener(v->{
            if(busy)return;
            new android.app.AlertDialog.Builder(this).setTitle("Forget this Mac?")
                .setMessage("You will need USB to pair again. To revoke this phone on the Mac, use the revoke command there too.")
                .setNegativeButton("Cancel",null).setPositiveButton("Forget",(dialog,which)->{
                    if(busy)return;
                    busy=true;io.execute(()->{
                        try{PairStore.forget(this);}catch(Exception ex){onMain(()->toast("Could not remove all pairing data"));}
                        onMain(()->{busy=false;link=null;override="";addressBox.setText("");setConnected(false);});
                    });
                }).show();
        });pair.addView(forget);
        root.addView(pair);gap(root,14);
        LinearLayout sendPanel=box(false);panel(sendPanel);
        addText(sendPanel,"Swipe to send",25,TEXT,true);gap(sendPanel,4);
        addText(sendPanel,"Choose a file, then drag its tile to either edge. Release to send directly to your Mac.",14,MUTED,false);gap(sendPanel,14);
        LinearLayout choices=box(true);Button media=button("Photos & videos",true),documents=button("Files",false);
        media.setOnClickListener(v->choose(true));documents.setOnClickListener(v->choose(false));
        LinearLayout.LayoutParams half=new LinearLayout.LayoutParams(0,dp(48),1);half.setMargins(0,0,dp(5),0);
        choices.addView(media,half);choices.addView(documents,new LinearLayout.LayoutParams(0,dp(48),1));sendPanel.addView(choices);gap(sendPanel,12);
        shelf=box(false);sendPanel.addView(shelf);
        motion=new TransferOrbit(this);sendPanel.addView(motion,new LinearLayout.LayoutParams(-1,dp(120)));
        progressText=text("",12,MUTED,false);progressText.setVisibility(View.GONE);sendPanel.addView(progressText);
        progress=new ProgressBar(this,null,android.R.attr.progressBarStyleHorizontal);progress.setMax(100);
        progress.setProgressTintList(android.content.res.ColorStateList.valueOf(ACCENT));progress.setVisibility(View.GONE);
        sendPanel.addView(progress,new LinearLayout.LayoutParams(-1,dp(8)));root.addView(sendPanel);gap(root,14);
        LinearLayout incomingPanel=box(false);panel(incomingPanel);addText(incomingPanel,"From MacBook",19,TEXT,true);gap(incomingPanel,4);
        addText(incomingPanel,"Tap Download to choose where to save a file.",13,MUTED,false);incoming=box(false);incomingPanel.addView(incoming);root.addView(incomingPanel);
        gap(root,12);addText(root,"Private Wi-Fi or hotspot · Encrypted transfers · No cloud",12,MUTED,false);
        renderShelf();renderIncoming(new JSONArray());
        acceptShare(getIntent());

    }
    @Override protected void onResume(){
        super.onResume();
        visible=true;
        if(!busy&&!polling){link=null;setConnected(false);}
        handler.removeCallbacks(tick);handler.post(tick);
    }
    @Override protected void onPause(){
        visible=false;handler.removeCallbacks(tick);super.onPause();
    }
    @Override protected void onNewIntent(Intent intent){super.onNewIntent(intent);setIntent(intent);acceptShare(intent);}
    @Override protected void onDestroy(){destroyed=true;handler.removeCallbacks(tick);io.shutdownNow();thumbnails.shutdownNow();super.onDestroy();}

    Runnable tick=new Runnable(){public void run(){
        if(destroyed||!visible)return;
        poll();handler.postDelayed(this,connected?3500:6000);
    }};
    void setConnected(boolean value){
        connected=value;boolean paired=PairStore.paired(this);
        status.setText(value?"●  Connected":paired?"●  Offline":"●  Not paired");status.setTextColor(value?GREEN:MUTED);
        info.setText(value?"Trusted MacBook · Encrypted":paired?"Finding your trusted Mac on this network…":"Pair once by USB. Run setup.sh on your Mac and compare the code on both screens.");
        addressBox.setVisibility(paired&&!value?View.VISIBLE:View.GONE);
        retry.setVisibility(paired&&!value?View.VISIBLE:View.GONE);
        forget.setVisibility(paired?View.VISIBLE:View.GONE);
        if(!value&&!incomingSnapshot.isEmpty()){incomingSnapshot="";renderIncoming(new JSONArray());}
    }
    HttpURLConnection request(String path,String method)throws Exception{
        TrustedLink active=link;
        if(active==null)throw new IOException("Waiting for your Mac");
        return active.request(path,method);
    }
    String readResponse(InputStream input)throws IOException{
        if(input==null)return "";try(InputStream in=input;ByteArrayOutputStream b=new ByteArrayOutputStream()){
            byte[] data=new byte[8192];int n;while((n=in.read(data))!=-1){b.write(data,0,n);if(b.size()>1048576)throw new IOException("Response too large");}
            return b.toString("UTF-8");
        }
    }
    JSONObject jsonResponse(HttpURLConnection c)throws Exception{
        int code=c.getResponseCode();String body=readResponse(code>=200&&code<300?c.getInputStream():c.getErrorStream());
        JSONObject result;try{result=new JSONObject(body);}catch(Exception e){throw new IOException("Mac returned HTTP "+code);}
        if(code<200||code>=300)throw new IOException(result.optString("error","HTTP "+code));return result;
    }
    void poll(){
        if(destroyed||!visible||busy||polling)return;
        if(!PairStore.paired(this)){setConnected(false);return;}
        polling=true;
        final String manual=override;override="";
        io.execute(()->{
            try{
                TrustedLink active=link;
                if(active==null||!manual.isEmpty()){
                    active=PairStore.load(this);
                    if(!manual.isEmpty())active.ip=manual;
                    active.resolve();PairStore.remember(this,active);
                }
                HttpURLConnection c=active.request("/api/state","GET");
                c.setConnectTimeout(2200);c.setReadTimeout(3500);
                JSONObject s;try{s=jsonResponse(c);}finally{c.disconnect();}
                JSONArray a=s.optJSONArray("incoming");final JSONArray result=a==null?new JSONArray():a;
                link=active;
                onMain(()->{setConnected(true);addressBox.setText("");if(!incomingSnapshot.equals(result.toString())){incomingSnapshot=result.toString();renderIncoming(result);}});
            }catch(Exception e){
                link=null;
                onMain(()->{setConnected(false);if(PairStore.paired(this))info.setText(e.getMessage()==null?"Waiting for your Mac…":e.getMessage());});
            }finally{onMain(()->{polling=false;if(!override.isEmpty())poll();});}
        });
    }
    void choose(boolean media){
        Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT);
        i.addCategory(Intent.CATEGORY_OPENABLE);i.setType("*/*");i.putExtra(Intent.EXTRA_ALLOW_MULTIPLE,true);
        if(media)i.putExtra(Intent.EXTRA_MIME_TYPES,new String[]{"image/*","video/*"});
        try{startActivityForResult(i,REQUEST_FILES);}catch(Exception e){toast("No file picker available");}
    }
    void acceptShare(Intent i){
        if(i==null)return;String a=i.getAction();
        if(Intent.ACTION_SEND.equals(a)){
            Uri uri=i.getParcelableExtra(Intent.EXTRA_STREAM);if(uri!=null)add(uri);
        }else if(Intent.ACTION_SEND_MULTIPLE.equals(a)){
            ArrayList<Uri> list=i.getParcelableArrayListExtra(Intent.EXTRA_STREAM);if(list!=null)for(Uri u:list)add(u);
        }
        if(Intent.ACTION_SEND.equals(a)||Intent.ACTION_SEND_MULTIPLE.equals(a)) {
            ClipData clip=i.getClipData();if(clip!=null)for(int j=0;j<clip.getItemCount();j++){Uri u=clip.getItemAt(j).getUri();if(u!=null)add(u);}
            i.setAction(null);
        }
    }
    @Override protected void onActivityResult(int key,int result,Intent i){
        super.onActivityResult(key,result,i);if(result!=RESULT_OK||i==null)return;
        if(key==REQUEST_FILES){ClipData c=i.getClipData();if(c!=null)for(int j=0;j<c.getItemCount();j++)add(c.getItemAt(j).getUri());else if(i.getData()!=null)add(i.getData());}
        if(key==REQUEST_SAVE&&pendingDownload!=null&&i.getData()!=null){JSONObject entry=pendingDownload;pendingDownload=null;download(entry,i.getData());}
    }
    void add(Uri u){
        if(u==null||!"content".equals(u.getScheme())){toast("Choose a file from the Android picker");return;}
        for(Item f:files)if(f.uri.equals(u))return;
        String name="Selected file";long size=-1;
        try(Cursor c=getContentResolver().query(u,new String[]{OpenableColumns.DISPLAY_NAME,OpenableColumns.SIZE},null,null,null)){
            if(c!=null&&c.moveToFirst()){
                int n=c.getColumnIndex(OpenableColumns.DISPLAY_NAME),z=c.getColumnIndex(OpenableColumns.SIZE);
                if(n>=0&&!c.isNull(n))name=c.getString(n);if(z>=0&&!c.isNull(z))size=c.getLong(z);
            }
        }catch(Exception ignored){}
        files.add(new Item(u,name,size));renderShelf();
    }
    String sizeLabel(long n){if(n<0)return "Size unknown";if(n<1024)return n+" B";if(n<1048576)return String.format(java.util.Locale.US,"%.1f KB",n/1024.0);return String.format(java.util.Locale.US,"%.1f MB",n/1048576.0);}
    void renderShelf(){
        shelf.removeAllViews();
        if(files.isEmpty()){TextView empty=text("No files selected. Add photos, videos or documents.",13,MUTED,false);empty.setPadding(0,dp(18),0,dp(18));shelf.addView(empty);return;}
        for(Item item:files){
            LinearLayout tile=box(true);tile.setGravity(Gravity.CENTER_VERTICAL);tile.setPadding(dp(9),dp(9),dp(9),dp(9));tile.setBackground(rounded(0xff252b40,15));
            ImageView thumb=new ImageView(this);thumb.setScaleType(ImageView.ScaleType.CENTER_CROP);thumb.setBackground(rounded(0xff121726,10));thumb.setClipToOutline(true);
            tile.addView(thumb,new LinearLayout.LayoutParams(dp(72),dp(72)));
            LinearLayout details=box(false);details.setPadding(dp(10),0,dp(4),0);
            TextView n=text(item.name,15,TEXT,true);n.setMaxLines(2);n.setEllipsize(android.text.TextUtils.TruncateAt.END);details.addView(n);
            addText(details,sizeLabel(item.size)+" · Swipe ← or →",12,MUTED,false);tile.addView(details,new LinearLayout.LayoutParams(0,-2,1));
            Button send=button("↗",false);send.setContentDescription("Send "+item.name);send.setOnClickListener(v->send(item,"right",tile));tile.addView(send,new LinearLayout.LayoutParams(dp(46),dp(46)));
            Button remove=button("×",false);remove.setContentDescription("Remove "+item.name);remove.setOnClickListener(v->{if(!busy){files.remove(item);renderShelf();}});
            LinearLayout.LayoutParams rm=new LinearLayout.LayoutParams(dp(44),dp(46));rm.setMargins(dp(4),0,0,0);tile.addView(remove,rm);
            tile.setContentDescription(item.name+", swipe left or right to send");
            tile.setOnTouchListener(new View.OnTouchListener(){
                float x,y;
                public boolean onTouch(View v,MotionEvent e){
                    if(busy)return false;
                    if(e.getAction()==MotionEvent.ACTION_DOWN){x=e.getRawX();y=e.getRawY();return true;}
                    if(e.getAction()==MotionEvent.ACTION_MOVE){
                        float dx=e.getRawX()-x,dy=e.getRawY()-y;if(Math.abs(dx)>dp(10)&&Math.abs(dx)>Math.abs(dy)){v.getParent().requestDisallowInterceptTouchEvent(true);v.setTranslationX(dx*0.8f);v.setAlpha(Math.max(.55f,1-Math.abs(dx)/dp(480)));}return true;
                    }
                    if(e.getAction()==MotionEvent.ACTION_UP){float dx=e.getRawX()-x,dy=e.getRawY()-y;v.getParent().requestDisallowInterceptTouchEvent(false);if(Math.abs(dx)>dp(75)&&Math.abs(dx)>Math.abs(dy)){send(item,dx<0?"left":"right",tile);}else{v.animate().translationX(0).alpha(1).setDuration(160).start();v.performClick();}return true;}
                    if(e.getAction()==MotionEvent.ACTION_CANCEL){v.animate().translationX(0).alpha(1).setDuration(160).start();return true;}return false;
                }
            });
            LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,-2);lp.setMargins(0,0,0,dp(9));shelf.addView(tile,lp);
            thumbnails.execute(()->{try{Bitmap bitmap=getContentResolver().loadThumbnail(item.uri,new Size(dp(100),dp(100)),null);onMain(()->thumb.setImageBitmap(bitmap));}catch(Exception ignored){onMain(()->thumb.setImageResource(android.R.drawable.ic_menu_save));}});
        }
    }
    String esc(String s)throws Exception{return URLEncoder.encode(s,"UTF-8").replace("+","%20");}
    void send(Item item,String edge,View tile){
        if(busy||!connected){tile.animate().translationX(0).alpha(1).setDuration(180).start();toast("Wait for your Mac to connect");return;}
        busy=true;motion.begin(item.uri,false,thumbnails);tile.animate().translationX((edge.equals("left")?-1:1)*dp(430)).alpha(0).setDuration(200).start();
        progress.setVisibility(View.VISIBLE);progressText.setVisibility(View.VISIBLE);progress.setProgress(0);progressText.setText("Preparing "+item.name);
        io.execute(()->{
            File staged=null;
            try{
                long length=item.size;
                if(length<0){
                    staged=File.createTempFile("relay-",".part",getCacheDir());
                    try(InputStream in=getContentResolver().openInputStream(item.uri);OutputStream out=new FileOutputStream(staged)){
                        if(in==null)throw new IOException("Cannot open file");
                        byte[] buf=new byte[262144];int n;long total=0;while((n=in.read(buf))!=-1){total+=n;if(total>2147483648L)throw new IOException("Unknown-size file exceeds 2 GB");out.write(buf,0,n);}
                    }
                    length=staged.length();
                }
                HttpURLConnection c=request("/api/v2/upload?name="+esc(item.name)+"&edge="+edge,"POST");
                try{
                    String hash;
                    try(InputStream in=staged==null?getContentResolver().openInputStream(item.uri):new FileInputStream(staged)){
                        if(in==null)throw new IOException("Cannot open file");
                        hash=OriginalBytes.upload(c,in,length,pct->onMain(()->{motion.progress(pct);progress.setProgress(pct);progressText.setText(item.name+" · "+pct+"%");}));
                    }
                    onMain(()->progressText.setText("Checking the copy on your Mac…"));
                    JSONObject response=jsonResponse(c);
                    OriginalBytes.match(hash,response.optString("sha256"));
                    if(!response.optBoolean("verified") || response.optLong("size",-1)!=length)throw new IOException("Update the Mac receiver and retry.");
                    String finalName=response.optString("name",item.name);
                    onMain(()->{files.remove(item);motion.verified();toast("Verified on Mac · "+finalName);});
                }finally{c.disconnect();}
            }catch(Exception e){onMain(()->{motion.stop();tile.animate().translationX(0).alpha(1).setDuration(180).start();toast("Transfer failed: "+e.getMessage());});}
            finally{if(staged!=null)staged.delete();busy=false;onMain(()->{progress.setVisibility(View.GONE);progressText.setVisibility(View.GONE);renderShelf();poll();});}
        });
    }
    void renderIncoming(JSONArray items){
        incoming.removeAllViews();if(items.length()==0){TextView empty=text("No incoming files yet",13,MUTED,false);empty.setPadding(0,dp(14),0,dp(8));incoming.addView(empty);return;}
        for(int i=0;i<items.length();i++){
            JSONObject entry=items.optJSONObject(i);if(entry==null)continue;
            LinearLayout row=box(true);row.setGravity(Gravity.CENTER_VERTICAL);row.setPadding(0,dp(10),0,0);
            LinearLayout d=box(false);TextView name=text(entry.optString("name"),14,TEXT,true);name.setMaxLines(2);d.addView(name);addText(d,sizeLabel(entry.optLong("size"))+" · "+entry.optString("status"),12,MUTED,false);row.addView(d,new LinearLayout.LayoutParams(0,-2,1));
            Button download=button("Download",false);download.setOnClickListener(v->{if(busy||!connected){toast("Connect and finish current transfer first");return;}pendingDownload=entry;Intent intent=new Intent(Intent.ACTION_CREATE_DOCUMENT);intent.addCategory(Intent.CATEGORY_OPENABLE);intent.setType("application/octet-stream");intent.putExtra(Intent.EXTRA_TITLE,entry.optString("name","file"));startActivityForResult(intent,REQUEST_SAVE);});row.addView(download);
            incoming.addView(row);
        }
    }
    void download(JSONObject entry,Uri destination){
        if(busy)return;
        busy=true;motion.begin(null,true,thumbnails);
        progress.setVisibility(View.VISIBLE);progressText.setVisibility(View.VISIBLE);progress.setProgress(0);
        motion.post(()->motion.requestRectangleOnScreen(new android.graphics.Rect(0,0,motion.getWidth(),motion.getHeight())));
        String name=entry.optString("name");
        progressText.setText("Receiving "+name);
        io.execute(()->{
            boolean touched=false;
            try{
                String key=esc(entry.optString("id")), expected=entry.optString("sha256","");
                long total=entry.optLong("size",-1);
                if(expected.isEmpty()||total<0)throw new IOException("Update the Mac receiver and retry.");
                HttpURLConnection c=request("/api/download?id="+key,"GET");
                c.setRequestProperty("Accept-Encoding","identity");
                try{
                    if(c.getResponseCode()!=200)throw new IOException("Mac file unavailable");
                    OriginalBytes.match(expected,c.getHeaderField("X-AirRelay-SHA256"));
                    try(OutputStream out=getContentResolver().openOutputStream(destination,"wt")){
                        if(out==null)throw new IOException("Cannot open destination");
                        touched=true;
                        OriginalBytes.download(c,out,total,expected,pct->onMain(()->{
                            motion.progress(pct);progress.setProgress(pct);progressText.setText(name+" · "+pct+"%");
                        }));
                    }
                } finally {c.disconnect();}
                onMain(()->progressText.setText("Verifying saved file…"));
                try(InputStream in=getContentResolver().openInputStream(destination)){
                    OriginalBytes.verifySaved(in,total,expected);
                }
                onMain(()->{motion.verified();progress.setProgress(100);progressText.setText("Original verified · "+name);toast("Saved and verified on phone");});
                try {
                    HttpURLConnection ack=request("/api/v2/receipt?id="+key,"POST");
                    try{
                        ack.setRequestProperty("X-AirRelay-SHA256",expected);
                        ack.setReadTimeout(4500);ack.setDoOutput(true);ack.setFixedLengthStreamingMode(0);
                        ack.getOutputStream().close();jsonResponse(ack);
                    }finally{ack.disconnect();}
                }catch(Exception ignored){onMain(()->toast("Phone copy verified. Mac receipt unavailable."));}
            }catch(Exception e){
                String note=touched?" Check the destination for a partial copy.":"";
                onMain(()->{motion.stop();progressText.setText("Not verified · "+e.getMessage()+note);toast("Download could not be verified");});
            }finally{onMain(()->{busy=false;progress.setVisibility(View.GONE);poll();});}
        });
    }
}
