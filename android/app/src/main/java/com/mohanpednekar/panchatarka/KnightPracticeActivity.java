package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.GridLayout;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Internal local Turagapada screen, reached from the normal practice menu.
 * Physical Android layout, accessibility and relaunch proof remain pending. */
public final class KnightPracticeActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private KnightPracticeCoordinator coordinator;
    private KnightPracticeCoordinator.ViewState visible;
    private Button[] cells=new Button[0],numbers=new Button[0];
    private Button beginner,easy,medium,hard,clear,undo,reload;
    private GridLayout board,keypad;
    private TextView status,progress,scrollHint,selection;
    private HorizontalScrollView boardScroll;
    private boolean busy;
    private int selected=-1,boardSize;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(16),dp(20),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क",24));
        page.addView(label("Turagapada · तुरगपद",20));
        page.addView(label("Use every number once. Consecutive numbers must be a knight’s move apart: two squares in one direction and one across.",16));
        LinearLayout levels=new LinearLayout(this);
        beginner=button("Beginner",()->propose("beginner"));easy=button("Easy",()->propose("easy"));
        levels.addView(beginner,new LinearLayout.LayoutParams(0,-2,1f));
        levels.addView(easy,new LinearLayout.LayoutParams(0,-2,1f));page.addView(levels);
        LinearLayout higherLevels=new LinearLayout(this);
        medium=button("Medium",()->propose("medium"));hard=button("Hard",()->propose("hard"));
        higherLevels.addView(medium,new LinearLayout.LayoutParams(0,-2,1f));
        higherLevels.addView(hard,new LinearLayout.LayoutParams(0,-2,1f));page.addView(higherLevels);
        progress=label("",18);page.addView(progress);
        status=label("Restoring saved practice…",16);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        page.addView(status);reload=button("Reload saved practice",this::restore);page.addView(reload);
        scrollHint=label("Scroll the board sideways if needed to reach every square.",14);page.addView(scrollHint);
        boardScroll=new HorizontalScrollView(this);boardScroll.setFillViewport(false);
        board=new GridLayout(this);boardScroll.addView(board,new android.widget.FrameLayout.LayoutParams(-2,-2));
        page.addView(boardScroll,new LinearLayout.LayoutParams(-1,-2));
        selection=label("",16);selection.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        page.addView(selection);
        keypad=new GridLayout(this);page.addView(keypad,new LinearLayout.LayoutParams(-1,-2));
        LinearLayout edits=new LinearLayout(this);
        clear=button("Clear selected cell",()->edit(null));
        undo=button("Undo",this::undo);
        edits.addView(clear,new LinearLayout.LayoutParams(0,-2,1f));
        edits.addView(undo,new LinearLayout.LayoutParams(0,-2,1f));page.addView(edits);
        page.addView(button("Return to Sarvatobhadra",this::finish));
        ExtraPracticeWire wire=new ExtraPracticeWire();
        coordinator=new KnightPracticeCoordinator(wire,ExtraPracticeAtomicFile.openPrivate(
            getNoBackupFilesDir(),ExtraPracticeWire.Family.KNIGHT,wire));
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
    private void addGridButton(GridLayout grid,Button b,int index,int columns,boolean fixedWidth) {
        GridLayout.LayoutParams p=new GridLayout.LayoutParams(
            GridLayout.spec(index/columns,1,GridLayout.FILL),fixedWidth?GridLayout.spec(index%columns,1):
                GridLayout.spec(index%columns,1,1f));
        p.width=fixedWidth?dp(52):0;p.height=GridLayout.LayoutParams.WRAP_CONTENT;
        p.setMargins(dp(2),dp(2),dp(2),dp(2));
        b.setMinHeight(dp(56));b.setPadding(dp(2),dp(4),dp(2),dp(4));b.setTextSize(14);grid.addView(b,p);
    }
    private void ensureGeometry(int size) {
        if(boardSize==size) return;
        boardSize=size;selected=-1;board.removeAllViews();keypad.removeAllViews();
        board.setColumnCount(size);board.setRowCount(size);
        // Fixed board widths keep all cells touchable even on a 320dp display.
        // The separate four-column keypad fits a compact viewport.
        keypad.setColumnCount(4);keypad.setRowCount((size*size+3)/4);
        cells=new Button[size*size];numbers=new Button[size*size];
        for(int i=0;i<cells.length;i++) {
            final int index=i;
            cells[i]=button("·",()->select(index));addGridButton(board,cells[i],i,size,true);
            numbers[i]=button("",()->enter(index));addGridButton(keypad,numbers[i],i,4,false);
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
    private void undo() {
        if(busy||visible==null||!visible.canUndo()) return;
        run("Undoing…",false,coordinator::undo);
    }
    private void restore() {
        if(busy) return;
        selected=-1;visible=null;run("Restoring saved practice…",true,coordinator::reload);
    }
    private void propose(String difficulty) {
        if(busy||visible==null||!visible.canStart()) return;
        if(!visible.needsReplacementConfirmation()) { start(difficulty,false);return; }
        boolean malformed=visible.status==KnightPracticeCoordinator.Status.MALFORMED;
        new AlertDialog.Builder(this).setTitle(malformed?"Replace damaged practice?":"Start a new puzzle?")
            .setMessage(malformed
                ?"The saved local practice cannot be read. Replace it only after a new puzzle is validated and saved."
                :"Your current local Turagapada practice will be replaced only after a new puzzle is validated and saved.")
            .setNegativeButton("Keep current",null)
            .setPositiveButton(malformed?"Replace practice":"Start new",(d,w)->start(difficulty,true)).show();
    }
    private void start(String difficulty,boolean confirmed) {
        if(busy||visible==null||!visible.canStart()) return;
        String seed=Long.toUnsignedString(random.nextLong());
        run("Preparing your puzzle…",true,()->coordinator.startNew(difficulty,seed,confirmed));
    }
    private interface Work { KnightPracticeCoordinator.ViewState execute() throws Exception; }
    private void run(String message,boolean resetSelection,Work work) {
        busy=true;status.setText(message);render();
        ENGINE.execute(()->{
            KnightPracticeCoordinator.ViewState result;boolean failed=false;
            try { result=work.execute(); }
            catch(Exception|LinkageError unavailable) { failed=true;result=coordinator.snapshot(); }
            final KnightPracticeCoordinator.ViewState next=result;final boolean problem=failed;
            runOnUiThread(()->{
                if(isDestroyed()||isFinishing()) return;
                visible=next;busy=false;
                if(resetSelection||!visible.canEdit(selected)) selected=-1;
                status.setText(problem?(visible.status==KnightPracticeCoordinator.Status.NEEDS_RELOAD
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
        beginner.setEnabled(enabled);easy.setEnabled(enabled);medium.setEnabled(enabled);hard.setEnabled(enabled);
        boolean hasBoard=visible!=null&&visible.session!=null;
        reload.setVisibility(visible==null||visible.status!=KnightPracticeCoordinator.Status.PLAYABLE?View.VISIBLE:View.GONE);
        reload.setEnabled(!busy);
        boardScroll.setVisibility(hasBoard?View.VISIBLE:View.GONE);keypad.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        scrollHint.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        progress.setVisibility(hasBoard?View.VISIBLE:View.GONE);selection.setVisibility(hasBoard?View.VISIBLE:View.GONE);clear.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        undo.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        if(!hasBoard) return;
        ExtraPracticeSession session=visible.session;ensureGeometry(session.board.size);
        progress.setText(visible.filled()+" / "+(boardSize*boardSize)+" filled · "+bandLabel(session.board.band));
        int[] unused=visible.unused();
        selection.setText(session.board.solved()?"Puzzle complete":(selected<0?"Select a square above":
            "Selected: row "+(selected/boardSize+1)+", column "+(selected%boardSize+1))+
            " · Dots mark numbers already on the board.");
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
            boolean used=!ExtraPracticeBoard.contains(unused,symbols[i]);
            numbers[i].setText(Integer.toString(symbols[i])+(used?" ·":""));
            numbers[i].setContentDescription("Enter "+symbols[i]+(used?", already on board":", not yet used"));
            numbers[i].setEnabled(enabled&&visible.canEdit(selected));
        }
        clear.setEnabled(enabled&&visible.canEdit(selected));undo.setEnabled(!busy&&visible.canUndo());
    }
    private String bandLabel(String band) {
        switch(band) {
            case "beginner":return "Beginner";
            case "easy":return "Easy";
            case "medium":return "Medium";
            case "hard":return "Hard";
            default:throw new IllegalStateException("Unexpected accepted difficulty");
        }
    }
}
