package local.airrelay.gesture;

import android.animation.ValueAnimator;
import android.content.Context;
import android.graphics.*;
import android.net.Uri;
import android.util.Size;
import android.view.View;
import android.view.animation.DecelerateInterpolator;
import java.util.concurrent.Executor;

/** A finite, progress-driven animation. Never loads the full photo or video. */
final class TransferOrbit extends View {
    private static final int MINT=0xff75f4ca,LILAC=0xffb9a2ff, SKY=0xff74c7ff;
    private final float d;
    private final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG|Paint.FILTER_BITMAP_FLAG);
    private final Path route=new Path(), check=new Path(), clip=new Path();
    private final RectF r=new RectF();
    private Bitmap thumb;
    private volatile int generation;
    private float fraction,burst;
    private boolean reverse;
    private ValueAnimator flight,finish;
    TransferOrbit(Context c){super(c);d=getResources().getDisplayMetrics().density;setVisibility(GONE);setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);}
    void begin(Uri uri, boolean receiving, Executor executor){
        stop();reverse=receiving;thumb=null;fraction=0;burst=0;setVisibility(VISIBLE);
        final int current=++generation;
        if(uri!=null)executor.execute(()->{
            if(current!=generation)return;
            try{
                int side=Math.min(320,Math.round(84*d));
                Bitmap b=getContext().getContentResolver().loadThumbnail(uri,new Size(side,side),null);
                if(b!=null)post(()->{if(generation==current){thumb=b;invalidate();}});
            }catch(Exception ignored){ /* Keep the original document glyph. */ }
        });
        move(.1f,350);
    }
    private void move(float to,int time){
        if(flight!=null)flight.cancel();
        if(!ValueAnimator.areAnimatorsEnabled()){fraction=to;invalidate();return;}
        flight=ValueAnimator.ofFloat(fraction,to);flight.setDuration(time);
        flight.setInterpolator(new DecelerateInterpolator());
        flight.addUpdateListener(a->{fraction=(Float)a.getAnimatedValue();invalidate();});
        flight.start();
    }
    void progress(int percent){move(.10f+.70f*Math.min(1f,Math.max(0,percent)/100f),190);}
    void verified(){
        if(flight!=null)flight.cancel();
        if(!ValueAnimator.areAnimatorsEnabled()){fraction=1;burst=1;invalidate();return;}
        final float from=fraction;
        finish=ValueAnimator.ofFloat(0,1);finish.setDuration(1160);
        finish.setInterpolator(null);
        finish.addUpdateListener(a->{
            float t=(Float)a.getAnimatedValue();
            float u=Math.min(1,t/.49f);
            fraction=from+(1-from)*(1-(1-u)*(1-u)*(1-u));
            burst=Math.max(0,(t-.38f)/.62f);invalidate();
        });finish.start();
    }
    void stop(){generation++;if(flight!=null)flight.cancel();if(finish!=null)finish.cancel();setVisibility(GONE);thumb=null;}
    @Override protected void onDetachedFromWindow(){stop();super.onDetachedFromWindow();}
    private void stroke(int c,float width){p.setShader(null);p.setStyle(Paint.Style.STROKE);p.setStrokeWidth(width);p.setStrokeCap(Paint.Cap.ROUND);p.setStrokeJoin(Paint.Join.ROUND);p.setColor(c);}
    private void fill(int c){p.setShader(null);p.setStyle(Paint.Style.FILL);p.setColor(c);}
    private void endpoint(Canvas c,float x,float y,boolean phone,boolean lit){
        fill(0xff202b44);c.drawCircle(x,y,21,p);
        stroke(lit?MINT:0xff92a3c2,1.7f);
        if(phone){r.set(x-6.6f,y-11,x+6.6f,y+11);c.drawRoundRect(r,3,3,p);c.drawLine(x-1.3f,y+8,x+1.3f,y+8,p);}
        else{r.set(x-10,y-8,x+10,y+5);c.drawRoundRect(r,2,2,p);c.drawLine(x-13,y+8,x+13,y+8,p);}
    }
    @Override protected void onDraw(Canvas c){
        super.onDraw(c);
        float w=getWidth()/d,h=getHeight()/d;if(w<110)return;
        c.save();c.scale(d,d);
        final float a=33,b=w-33,y=h*.59f;float s=fraction;
        float left=reverse?b:a,right=reverse?a:b;
        route.reset();route.moveTo(left,y);route.quadTo(w/2,y-57,right,y);
        stroke(0xff39415f,1.7f);c.drawPath(route,p);
        for(int i=0;i<24;i++){
            float u=i/23f;if(u>s)break;
            fill(i%2==0?SKY:LILAC);p.setAlpha(180);
            c.drawCircle(left+(right-left)*u,y-114*u*(1-u),1.3f,p);
        }
        endpoint(c,a,y,true,reverse?burst>0:true);endpoint(c,b,y,false,reverse||burst>0);
        float x=left+(right-left)*s,cy=y-114*s*(1-s);
        float radius=20+4*(float)Math.sin(s*Math.PI);
        fill(0xff13192b);p.setShader(new RadialGradient(x,cy,radius*1.7f,0x66a17aff,0x0013192b,Shader.TileMode.CLAMP));c.drawCircle(x,cy,radius*1.7f,p);
        fill(0xff272d49);c.drawCircle(x,cy,radius,p);
        if(thumb!=null){
            c.save();clip.reset();clip.addCircle(x,cy,radius-2,Path.Direction.CW);c.clipPath(clip);
            float m=radius/Math.min(thumb.getWidth(),thumb.getHeight());
            float tx=thumb.getWidth()*m,ty=thumb.getHeight()*m;
            r.set(x-tx,cy-ty,x+tx,cy+ty);c.drawBitmap(thumb,null,r,p);c.restore();
        }else{
            stroke(LILAC,1.7f);r.set(x-7,cy-9,x+7,cy+9);c.drawRoundRect(r,2,2,p);
            c.drawLine(x-3,cy-3,x+3,cy-3,p);c.drawLine(x-3,cy+1,x+2,cy+1,p);
        }
        stroke(LILAC,2);p.setShader(new LinearGradient(x-radius,cy,x+radius,cy,LILAC,MINT,Shader.TileMode.CLAMP));
        c.drawCircle(x,cy,radius,p);
        for(int i=0;i<5;i++){
            double angle=s*7+i*1.25664;
            fill(i%2==0?MINT:LILAC);
            c.drawCircle(x+(float)Math.cos(angle)*(radius+5),cy+(float)Math.sin(angle)*(radius+5),i%2==0?1.8f:1.2f,p);
        }
        if(burst>0){
            float k=burst;
            stroke(MINT,1.1f);p.setAlpha((int)(180*(1-k)));c.drawCircle(right,y,22+19*k,p);
            for(int j=0;j<12;j++){
                double theta=j*Math.PI/6+.2;float rr=20+k*(12+j%3*5);
                fill(j%2==0?MINT:SKY);p.setAlpha((int)(240*(1-k)));
                c.drawCircle(right+(float)Math.cos(theta)*rr,y+(float)Math.sin(theta)*rr,1.8f,p);
            }
            float bx=reverse?right+14:right-14,by=y+13;
            fill(MINT);c.drawCircle(bx,by,10*Math.min(1,k*5),p);
            if(k>.2f){stroke(0xff0b312f,2);check.reset();check.moveTo(bx-4,by);check.lineTo(bx-1,by+3);check.lineTo(bx+5,by-3);c.drawPath(check,p);}
        }
        c.restore();
    }
}
