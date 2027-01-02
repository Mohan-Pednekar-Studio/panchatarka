package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Internal local Bhadra Ganita screen, reached from the normal practice menu.
 * Physical Android layout, accessibility and relaunch proof remain pending. */
public final class MagicPracticeActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private MagicPracticeCoordinator coordinator;
    private MagicPracticeCoordinator.ViewState visible;
    private Button[] cells=new Button[0],numbers=new Button[0];
    private final java.util.ArrayList<Button> extraLevels=new java.util.ArrayList<>();
    private Button beginner,easy,clear,reload;
    private GridLayout board,keypad;
    private TextView status,target;
    private boolean busy;
    private int selected=-1,boardSize;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(16),dp(20),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क",24));
        page.addView(label("Bhadra Ganita · भद्रगणित",20));
        page.addView(label("Use each number once. Every row, column and both diagonals must add up to the target.",16));
        LinearLayout levels=new LinearLayout(this);
        beginner=button("Beginner",()->propose("beginner"));easy=button("Easy",()->propose("easy"));
        levels.addView(beginner,new LinearLayout.LayoutParams(0,-2,1f));
        levels.addView(easy,new LinearLayout.LayoutParams(0,-2,1f));page.addView(levels);
        for(String band:ProductPracticeBands.bands("magic"))if(!"beginner".equals(band)&&!"easy".equals(band)){
            Button level=button(ProductPracticeBands.title(band),()->propose(band));
            extraLevels.add(level);page.addView(level);
        }
        target=label("",18);page.addView(target);
        status=label("Restoring saved practice…",16);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        page.addView(status);reload=button("Reload saved practice",this::restore);page.addView(reload);
        board=new GridLayout(this);page.addView(board,new LinearLayout.LayoutParams(-1,-2));
        keypad=new GridLayout(this);page.addView(keypad,new LinearLayout.LayoutParams(-1,-2));
        clear=button("Clear selected cell",()->edit(null));page.addView(clear);
        page.addView(button("Return to Sarvatobhadra",this::finish));
        ExtraPracticeWire wire=new ExtraPracticeWire();
        coordinator=new MagicPracticeCoordinator(wire,ExtraPracticeAtomicFile.openPrivate(
            getNoBackupFilesDir(),ExtraPracticeWire.Family.MAGIC,wire));
        restore();
    }
    private int dp(int n) { return Math.round(n*getResources().getDisplayMetrics().density); }
    private TextView label(String value,int size) {
        TextView view=new TextView(this);view.setText(value);view.setTextSize(size);
        view.setPadding(0,dp(5),0,dp(5));return view;
    }
    private Button button(String text,Runnable action) {
        Button b=new Button(this);b.setText(text);b.setAllCaps(false);b.setGravity(Gravity.CENTER);
        b.setMinHeight(dp(48));b.setMinWidth(0);b.setMinimumWidth(0);
        b.setOnClickListener(v->action.run());return b;
    }
    private void addGridButton(GridLayout grid,Button b,int index) {
        GridLayout.LayoutParams p=new GridLayout.LayoutParams(
            GridLayout.spec(index/boardSize,1,GridLayout.FILL),GridLayout.spec(index%boardSize,1,1f));
        p.width=0;p.height=GridLayout.LayoutParams.WRAP_CONTENT;p.setMargins(dp(2),dp(2),dp(2),dp(2));
        b.setMinHeight(dp(56));b.setPadding(dp(2),dp(4),dp(2),dp(4));b.setTextSize(14);grid.addView(b,p);
    }
    private void ensureGeometry(int size) {
        if(boardSize==size) return;
        // Rebuild only for genuine accepted geometry changes, not each edit.
        boardSize=size;selected=-1;board.removeAllViews();keypad.removeAllViews();
        board.setColumnCount(size);board.setRowCount(size);keypad.setColumnCount(size);keypad.setRowCount(size);
        cells=new Button[size*size];numbers=new Button[size*size];
        for(int i=0;i<cells.length;i++) {
            final int index=i;
            cells[i]=button("·",()->select(index));addGridButton(board,cells[i],i);
            numbers[i]=button("",()->enter(index));addGridButton(keypad,numbers[i],i);
        }
    }
    private void select(int index) {
        if(!busy&&visible!=null&&visible.canEdit(index)) { selected=index;render(); }
    }
    private void enter(int index) {
        if(!busy&&visible!=null&&visible.session!=null&&index>=0&&index<numbers.length)
            edit(visible.session.board.symbols()[index]);
    }
    private void edit(Integer value) {
        if(busy||visible==null||!visible.canEdit(selected)) return;
        final int cell=selected;run("Checking…",false,()->coordinator.edit(cell,value));
    }
    private void restore() {
        if(busy) return;
        selected=-1;visible=null;run("Restoring saved practice…",true,coordinator::reload);
    }
    private void propose(String difficulty) {
        if(busy||visible==null||!visible.canStart()) return;
        if(!visible.needsReplacementConfirmation()) { start(difficulty,false);return; }
        boolean malformed=visible.status==MagicPracticeCoordinator.Status.MALFORMED;
        new AlertDialog.Builder(this).setTitle(malformed?"Replace damaged practice?":"Start a new puzzle?")
            .setMessage(malformed
                ?"The saved local practice cannot be read. Replace it only after a new puzzle is validated and saved."
                :"Your current local Bhadra Ganita practice will be replaced only after a new puzzle is validated and saved.")
            .setNegativeButton("Keep current",null)
            .setPositiveButton(malformed?"Replace practice":"Start new",(d,w)->start(difficulty,true)).show();
    }
    private void start(String difficulty,boolean confirmed) {
        if(busy||visible==null||!visible.canStart()) return;
        String seed=Long.toUnsignedString(random.nextLong());
        run("Preparing your puzzle…",true,()->coordinator.startNew(difficulty,seed,confirmed));
    }
    private interface Work { MagicPracticeCoordinator.ViewState execute() throws Exception; }
    private void run(String message,boolean resetSelection,Work work) {
        busy=true;status.setText(message);render();
        ENGINE.execute(()->{
            MagicPracticeCoordinator.ViewState result;boolean failed=false;
            try { result=work.execute(); }
            catch(Exception|LinkageError unavailable) { failed=true;result=coordinator.snapshot(); }
            final MagicPracticeCoordinator.ViewState next=result;final boolean problem=failed;
            runOnUiThread(()->{
                if(isDestroyed()||isFinishing()) return;
                visible=next;busy=false;
                if(resetSelection||!visible.canEdit(selected)) selected=-1;
                status.setText(problem?(visible.status==MagicPracticeCoordinator.Status.NEEDS_RELOAD
                    ?"Saved practice unavailable or uncertain. Reload before editing."
                    :"Could not complete that action. Your saved practice is unchanged.") : summary());
                render();
            });
        });
    }
    private String summary() {
        switch(visible.status) {
            case MISSING: return "Choose a difficulty to start.";
            case MALFORMED: return "Saved practice is damaged. Choose a difficulty to replace it, or reload.";
            case NEEDS_RELOAD: return "Reload saved practice before editing.";
            case PLAYABLE: return visible.session.board.solved()?"Solved!":
                (visible.session.board.conflicts().length>0?"Check the marked cells. ":"")+"Select an editable cell, then a number.";
            default:return "";
        }
    }
    private void render() {
        boolean enabled=!busy&&visible!=null&&visible.canStart();
        beginner.setEnabled(enabled);easy.setEnabled(enabled);
        for(Button level:extraLevels)level.setEnabled(enabled);
        boolean hasBoard=visible!=null&&visible.session!=null;
        reload.setVisibility(visible==null||visible.status!=MagicPracticeCoordinator.Status.PLAYABLE?View.VISIBLE:View.GONE);
        reload.setEnabled(!busy);
        board.setVisibility(hasBoard?View.VISIBLE:View.GONE);keypad.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        target.setVisibility(hasBoard?View.VISIBLE:View.GONE);clear.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        if(!hasBoard) return;
        ExtraPracticeSession session=visible.session;ensureGeometry(session.board.size);
        target.setText("Target: "+session.board.target+" · "+ProductPracticeBands.title(session.board.band));
        Integer[] givens=session.board.givens(),entries=session.entries();
        int[] conflicts=session.board.conflicts(),symbols=session.board.symbols();
        for(int i=0;i<cells.length;i++) {
            boolean given=givens[i]!=null,conflict=ExtraPracticeBoard.contains(conflicts,i),chosen=selected==i;
            String value=entries[i]==null?"·":entries[i].toString();
            cells[i].setText((chosen?"["+value+"]":value)+(conflict?" !":"")+(given?"\nClue":""));
            cells[i].setSelected(chosen);cells[i].setEnabled(enabled&&visible.canEdit(i));
            cells[i].setTextColor(conflict?0xffb00020:0xff202020);
            cells[i].setContentDescription("Row "+(i/boardSize+1)+", column "+(i%boardSize+1)+", "+
                (entries[i]==null?"blank":value)+(given?", locked clue":"")+
                (conflict?", conflict":"")+(chosen?", selected":""));
            numbers[i].setText(Integer.toString(symbols[i]));numbers[i].setContentDescription("Enter "+symbols[i]);
            numbers[i].setEnabled(enabled&&visible.canEdit(selected));
        }
        clear.setEnabled(enabled&&visible.canEdit(selected));
    }
}
