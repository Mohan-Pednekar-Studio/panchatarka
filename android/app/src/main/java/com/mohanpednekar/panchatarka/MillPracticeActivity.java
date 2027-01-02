package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.res.ColorStateList;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.HorizontalScrollView;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Internal Navakankari placement practice, reached via ordinary player navigation.
 * The V2 engine owns topology, legal placement, opponent response and outcome.
 */
public final class MillPracticeActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private TacticalPracticeCoordinator coordinator;
    private TacticalPracticeCoordinator.ViewState visible;
    private final Button[] points=new Button[MillBoardGeometry.POINTS];
    private final java.util.ArrayList<Button> extraLevels=new java.util.ArrayList<>();
    private Button beginner,easy,reload,choose,undo;
    private HorizontalScrollView boardScroll;
    private TextView status,progress,legend,scrollHint;
    private MillLines lines;
    private boolean busy;
    private static final int WOOD=0xffe8d4ad, INK=0xff49351e, GREEN=0xff315d43,
        CLAY=0xffad4b2f, GOLD=0xfff6dd94, WHITE=0xffffffff;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(16),dp(20),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क",24));
        page.addView(label("Navakankari · ಸಾಲು ಮನೆ ಆಟ",20));
        page.addView(label("Form three stones in one connected line within one or two placements.",16));
        page.addView(button("How to play",this::showRules));
        LinearLayout levels=new LinearLayout(this);
        beginner=button("Beginner",()->propose("beginner"));easy=button("Easy",()->propose("easy"));
        levels.addView(beginner,new LinearLayout.LayoutParams(0,-2,1f));
        levels.addView(easy,new LinearLayout.LayoutParams(0,-2,1f));page.addView(levels);
        for(String band:ProductPracticeBands.bands("mill"))if(!"beginner".equals(band)&&!"easy".equals(band)){
            Button level=button(ProductPracticeBands.title(band),()->propose(band));
            extraLevels.add(level);page.addView(level);
        }
        status=label("Restoring saved practice…",16);
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);page.addView(status);
        reload=button("Reload saved practice",this::restore);page.addView(reload);
        progress=label("",20);page.addView(progress);
        legend=label("○ Your stone   ◆ Opponent   + Available placement",16);page.addView(legend);
        scrollHint=label("Scroll sideways to see the whole board if needed, or use Select intersection.",14);page.addView(scrollHint);
        boardScroll=new HorizontalScrollView(this);boardScroll.setFillViewport(true);
        FrameLayout holder=new FrameLayout(this);
        int boardSize=dp(MillBoardGeometry.BOARD_DP),targetSize=dp(MillBoardGeometry.TARGET_DP);
        holder.setMinimumWidth(boardSize);
        FrameLayout board=new FrameLayout(this);
        board.setBackground(cupBackground(WOOD,INK,16));board.setClipToPadding(false);
        board.setLayoutDirection(View.LAYOUT_DIRECTION_LTR);
        FrameLayout.LayoutParams centered=new FrameLayout.LayoutParams(boardSize,boardSize,Gravity.TOP|Gravity.CENTER_HORIZONTAL);
        holder.addView(board,centered);
        lines=new MillLines();
        lines.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        board.addView(lines,new FrameLayout.LayoutParams(boardSize,boardSize));
        for(int i=0;i<points.length;i++) {
            final int point=i;
            points[i]=button("·",()->play(point));
            points[i].setMinHeight(0);points[i].setMinimumHeight(0);
            points[i].setPadding(0,0,0,0);points[i].setTextSize(20);
            FrameLayout.LayoutParams p=new FrameLayout.LayoutParams(targetSize,targetSize,Gravity.TOP|Gravity.LEFT);
            p.leftMargin=dp(MillBoardGeometry.x(i))-targetSize/2;
            p.topMargin=dp(MillBoardGeometry.y(i))-targetSize/2;
            board.addView(points[i],p);
        }
        boardScroll.addView(holder,new FrameLayout.LayoutParams(-2,-2));
        page.addView(boardScroll,new LinearLayout.LayoutParams(-1,-2));
        choose=button("Select intersection",this::choosePoint);page.addView(choose);
        undo=button("Undo",this::undo);page.addView(undo);
        page.addView(button("Return to Sarvatobhadra",this::finish));
        ExtraPracticeWire wire=new ExtraPracticeWire();
        coordinator=new TacticalPracticeCoordinator(ExtraPracticeWire.Family.MILL,wire,
            ExtraPracticeAtomicFile.openPrivate(getNoBackupFilesDir(),ExtraPracticeWire.Family.MILL,wire));
        restore();
    }
    private int dp(int n) { return Math.round(n*getResources().getDisplayMetrics().density); }
    private TextView label(String value,int size) {
        TextView v=new TextView(this);v.setText(value);v.setTextSize(size);
        v.setPadding(0,dp(5),0,dp(5));return v;
    }
    private Button button(String title,Runnable action) {
        Button b=new Button(this);b.setText(title);b.setAllCaps(false);b.setGravity(Gravity.CENTER);
        b.setMinHeight(dp(48));b.setMinWidth(0);b.setMinimumWidth(0);b.setOnClickListener(v->action.run());return b;
    }
    private GradientDrawable cupBackground(int fill,int border,int radius) {
        GradientDrawable shape=new GradientDrawable();shape.setColor(fill);
        shape.setCornerRadius(dp(radius));shape.setStroke(dp(2),border);return shape;
    }
    private void showRules() {
        new AlertDialog.Builder(this).setTitle("How to play")
            .setMessage("Place a stone on an empty intersection. Form three stones along a complete marked side of a square or a connecting spoke. Diagonal lines do not count.\n\nThis modern placement practice starts from a reachable position. Form a new mill in one or two placements. After an unsuccessful first placement, the opponent places a stone and may remove one of yours if it forms a mill. A protected stone is removed only when no unprotected stone remains. The game ends at your first new mill, not a complete match.")
            .setPositiveButton("Done",null).show();
    }
    private void choosePoint() {
        if(busy||visible==null||visible.session==null||!visible.session.board.playing()) return;
        int[] legal=visible.session.board.legal();
        String[] choices=new String[legal.length];
        for(int i=0;i<legal.length;i++) choices[i]=MillBoardGeometry.name(legal[i]);
        new AlertDialog.Builder(this).setTitle("Select an intersection")
            .setItems(choices,(dialog,index)->play(legal[index])).setNegativeButton("Cancel",null).show();
    }
    private void play(int point) {
        if(busy||visible==null||!visible.canPlay(point)) return;
        run("Placing stone…",()->coordinator.play(point));
    }
    private void undo() {
        if(busy||visible==null||!visible.canUndo()) return;
        run("Undoing…",coordinator::undo);
    }
    private void restore() {
        if(busy) return;
        visible=null;run("Restoring saved practice…",coordinator::reload);
    }
    private void propose(String band) {
        if(busy||visible==null||!visible.canStart()) return;
        if(!visible.needsReplacementConfirmation()) { start(band,false);return; }
        boolean damaged=visible.status==TacticalPracticeCoordinator.Status.MALFORMED;
        new AlertDialog.Builder(this).setTitle(damaged?"Replace damaged practice?":"Start a new puzzle?")
            .setMessage(damaged?"The saved local practice cannot be read. Replace it only after a new puzzle is validated and saved."
                :"Your current local Navakankari practice will be replaced only after a new puzzle is validated and saved.")
            .setNegativeButton("Keep current",null)
            .setPositiveButton(damaged?"Replace practice":"Start new",(dialog,which)->start(band,true)).show();
    }
    private void start(String band,boolean confirmed) {
        if(busy||visible==null||!visible.canStart()) return;
        String seed=Long.toUnsignedString(random.nextLong());
        run("Preparing your puzzle…",()->coordinator.startNew(band,seed,confirmed));
    }
    private interface Work { TacticalPracticeCoordinator.ViewState execute() throws Exception; }
    private void run(String message,Work work) {
        busy=true;status.setText(message);render();
        ENGINE.execute(()->{
            TacticalPracticeCoordinator.ViewState result;boolean failed=false;
            try { result=work.execute(); }
            catch(Exception|LinkageError unavailable) { failed=true;result=coordinator.snapshot(); }
            final TacticalPracticeCoordinator.ViewState next=result;final boolean problem=failed;
            runOnUiThread(()->{
                if(isDestroyed()||isFinishing()) return;
                visible=next;busy=false;
                status.setText(problem?(visible.status==TacticalPracticeCoordinator.Status.NEEDS_RELOAD
                    ?"Saved practice unavailable or uncertain. Reload before playing."
                    :"Could not complete that action. Your saved practice is unchanged.") : summary());
                render();
            });
        });
    }
    private String summary() {
        switch(visible.status) {
            case MISSING:return "Choose a difficulty to start.";
            case MALFORMED:return "Saved practice is damaged. Choose a difficulty to replace it, or reload.";
            case NEEDS_RELOAD:return "Reload saved practice before playing.";
            case PLAYABLE:
                if(visible.session.board.solved()) return "Solved! You formed a mill.";
                if(!visible.session.board.playing()) return "No mill formed. Undo to try another placement.";
                return "Tap an intersection marked +, or use Select intersection.";
            default:return "";
        }
    }
    private void render() {
        boolean enabled=!busy&&visible!=null&&visible.canStart();
        beginner.setEnabled(enabled);easy.setEnabled(enabled);
        for(Button level:extraLevels)level.setEnabled(enabled);
        reload.setVisibility(visible==null||visible.status!=TacticalPracticeCoordinator.Status.PLAYABLE?View.VISIBLE:View.GONE);
        reload.setEnabled(!busy);
        boolean hasBoard=visible!=null&&visible.session!=null;
        boardScroll.setVisibility(hasBoard?View.VISIBLE:View.GONE);progress.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        legend.setVisibility(hasBoard?View.VISIBLE:View.GONE);scrollHint.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        choose.setVisibility(hasBoard?View.VISIBLE:View.GONE);undo.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        if(!hasBoard) { lines.update(null);return; }
        ExtraPracticeBoard board=visible.session.board;
        progress.setText((board.solved()?"Mill formed":(!board.playing()?"No mill formed":
            board.remaining+" placement"+(board.remaining==1?"":"s")+" left"))+
            " · "+ProductPracticeBands.title(board.band));
        lines.update(board);
        int[] player=board.player(),defender=board.defender(),completed=board.completed();
        for(int i=0;i<points.length;i++) {
            boolean yours=ExtraPracticeBoard.contains(player,i),theirs=ExtraPracticeBoard.contains(defender,i);
            boolean available=enabled&&visible.canPlay(i),winning=ExtraPracticeBoard.contains(completed,i);
            String mark=yours?"○":theirs?"◆":available?"+":"·";
            int fill=yours?GREEN:theirs?CLAY:available?GOLD:WOOD;
            int stroke=winning?GOLD:INK;
            points[i].setText(mark);
            points[i].setContentDescription(MillBoardGeometry.name(i)+", "+
                (yours?"your stone":theirs?"opponent stone":available?"empty, placement available":"empty, unavailable")+
                (winning?", completed mill":""));
            points[i].setEnabled(available);
            points[i].setTextColor(yours||theirs?WHITE:INK);
            // The full button is 48dp. Smaller circular artwork leaves the
            // actual engine lines visible through the space around the stone.
            GradientDrawable stone=cupBackground(fill,stroke,24);
            android.graphics.drawable.InsetDrawable inset=new android.graphics.drawable.InsetDrawable(stone,dp(8));
            points[i].setBackground(available
                ?new RippleDrawable(ColorStateList.valueOf(0x5549351e),inset,null):inset);
        }
        choose.setEnabled(enabled&&board.playing()&&board.legal().length>0);
        undo.setEnabled(!busy&&visible.canUndo());
    }

    /** Render only engine-returned lines; never derive winning rules here. */
    private final class MillLines extends View {
        private final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
        private int[][] topology=new int[0][];
        private int[] completed=new int[0];
        MillLines() { super(MillPracticeActivity.this); }
        void update(ExtraPracticeBoard board) {
            topology=board==null?new int[0][]:board.lines();
            completed=board==null?new int[0]:board.completed();invalidate();
        }
        @Override protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);paint.setStrokeCap(Paint.Cap.ROUND);paint.setStyle(Paint.Style.STROKE);
            paint.setColor(INK);paint.setStrokeWidth(dp(3));
            for(int[] line:topology) drawLine(canvas,line);
            if(completed.length==3) {
                paint.setColor(0xff996200);paint.setStrokeWidth(dp(6));drawLine(canvas,completed);
            }
        }
        private void drawLine(Canvas canvas,int[] line) {
            for(int i=1;i<line.length;i++) canvas.drawLine(dp(MillBoardGeometry.x(line[i-1])),
                dp(MillBoardGeometry.y(line[i-1])),dp(MillBoardGeometry.x(line[i])),
                dp(MillBoardGeometry.y(line[i])),paint);
        }
    }
}
