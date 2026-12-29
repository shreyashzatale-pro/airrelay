package local.airrelay.gesture;

import android.animation.ValueAnimator;
import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.*;
import android.util.Size;
import java.util.concurrent.Executor;

/** A user-controlled preview. The only action that commits the selection is a drop or Send button. */
final class GestureCard extends FrameLayout {
    private final LinearLayout tile, target;
    private final ImageView image;
    private final TextView hint;
    private final Runnable send;
    private float startX,startY;
    private boolean committed=false;
    private final int cardHeight;
    private int dp(float n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private GradientDrawable bg(int color,int stroke,int radius){
        GradientDrawable d=new GradientDrawable();d.setColor(color);d.setCornerRadius(dp(radius));d.setStroke(dp(1),stroke);return d;
    }
    private TextView text(String s,int n,int color,boolean strong){
        TextView t=new TextView(getContext());t.setText(s);t.setTextSize(n);t.setTextColor(color);t.setGravity(Gravity.CENTER);t.setMaxLines(2);
        if(strong)t.setTypeface(Typeface.DEFAULT,Typeface.BOLD);return t;
    }
    GestureCard(Context c,Uri uri,int count,Executor executor,Runnable action){
        super(c);send=action;cardHeight=dp(168);setClipChildren(false);
        setBackground(bg(0xff101626,0xff2d3b50,20));
        target=new LinearLayout(c);target.setOrientation(LinearLayout.VERTICAL);target.setGravity(Gravity.CENTER);
        target.setBackground(bg(0xff172b35,0xff55cbb2,18));
        target.addView(text("▱",30,0xff8ce8d3,true));
        hint=text("Drop here · MacBook",13,0xff99efda,true);target.addView(hint);
        FrameLayout.LayoutParams dest=new FrameLayout.LayoutParams(-1,dp(70),Gravity.BOTTOM);dest.setMargins(dp(14),0,dp(14),dp(14));addView(target,dest);
        tile=new LinearLayout(c);tile.setOrientation(LinearLayout.VERTICAL);tile.setGravity(Gravity.CENTER);
        tile.setPadding(dp(8),dp(8),dp(8),dp(6));tile.setBackground(bg(0xff242a40,0xffb49aff,17));tile.setElevation(dp(8));
        image=new ImageView(c);image.setScaleType(ImageView.ScaleType.CENTER_CROP);image.setClipToOutline(true);image.setBackground(bg(0xff141c2f,0xff30394d,12));image.setImageResource(android.R.drawable.ic_menu_save);
        tile.addView(image,new LinearLayout.LayoutParams(-1,0,1));
        tile.addView(text(count==1?"Hold and drag ↓":count+" files · Drag ↓",13,0xfff1effb,true),new LinearLayout.LayoutParams(-1,dp(34)));
        FrameLayout.LayoutParams src=new FrameLayout.LayoutParams(dp(194),cardHeight,Gravity.TOP|Gravity.CENTER_HORIZONTAL);src.topMargin=dp(17);addView(tile,src);
        tile.setContentDescription("File preview. Drag downward into MacBook, or use Send now.");
        tile.setOnTouchListener((v,e)->{
            if(committed)return false;
            if(e.getAction()==MotionEvent.ACTION_DOWN){tile.animate().cancel();startX=e.getRawX()-tile.getTranslationX();startY=e.getRawY()-tile.getTranslationY();getParent().requestDisallowInterceptTouchEvent(true);tile.setScaleX(.96f);tile.setScaleY(.96f);return true;}
            if(e.getAction()==MotionEvent.ACTION_MOVE){
                float x=e.getRawX()-startX,y=Math.max(-dp(8),Math.min(dp(188),e.getRawY()-startY));
                tile.setTranslationX(Math.max(-dp(55),Math.min(dp(55),x)));tile.setTranslationY(y);
                boolean ready=overTarget();target.setBackground(bg(ready?0xff25584d:0xff172b35,0xff55cbb2,18));hint.setText(ready?"Release to send":"Drop here · MacBook");return true;
            }
            if(e.getAction()==MotionEvent.ACTION_UP||e.getAction()==MotionEvent.ACTION_CANCEL){
                getParent().requestDisallowInterceptTouchEvent(false);
                if(e.getAction()==MotionEvent.ACTION_UP&&overTarget()){commit();return true;}
                tile.animate().translationX(0).translationY(0).scaleX(1).scaleY(1).setDuration(ValueAnimator.areAnimatorsEnabled()?200:0).start();
                hint.setText("Drop here · MacBook");target.setBackground(bg(0xff172b35,0xff55cbb2,18));return true;
            }return false;
        });
        executor.execute(()->{try{Bitmap bmp=c.getContentResolver().loadThumbnail(uri,new Size(480,360),null);if(bmp!=null)post(()->{if(!committed)image.setImageBitmap(bmp);});}catch(Exception ignored){}});
    }
    private boolean overTarget(){return tile.getY()+cardHeight>target.getY()+dp(25)&&tile.getY()>dp(85);}
    void commit(){
        if(committed)return;committed=true;hint.setText("Sending…");
        tile.animate().translationX(0).translationY(dp(190)).scaleX(.46f).scaleY(.46f).alpha(0).setDuration(ValueAnimator.areAnimatorsEnabled()?260:0).withEndAction(()->{setVisibility(GONE);send.run();}).start();
    }
}
