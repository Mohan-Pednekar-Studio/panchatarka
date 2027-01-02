package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.res.ColorStateList;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Internal Pallanguzhi-inspired tactical practice, reached via ordinary player navigation.
 * The V2 engine owns relay, capture, opponent response and outcome.
 */
public final class RelayPracticeActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private TacticalPracticeCoordinator coordinator;
    private TacticalPracticeCoordinator.ViewState visible;
    private final Button[] playerPits=new Button[7];
    private final TextView[] opponentPits=new TextView[7];
    private final java.util.ArrayList<Button> extraLevels=new java.util.ArrayList<>();
    private Button beginner,easy,reload,choose,undo;
    private HorizontalScrollView boardScroll;
    private TextView status,progress,held,scrollHint;
    private boolean busy;
    private static final int WOOD=0xff674320, GOLD=0xfff2d18d, DARK=0xff24170e;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(16),dp(20),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क",24));
        page.addView(label("Pallanguzhi · பல்லாங்குழி",20));
        page.addView(label("Collect the additional seed target in one or two turns.",16));
        page.addView(button("How to play",this::showRules));
        LinearLayout levels=new LinearLayout(this);
        beginner=button("Beginner",()->propose("beginner"));easy=button("Easy",()->propose("easy"));
        levels.addView(beginner,new LinearLayout.LayoutParams(0,-2,1f));
        levels.addView(easy,new LinearLayout.LayoutParams(0,-2,1f));page.addView(levels);
        for(String band:ProductPracticeBands.bands("relay"))if(!"beginner".equals(band)&&!"easy".equals(band)){
            Button level=button(ProductPracticeBands.title(band),()->propose(band));
            extraLevels.add(level);page.addView(level);
        }
        status=label("Restoring saved practice…",16);
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);page.addView(status);
        reload=button("Reload saved practice",this::restore);page.addView(reload);
        progress=label("",20);page.addView(progress);held=label("",16);page.addView(held);
        scrollHint=label("Scroll sideways to see all seven pits in each row.",14);page.addView(scrollHint);
        boardScroll=new HorizontalScrollView(this);boardScroll.setFillViewport(false);
        LinearLayout woodenBoard=new LinearLayout(this);woodenBoard.setOrientation(LinearLayout.VERTICAL);
        woodenBoard.setPadding(dp(8),dp(8),dp(8),dp(8));
        woodenBoard.setBackground(cupBackground(WOOD,GOLD,16));
        TextView opponentLabel=label("Opponent",16);opponentLabel.setTextColor(GOLD);woodenBoard.addView(opponentLabel);
        LinearLayout opponentRow=new LinearLayout(this);opponentRow.setOrientation(LinearLayout.HORIZONTAL);
        for(int i=0;i<7;i++) {
            opponentPits[i]=label("",16);
            opponentPits[i].setGravity(Gravity.CENTER);opponentPits[i].setTextColor(GOLD);opponentPits[i].setMinHeight(dp(64));
            opponentPits[i].setBackground(cupBackground(DARK,0xffb18a55,24));
            opponentRow.addView(opponentPits[i],pitLayout());
        }
        woodenBoard.addView(opponentRow);
        TextView playerLabel=label("Your pits",16);playerLabel.setTextColor(GOLD);woodenBoard.addView(playerLabel);
        LinearLayout playerRow=new LinearLayout(this);playerRow.setOrientation(LinearLayout.HORIZONTAL);
        for(int i=0;i<7;i++) {
            final int pit=i;playerPits[i]=button("",()->play(pit));
            playerPits[i].setPadding(dp(2),dp(4),dp(2),dp(4));
            playerPits[i].setTextSize(15);
            playerPits[i].setBackground(cupBackground(DARK,GOLD,24));
            playerRow.addView(playerPits[i],pitLayout());
        }
        woodenBoard.addView(playerRow);
        boardScroll.addView(woodenBoard,new android.widget.FrameLayout.LayoutParams(-2,-2));
        page.addView(boardScroll,new LinearLayout.LayoutParams(-1,-2));
        choose=button("Choose pit",this::choosePit);page.addView(choose);
        undo=button("Undo",this::undo);page.addView(undo);
        page.addView(button("Return to Sarvatobhadra",this::finish));
        ExtraPracticeWire wire=new ExtraPracticeWire();
        coordinator=new TacticalPracticeCoordinator(ExtraPracticeWire.Family.RELAY,wire,
            ExtraPracticeAtomicFile.openPrivate(getNoBackupFilesDir(),ExtraPracticeWire.Family.RELAY,wire));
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
    private LinearLayout.LayoutParams pitLayout() {
        // The board maintains large, consistent hit targets at compact widths;
        // a single scroll moves both rows without disrupting their alignment.
        LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(dp(56),-2);
        p.setMargins(dp(3),dp(3),dp(3),dp(3));return p;
    }
    private GradientDrawable cupBackground(int fill,int border,int radius) {
        GradientDrawable shape=new GradientDrawable();shape.setColor(fill);
        shape.setCornerRadius(dp(radius));shape.setStroke(dp(2),border);return shape;
    }
    private void showRules() {
        new AlertDialog.Builder(this).setTitle("How to play")
            .setMessage("Choose a nonempty pit in your row. Drop each seed into the next pit along the ring, continuing on the opposite row. After the last seed, lift the seeds in the following pit and relay again. If that pit is empty, collect the seeds in the pit after it and end your turn.\n\nThis modern tactical practice starts late in a round. Collect the additional target within the allowed turns. The opponent makes a legal response that makes your next capture as difficult as possible. Regional capture or refill variations are not part of this practice.")
            .setPositiveButton("Done",null).show();
    }
    private void choosePit() {
        if(busy||visible==null||visible.session==null||!visible.session.board.playing()) return;
        int[] legal=visible.session.board.legal(),pits=visible.session.board.pits();
        String[] choices=new String[legal.length];
        for(int i=0;i<legal.length;i++) choices[i]="Pit "+(legal[i]+1)+", "+pits[legal[i]]+" seeds";
        new AlertDialog.Builder(this).setTitle("Choose a pit to sow")
            .setItems(choices,(dialog,index)->play(legal[index])).setNegativeButton("Cancel",null).show();
    }
    private void play(int pit) {
        if(busy||visible==null||!visible.canPlay(pit)) return;
        run("Sowing…",()->coordinator.play(pit));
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
                :"Your current local Pallanguzhi practice will be replaced only after a new puzzle is validated and saved.")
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
                if(visible.session.board.solved()) return "Solved! You collected the target.";
                if(!visible.session.board.playing()) return "Target not reached. Undo to try another pit.";
                return "Tap a pit marked Sow in your row, or use Choose pit.";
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
        held.setVisibility(hasBoard?View.VISIBLE:View.GONE);scrollHint.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        choose.setVisibility(hasBoard?View.VISIBLE:View.GONE);undo.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        if(!hasBoard) return;
        ExtraPracticeBoard board=visible.session.board;
        int[] pits=board.pits(),captured=board.held();
        progress.setText(board.collected+" / "+board.target+" additional seeds · "+
            board.remaining+" turn"+(board.remaining==1?"":"s")+" left · "+ProductPracticeBands.title(board.band));
        held.setText("You: "+captured[0]+" captured · Opponent: "+captured[1]+" captured");
        for(int i=0;i<7;i++) {
            int opponentIndex=13-i;
            opponentPits[i].setText("Pit "+(i+1)+"\n"+pits[opponentIndex]);
            opponentPits[i].setContentDescription("Opponent pit "+(i+1)+", "+pits[opponentIndex]+" seeds");
            boolean available=visible.canPlay(i);
            playerPits[i].setText("Pit "+(i+1)+"\n"+pits[i]+(available?"\nSow":""));
            playerPits[i].setContentDescription("Your pit "+(i+1)+", "+pits[i]+" seeds, "+(enabled&&available?"sow available":"unavailable"));
            playerPits[i].setEnabled(enabled&&available);
            playerPits[i].setBackground(enabled&&available
                ?new RippleDrawable(ColorStateList.valueOf(0x5524170e),cupBackground(GOLD,DARK,24),null)
                :cupBackground(DARK,GOLD,24));
            playerPits[i].setTextColor(enabled&&available?DARK:GOLD);
        }
        choose.setEnabled(enabled&&board.playing()&&board.legal().length>0);
        undo.setEnabled(!busy&&visible.canUndo());
    }
}
