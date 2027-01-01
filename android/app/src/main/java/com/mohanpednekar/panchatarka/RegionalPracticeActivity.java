package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.accessibility.AccessibilityEvent;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.HorizontalScrollView;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Real seed tactics and concentric maze local practice. Mechanics and committed replay own every result. */
public final class RegionalPracticeActivity extends Activity {
    static final String ROUTE="localRegionalFamily";
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private ExtraPracticeWire.Family family;
    private TacticalPracticeCoordinator coordinator;
    private TacticalPracticeCoordinator.ViewState visible;
    private boolean busy,showMazeGuide;
    private Button beginner,easy,medium,reload,undo,guideToggle,restart;
    private TextView status,goal;
    private LinearLayout pitBoard,choices,guideRows;
    private HorizontalScrollView pitScroll;
    private MazeView maze;
    private boolean isMaze(){return family==ExtraPracticeWire.Family.RING_MAZE;}
    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        String route=getIntent().getStringExtra(ROUTE);
        if("seedCapture".equals(route))family=ExtraPracticeWire.Family.SEED_CAPTURE;
        else if("ringMaze".equals(route))family=ExtraPracticeWire.Family.RING_MAZE;
        else{finish();return;}
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);page.setPadding(dp(16),dp(20),dp(16),dp(20));
        scroll.addView(page);setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क",24));
        page.addView(label(isMaze()?"Chakravyuha · चक्रव्यूह":"Vai Lung Thlan · Mizoram",20));
        LinearLayout titleActions=new LinearLayout(this);
        titleActions.addView(button("How to play",()->RegionalPracticeRuleDialog.show(this,family)),new LinearLayout.LayoutParams(0,-2,1));
        restart=button("Restart",this::confirmRestart);titleActions.addView(restart,new LinearLayout.LayoutParams(0,-2,1));page.addView(titleActions);
        page.addView(label("Untimed local practice",14));
        page.addView(label(isMaze()?"Follow the open passages from the outer entrance to the centre. Step back to retrace your trail.":"Choose a pit from your row and sow round the board. If the last seed lands alone, collect it and the unbroken run of single seeds behind it.",16));
        LinearLayout levels=new LinearLayout(this);
        beginner=button("Beginner",()->propose("beginner"));easy=button("Easy",()->propose("easy"));medium=button("Medium",()->propose("medium"));
        levels.addView(beginner,new LinearLayout.LayoutParams(0,-2,1));levels.addView(easy,new LinearLayout.LayoutParams(0,-2,1));levels.addView(medium,new LinearLayout.LayoutParams(0,-2,1));
        easy.setVisibility(family.supports("easy")?View.VISIBLE:View.GONE);medium.setVisibility(family.supports("medium")?View.VISIBLE:View.GONE);page.addView(levels);
        goal=label("",18);page.addView(goal);status=label("Restoring saved practice…",16);
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);page.addView(status);
        reload=button("Reload saved practice",this::restore);page.addView(reload);
        maze=new MazeView();page.addView(maze,new LinearLayout.LayoutParams(-1,-2));
        guideToggle=button("Show maze guide",()->{showMazeGuide=!showMazeGuide;render();});page.addView(guideToggle);
        guideRows=new LinearLayout(this);guideRows.setOrientation(LinearLayout.VERTICAL);page.addView(guideRows);
        pitScroll=new HorizontalScrollView(this);pitScroll.setScrollbarFadingEnabled(false);
        pitBoard=new LinearLayout(this);pitBoard.setOrientation(LinearLayout.VERTICAL);pitScroll.addView(pitBoard,new android.widget.FrameLayout.LayoutParams(-2,-2));page.addView(pitScroll);
        choices=new LinearLayout(this);choices.setOrientation(LinearLayout.VERTICAL);page.addView(choices);
        undo=button("Undo",()->{if(!busy&&visible!=null&&visible.canUndo())run("Checking…",coordinator::undo);});page.addView(undo);
        page.addView(button("Return to Sarvatobhadra",this::finish));
        ExtraPracticeWire wire=new ExtraPracticeWire();coordinator=new TacticalPracticeCoordinator(family,wire,ExtraPracticeAtomicFile.openPrivate(getNoBackupFilesDir(),family,wire));restore();
        RegionalPracticeRuleDialog.firstEncounter(this,family);
    }
    private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private TextView label(String value,int size){TextView t=new TextView(this);t.setText(value);t.setTextSize(size);t.setPadding(0,dp(5),0,dp(5));return t;}
    private Button button(String text,Runnable action){Button b=new Button(this);b.setText(text);b.setAllCaps(false);b.setGravity(Gravity.CENTER);b.setMinHeight(dp(48));b.setMinWidth(0);b.setMinimumWidth(0);b.setOnClickListener(v->action.run());return b;}
    private void restore(){if(!busy){visible=null;run("Restoring saved practice…",coordinator::reload);}}
    private void confirmRestart(){
        if(busy||visible==null||visible.session==null)return;
        new AlertDialog.Builder(this).setTitle("Restart this puzzle?")
            .setMessage("Your moves will be cleared. The same starting board and goal will remain.")
            .setNegativeButton("Keep playing",null).setPositiveButton("Restart",(d,w)->{
                if(!busy&&visible!=null&&visible.session!=null)run("Restarting…",()->coordinator.restart(true));
            }).show();
    }
    private void propose(String band){
        if(busy||visible==null||!visible.canStart()||!family.supports(band))return;
        if(!visible.needsReplacementConfirmation()){start(band,false);return;}
        new AlertDialog.Builder(this).setTitle("Start a new puzzle?")
            .setMessage("Your saved practice will be replaced only after the new puzzle is validated and saved.")
            .setNegativeButton("Keep current",null).setPositiveButton("Start new",(d,w)->start(band,true)).show();
    }
    private void start(String band,boolean confirmed){
        if(busy||visible==null||!visible.canStart())return;
        String seed=Long.toUnsignedString(random.nextLong());run("Preparing your puzzle…",()->coordinator.startNew(band,seed,confirmed));
    }
    private interface Work{TacticalPracticeCoordinator.ViewState execute()throws Exception;}
    private void run(String message,Work work){
        busy=true;status.setText(message);render();
        ENGINE.execute(()->{
            TacticalPracticeCoordinator.ViewState result;boolean failed=false;
            try{result=work.execute();}catch(Exception|LinkageError ex){failed=true;result=coordinator.snapshot();}
            final TacticalPracticeCoordinator.ViewState next=result;final boolean problem=failed;
            runOnUiThread(()->{if(isDestroyed()||isFinishing())return;visible=next;busy=false;
                status.setText(problem?(visible.status==TacticalPracticeCoordinator.Status.NEEDS_RELOAD?"Saved practice unavailable. Reload before moving.":"Action unavailable. Saved practice is unchanged."):summary());render();});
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
                return b.solved()?"Solved!":!b.playing()?"No turns left. Undo or start again.":isMaze()?"Choose an open neighbouring cell.":"Choose a pit in your row.";
            default:return "";
        }
    }
    private void move(int point){if(!busy&&visible!=null&&visible.canPlay(point))run("Checking…",()->coordinator.play(point));}
    private static String cellName(int cell){
        if(cell==60)return "Centre";if(cell==0)return "Entrance, ring 1, sector 1";
        return "Ring "+(cell/12+1)+", sector "+(cell%12+1);
    }
    private void render(){
        boolean canStart=!busy&&visible!=null&&visible.canStart(),has=visible!=null&&visible.session!=null;
        restart.setEnabled(!busy&&has);
        beginner.setEnabled(canStart);easy.setEnabled(canStart&&family.supports("easy"));medium.setEnabled(canStart&&family.supports("medium"));
        reload.setEnabled(!busy);reload.setVisibility(visible==null||visible.status!=TacticalPracticeCoordinator.Status.PLAYABLE?View.VISIBLE:View.GONE);
        maze.setVisibility(has&&isMaze()?View.VISIBLE:View.GONE);pitScroll.setVisibility(has&&!isMaze()?View.VISIBLE:View.GONE);choices.setVisibility(has&&isMaze()?View.VISIBLE:View.GONE);
        goal.setVisibility(has?View.VISIBLE:View.GONE);undo.setVisibility(has?View.VISIBLE:View.GONE);
        guideToggle.setVisibility(has&&isMaze()?View.VISIBLE:View.GONE);
        guideRows.setVisibility(has&&isMaze()&&showMazeGuide?View.VISIBLE:View.GONE);
        pitBoard.removeAllViews();choices.removeAllViews();guideRows.removeAllViews();maze.invalidate();if(!has)return;
        ExtraPracticeBoard b=visible.session.board;
        undo.setEnabled(!busy&&visible.canUndo());
        if(isMaze()){
            int[] path=b.player();int at=path[path.length-1];
            goal.setText("Reach the centre · "+cellName(at));
            maze.setContentDescription("Concentric maze. Current "+cellName(at)+". "+(path.length-1)+" steps. Open-neighbour buttons and optional map guide below.");
            guideToggle.setText(showMazeGuide?"Hide maze guide":"Show maze guide: 61 cells");
            if(showMazeGuide){
                guideRows.addView(label("Maze guide · ring 1 is outermost, sector 1 is at 12 o’clock, sectors increase clockwise.",16));
                int[][] passages=b.lines();
                for(int cell=0;cell<passages.length;cell++){
                    StringBuilder description=new StringBuilder(cellName(cell));
                    if(cell==at)description.append(", current position");
                    else if(ExtraPracticeBoard.contains(path,cell))description.append(", on your trail");
                    description.append(". Open passages to ");
                    for(int i=0;i<passages[cell].length;i++){
                        if(i>0)description.append("; ");description.append(cellName(passages[cell][i]));
                    }
                    TextView row=label(description.append('.').toString(),16);row.setFocusable(true);row.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);guideRows.addView(row);
                }
                guideRows.sendAccessibilityEvent(AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED);
            }
            for(int cell:b.legal()){
                Button choose=button(path.length>1&&path[path.length-2]==cell?"Back to "+cellName(cell):cellName(cell),()->move(cell));
                choose.setEnabled(!busy);choices.addView(choose);
            }
            choices.sendAccessibilityEvent(AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED);
        }else{
            goal.setText("Collect "+b.target+" seeds · "+b.collected+" collected · "+b.remaining+" turns left");
            int[] seeds=b.pits();pitBoard.addView(label("Opponent · sow right to left (1 → 6)",16));addPits(seeds,6,false);pitBoard.addView(label("Your pits · sow left to right (1 → 6)",16));addPits(seeds,0,true);
        }
    }
    private void addPits(int[] seeds,int offset,boolean own){
        LinearLayout row=new LinearLayout(this);pitBoard.addView(row);
        for(int i=0;i<6;i++){
            int pit=offset+(own?i:5-i),ordinal=pit-offset+1;
            Button b=button("Pit "+ordinal+"\n"+seeds[pit],()->move(pit));
            b.setContentDescription((own?"Your":"Opponent")+" pit "+ordinal+", "+seeds[pit]+" seeds");
            b.setEnabled(own&&!busy&&visible.canPlay(pit));row.addView(b,new LinearLayout.LayoutParams(dp(56),dp(56)));
        }
    }
    private final class MazeView extends View{
        private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
        MazeView(){super(RegionalPracticeActivity.this);setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);setFocusable(true);}
        @Override protected void onMeasure(int w,int h){int size=MeasureSpec.getSize(w);if(size<=0)size=dp(280);size=Math.min(size,dp(560));setMeasuredDimension(size,size);}
        float radius(){return Math.max(1,Math.min(getWidth(),getHeight())/2f-dp(20));}
        float x(int cell){return cell==60?getWidth()/2f:getWidth()/2f+(float)Math.sin((cell%12)*Math.PI/6)*radius()*(5-cell/12)/5f;}
        float y(int cell){return cell==60?getHeight()/2f:getHeight()/2f-(float)Math.cos((cell%12)*Math.PI/6)*radius()*(5-cell/12)/5f;}
        @Override protected void onDraw(Canvas c){
            super.onDraw(c);if(visible==null||visible.session==null||!isMaze())return;ExtraPracticeBoard b=visible.session.board;int[] path=b.player();int at=path[path.length-1];int[][] open=b.lines();
            paint.setStrokeWidth(dp(3));paint.setColor(0xff9a7c52);paint.setStyle(Paint.Style.STROKE);
            for(int i=0;i<open.length;i++)for(int j:open[i])if(i<j)c.drawLine(x(i),y(i),x(j),y(j),paint);
            paint.setColor(0xff2f996a);paint.setStrokeWidth(dp(5));
            for(int i=1;i<path.length;i++)c.drawLine(x(path[i-1]),y(path[i-1]),x(path[i]),y(path[i]),paint);
            paint.setStyle(Paint.Style.FILL);
            for(int i=0;i<61;i++){boolean legal=ExtraPracticeBoard.contains(b.legal(),i);paint.setColor(i==at?0xffd7ad44:i==60?0xffa84d36:legal?0xff2f996a:0xffb9a27c);c.drawCircle(x(i),y(i),i==at?dp(7):legal?dp(5):dp(3),paint);}
        }
        @Override public boolean onTouchEvent(MotionEvent event){
            if(event.getAction()==MotionEvent.ACTION_DOWN)return true;
            if(event.getAction()!=MotionEvent.ACTION_UP||busy||visible==null||visible.session==null)return true;
            int best=-1;double dist=Double.MAX_VALUE;
            for(int i:visible.session.board.legal()){double d=Math.hypot(event.getX()-x(i),event.getY()-y(i));if(d<dist){dist=d;best=i;}}
            if(best>=0&&dist<=dp(15)){performClick();move(best);}return true;
        }
        @Override public boolean performClick(){super.performClick();return true;}
    }
}
