package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.content.Intent;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Three traditional capture boards, one actual neutral typed-history session.
 * Native drawing maps engine coordinates/segments/rings; rules never run in UI. */
public final class LeapPracticeActivity extends Activity {
    static final String ROUTE="localLeapFamily";
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private ExtraPracticeWire.Family family;
    private LeapPracticeCoordinator coordinator;
    private LeapPracticeCoordinator.ViewState visible;
    private boolean busy;
    private int selected=-1;
    private Button beginner,easy,medium,reload,undo;
    private TextView status,goal;
    private LinearLayout choices;
    private BoardView board;
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        String route=getIntent().getStringExtra(ROUTE);
        if("pretwa".equals(route))family=ExtraPracticeWire.Family.PRETWA;
        else if("dashGuti".equals(route))family=ExtraPracticeWire.Family.DASH_GUTI;
        else if("terhuchu".equals(route))family=ExtraPracticeWire.Family.TERHUCHU;
        else {finish();return;}
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);page.setPadding(dp(16),dp(20),dp(16),dp(20));
        scroll.addView(page);setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क",24));
        page.addView(label(family==ExtraPracticeWire.Family.PRETWA?"Pretwa · बिहार":
            family==ExtraPracticeWire.Family.DASH_GUTI?"Dash Guti · वाराणसी":"Terhüchü · Nagaland",20));
        page.addView(label(family==ExtraPracticeWire.Family.TERHUCHU?
            "Step or leap across one opposing stone. Each move ends the turn.":
            "Leap over opposing stones. Capture when possible; keep leaping with the same stone.",16));
        LinearLayout levels=new LinearLayout(this);
        beginner=button("Beginner",()->propose("beginner"));easy=button("Easy",()->propose("easy"));medium=button("Medium",()->propose("medium"));
        levels.addView(beginner,new LinearLayout.LayoutParams(0,-2,1));levels.addView(easy,new LinearLayout.LayoutParams(0,-2,1));
        levels.addView(medium,new LinearLayout.LayoutParams(0,-2,1));page.addView(levels);
        goal=label("",18);page.addView(goal);
        status=label("Restoring saved practice…",16);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);page.addView(status);
        reload=button("Reload saved practice",this::restore);page.addView(reload);
        board=new BoardView();page.addView(board,new LinearLayout.LayoutParams(-1,-2));
        choices=new LinearLayout(this);choices.setOrientation(LinearLayout.VERTICAL);page.addView(choices);
        undo=button("Undo",()->{if(!busy&&visible!=null&&visible.canUndo())run("Checking…",true,coordinator::undo);});page.addView(undo);
        page.addView(button("Return to Sarvatobhadra",this::finish));
        ExtraPracticeWire wire=new ExtraPracticeWire();
        coordinator=new LeapPracticeCoordinator(family,wire,ExtraPracticeAtomicFile.openPrivate(getNoBackupFilesDir(),family,wire));restore();
    }
    private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private TextView label(String value,int size){TextView t=new TextView(this);t.setText(value);t.setTextSize(size);t.setPadding(0,dp(5),0,dp(5));return t;}
    private Button button(String text,Runnable action){Button b=new Button(this);b.setText(text);b.setAllCaps(false);b.setGravity(Gravity.CENTER);b.setMinHeight(dp(48));b.setOnClickListener(v->action.run());return b;}
    private void restore(){if(!busy){visible=null;selected=-1;run("Restoring saved practice…",true,coordinator::reload);}}
    private void propose(String band){
        if(busy||visible==null||!visible.canStart())return;
        if(!visible.needsReplacementConfirmation()){start(band,false);return;}
        new AlertDialog.Builder(this).setTitle("Start a new puzzle?")
            .setMessage("Your current capture practice will be replaced only after the new puzzle is validated and saved.")
            .setNegativeButton("Keep current",null).setPositiveButton("Start new",(d,w)->start(band,true)).show();
    }
    private void start(String band,boolean confirmed){
        if(busy||visible==null||!visible.canStart())return;
        String seed=Long.toUnsignedString(random.nextLong());run("Preparing your puzzle…",true,()->coordinator.startNew(band,seed,confirmed));
    }
    private interface Work{LeapPracticeCoordinator.ViewState execute() throws Exception;}
    private void run(String message,boolean reset,Work work){
        busy=true;status.setText(message);render();
        ENGINE.execute(()->{
            LeapPracticeCoordinator.ViewState result;boolean failed=false;
            try{result=work.execute();}catch(Exception|LinkageError ex){failed=true;result=coordinator.snapshot();}
            final LeapPracticeCoordinator.ViewState next=result;final boolean problem=failed;
            runOnUiThread(()->{if(isDestroyed()||isFinishing())return;visible=next;busy=false;
                if(reset||visible.session==null)selected=-1;
                if(visible.session!=null&&visible.session.board.leap.active!=null)selected=visible.session.board.leap.active;
                else if(visible.session!=null&&!isOrigin(selected,visible.session.board))selected=-1;
                status.setText(problem?(visible.status==LeapPracticeCoordinator.Status.NEEDS_RELOAD?"Saved practice unavailable. Reload before moving.":"Action unavailable. Saved practice is unchanged."):summary());render();});
        });
    }
    private String summary(){
        if(visible==null)return "";
        switch(visible.status){
            case MISSING:return "Choose a difficulty to start.";
            case MALFORMED:return "Saved practice damaged. Reload or replace it after confirmation.";
            case NEEDS_RELOAD:return "Reload saved practice before moving.";
            case PLAYABLE:
                ExtraPracticeBoard b=visible.session.board;
                return b.solved()?"Solved!":!b.playing()?"No turns left. Undo or start again.":b.leap.active!=null?"Continue with the same stone.":"Select a stone, then a legal destination.";
            default:return "";
        }
    }
    private boolean isOrigin(int point,ExtraPracticeBoard b){for(ExtraPracticeWire.Move m:b.leap.moves())if(m.from==point)return true;return false;}
    private void tap(int point){
        if(busy||visible==null||visible.session==null||!visible.session.board.playing())return;
        ExtraPracticeBoard b=visible.session.board;
        if(selected>=0&&selected!=point&&visible.canPlay(selected,point)){hop(selected,point);return;}
        if(isOrigin(point,b)){selected=point;render();}
    }
    private void hop(int from,int to){
        if(busy||visible==null||!visible.canPlay(from,to))return;
        run("Checking…",true,()->coordinator.hop(from,to));
    }
    private void render(){
        boolean enabled=!busy&&visible!=null&&visible.canStart(),has=visible!=null&&visible.session!=null;
        beginner.setEnabled(enabled);easy.setEnabled(enabled);medium.setEnabled(enabled);reload.setEnabled(!busy);
        reload.setVisibility(visible==null||visible.status!=LeapPracticeCoordinator.Status.PLAYABLE?View.VISIBLE:View.GONE);
        board.setVisibility(has?View.VISIBLE:View.GONE);choices.setVisibility(has?View.VISIBLE:View.GONE);
        goal.setVisibility(has?View.VISIBLE:View.GONE);undo.setVisibility(has?View.VISIBLE:View.GONE);
        choices.removeAllViews();board.invalidate();
        if(!has)return;
        ExtraPracticeBoard b=visible.session.board;
        goal.setText("Leave "+b.leap.losingCount+" opposing stones or no legal move · "+b.remaining+" turns left");
        board.setContentDescription("Capture board, "+b.player().length+" your stones, "+b.defender().length+" opposing stones. Use legal move buttons below for accessible play.");
        undo.setEnabled(!busy&&visible.canUndo());
        // Visible accessible alternative to spatial touch: select an origin, then destination.
        if(!b.playing())return;
        choices.addView(label(selected<0?"Select a stone":"Legal destinations for point "+(selected+1),16));
        java.util.LinkedHashSet<Integer> points=new java.util.LinkedHashSet<>();
        for(ExtraPracticeWire.Move move:b.leap.moves())if(selected<0)points.add(move.from);else if(move.from==selected)points.add(move.to);
        LinearLayout row=new LinearLayout(this);int count=0;choices.addView(row);
        for(int point:points){
            if(count>0&&count%3==0){row=new LinearLayout(this);choices.addView(row);}
            final int current=point;
            Button control=button("Point "+(point+1),()->tap(current));control.setEnabled(!busy);row.addView(control,new LinearLayout.LayoutParams(0,-2,1f));count++;
        }
        if(selected>=0&&b.leap.active==null){Button back=button("Choose another stone",()->{selected=-1;render();});back.setEnabled(!busy);choices.addView(back);}
    }
    private final class BoardView extends View {
        private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
        BoardView(){super(LeapPracticeActivity.this);setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);setFocusable(true);}
        @Override protected void onMeasure(int width,int height){int size=MeasureSpec.getSize(width);if(size<=0)size=dp(280);setMeasuredDimension(size,size);}
        float radius(){return Math.max(1f,Math.min(getWidth(),getHeight())/2f-dp(17));}
        float x(int[] p,int scale){return getWidth()/2f+p[0]*radius()/scale;}
        float y(int[] p,int scale){return getHeight()/2f+p[1]*radius()/scale;}
        @Override protected void onDraw(Canvas canvas){
            super.onDraw(canvas);if(visible==null||visible.session==null)return;
            ExtraPracticeBoard b=visible.session.board;ExtraPracticeBoard.LeapProjection p=b.leap;int[][] points=p.points();
            paint.setStyle(Paint.Style.STROKE);paint.setStrokeWidth(dp(2));paint.setColor(0xff8d6334);
            for(int[] segment:p.segments())canvas.drawLine(x(points[segment[0]],p.scale),y(points[segment[0]],p.scale),x(points[segment[1]],p.scale),y(points[segment[1]],p.scale),paint);
            for(int ring:p.rings())canvas.drawCircle(getWidth()/2f,getHeight()/2f,radius()*ring/p.scale,paint);
            paint.setStyle(Paint.Style.FILL);int[] own=b.player(),other=b.defender();
            for(int i=0;i<points.length;i++){
                boolean mine=ExtraPracticeBoard.contains(own,i),theirs=ExtraPracticeBoard.contains(other,i),destination=false;
                for(ExtraPracticeWire.Move move:p.moves())if(move.from==selected&&move.to==i)destination=true;
                paint.setColor(i==selected?0xffd5aa44:mine?0xff196448:theirs?0xffa94734:destination?0xffbe9445:0xffb9a27c);
                canvas.drawCircle(x(points[i],p.scale),y(points[i],p.scale),mine||theirs?dp(11):destination?dp(7):dp(3),paint);
            }
        }
        @Override public boolean onTouchEvent(MotionEvent event){
            if(event.getAction()==MotionEvent.ACTION_DOWN)return true;
            if(event.getAction()!=MotionEvent.ACTION_UP||busy||visible==null||visible.session==null)return true;
            ExtraPracticeBoard.LeapProjection p=visible.session.board.leap;int[][] points=p.points();int nearest=-1;double distance=Double.MAX_VALUE;
            for(int i=0;i<points.length;i++){double d=Math.hypot(event.getX()-x(points[i],p.scale),event.getY()-y(points[i],p.scale));if(d<distance){distance=d;nearest=i;}}
            if(nearest>=0&&distance<=dp(24)){performClick();tap(nearest);}return true;
        }
        @Override public boolean performClick(){super.performClick();return true;}
    }
}
