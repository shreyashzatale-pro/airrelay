package local.airrelay.gesture;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.WindowManager;
import android.widget.*;
import org.json.JSONObject;

/** Launched by the authorized USB shell. Never pairs without a visible confirmation. */
public final class TrustActivity extends Activity {
    private LinearLayout root;
    private Button approve,cancel;
    private TextView status;
    private boolean busy;
    private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private TextView text(String s,int size,int color){
        TextView t=new TextView(this); t.setText(s);t.setTextColor(color);t.setTextSize(size);
        t.setGravity(Gravity.CENTER);t.setPadding(0,dp(9),0,dp(9));root.addView(t);return t;
    }
    @Override public void onCreate(Bundle b){
        super.onCreate(b);getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        getWindow().setStatusBarColor(0xff0d101b);getWindow().setNavigationBarColor(0xff0d101b);
        ScrollView scroll=new ScrollView(this);scroll.setBackgroundColor(0xff0d101b);scroll.setFillViewport(true);
        root=new LinearLayout(this);root.setOrientation(LinearLayout.VERTICAL);root.setGravity(Gravity.CENTER);
        root.setPadding(dp(24),dp(28),dp(24),dp(28));scroll.addView(root);setContentView(scroll);
        text("↝  AirRelay",20,0xffb49aff);text("Trust this Mac?",28,0xfff1effb);
        try{
            final String ticket=getIntent().getStringExtra("ticket");
            final int port=getIntent().getIntExtra("usbPort",0);
            final TrustedLink link=new TrustedLink(TrustedLink.decode(getIntent().getStringExtra("certificate")),TrustedLink.random(32),"",8770);
            String code=link.code(ticket);
            text(code.substring(0,4)+" "+code.substring(4),34,0xff85eab9).setTypeface(Typeface.MONOSPACE,Typeface.BOLD);
            status=text("Check that both screens show this code. Trust only your own Mac. Sharing to AirRelay will send selected files to it. This replaces any previous pairing.",15,0xffc5c8db);
            approve=new Button(this);approve.setText("Trust this Mac");approve.setAllCaps(false);
            approve.setFilterTouchesWhenObscured(true);approve.setBackgroundColor(0xffb49aff);approve.setTextColor(0xff161222);
            root.addView(approve,new LinearLayout.LayoutParams(-1,dp(54)));
            cancel=new Button(this);cancel.setText("Cancel");cancel.setAllCaps(false);cancel.setOnClickListener(v->finish());
            root.addView(cancel,new LinearLayout.LayoutParams(-1,dp(54)));
            approve.setOnClickListener(v->{
                if(busy)return;busy=true;approve.setEnabled(false);cancel.setEnabled(false);
                status.setText("Saving this Mac…");
                new Thread(()->{
                    try{
                        JSONObject response=new JSONObject(link.enroll(port,ticket));
                        if(!response.optBoolean("paired")||response.optInt("port")!=link.port)throw new java.io.IOException();
                        link.ip=response.optString("host","");
                        PairStore.save(this,link);
                        runOnUiThread(()->{
                            if(isDestroyed()||isFinishing())return;
                            Toast.makeText(this,"Mac saved. Ready for wireless sharing.",Toast.LENGTH_LONG).show();
                            startActivity(new Intent(this,MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP));finish();
                        });
                    }catch(Exception e){runOnUiThread(()->{
                        busy=false;status.setText("Pairing incomplete. Keep USB connected, unlock your phone and run pair again on the Mac.");
                        cancel.setEnabled(true);cancel.setText("Close");
                    });}
                },"AirRelay pairing").start();
            });
        }catch(Exception e){Toast.makeText(this,"Start pairing from your Mac over USB.",Toast.LENGTH_LONG).show();finish();}
    }
    @Override public void onBackPressed(){if(!busy)super.onBackPressed();}
}
