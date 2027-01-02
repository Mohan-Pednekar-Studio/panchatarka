package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.text.InputType;
import android.text.InputFilter;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Internal local Meru Prastara screen, reached from the normal practice menu.
 * Physical Android layout, accessibility and relaunch proof remain pending. */
public final class PyramidPracticeActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private PyramidPracticeCoordinator coordinator;
    private PyramidPracticeCoordinator.ViewState visible;
    private Button[] cells=new Button[0];
    private Button clear,reload,apply,undo;
    private final java.util.List<Button> levelButtons=new java.util.ArrayList<>();
    private LinearLayout board,keypad;
    private EditText number;
    private TextView status,target;
    private boolean busy;
    private int selected=-1,boardSize;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        LinearLayout page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(16),dp(20),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क",24));
        page.addView(label("Meru Prastara · मेरु प्रस्तार",20));
        page.addView(label("Each stone above the base equals the sum of the two stones beneath it.",16));
        LinearLayout levels=new LinearLayout(this);
        for(String band:ExtraPracticeWire.Family.PYRAMID.bands()){
            Button level=button(ProductPracticeBands.title(band),()->propose(band));
            levelButtons.add(level);levels.addView(level,new LinearLayout.LayoutParams(0,-2,1f));
        }
        page.addView(levels);
        target=label("",18);page.addView(target);
        status=label("Restoring saved practice…",16);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        page.addView(status);reload=button("Reload saved practice",this::restore);page.addView(reload);
        board=new LinearLayout(this);board.setOrientation(LinearLayout.VERTICAL);board.setGravity(Gravity.CENTER_HORIZONTAL);
        page.addView(board,new LinearLayout.LayoutParams(-1,-2));
        keypad=new LinearLayout(this);keypad.setGravity(Gravity.CENTER_VERTICAL);
        number=new EditText(this);number.setSingleLine(true);number.setInputType(InputType.TYPE_CLASS_NUMBER);
        number.setFilters(new InputFilter[]{new InputFilter.LengthFilter(3)});number.setHint("1–144");number.setContentDescription("Number for selected stone");
        number.setImeOptions(android.view.inputmethod.EditorInfo.IME_ACTION_DONE);
        number.setOnEditorActionListener((v,actionId,event)->{
            if(actionId==android.view.inputmethod.EditorInfo.IME_ACTION_DONE||(event!=null&&event.getKeyCode()==android.view.KeyEvent.KEYCODE_ENTER&&event.getAction()==android.view.KeyEvent.ACTION_DOWN)){enter();return true;}
            return false;
        });
        keypad.addView(number,new LinearLayout.LayoutParams(0,-2,1f));apply=button("Place",this::enter);keypad.addView(apply);
        page.addView(keypad,new LinearLayout.LayoutParams(-1,-2));
        undo=button("Undo",()->{if(!busy&&visible!=null&&visible.canUndo())run("Checking…",false,coordinator::undo);});page.addView(undo);
        clear=button("Clear selected cell",()->edit(null));page.addView(clear);
        page.addView(button("Return to Sarvatobhadra",this::finish));
        ExtraPracticeWire wire=new ExtraPracticeWire();
        coordinator=new PyramidPracticeCoordinator(wire,ExtraPracticeAtomicFile.openPrivate(
            getNoBackupFilesDir(),ExtraPracticeWire.Family.PYRAMID,wire));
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
    private void ensureGeometry(int rows) {
        if(boardSize==rows) return;
        boardSize=rows;selected=-1;board.removeAllViews();
        cells=new Button[rows*(rows+1)/2];
        int index=0;
        for(int row=0;row<rows;row++) {
            LinearLayout line=new LinearLayout(this);line.setGravity(Gravity.CENTER);line.setBaselineAligned(false);
            for(int col=0;col<=row;col++) {
                final int cell=index++;
                Button b=button("·",()->select(cell));cells[cell]=b;
                LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(dp(50),LinearLayout.LayoutParams.WRAP_CONTENT);p.setMargins(dp(2),dp(2),dp(2),dp(2));
                b.setMinHeight(dp(52));b.setPadding(dp(1),dp(4),dp(1),dp(4));b.setTextSize(14);line.addView(b,p);
            }
            board.addView(line,new LinearLayout.LayoutParams(-1,-2));
        }
    }
    private void select(int index) {
        if(!busy&&visible!=null&&visible.canEdit(index)) {
            selected=index;
            Integer value=visible.session.entries()[index];
            number.setText(value==null?"":value.toString());render();
        }
    }
    private void enter() {
        if(busy||visible==null||!visible.canEdit(selected)) return;
        try {
            int value=Integer.parseInt(number.getText().toString());
            if(value>=1&&value<=144) { number.setError(null);edit(value);return; }
        } catch(NumberFormatException ignored) {}
        number.setError("Enter a number from 1 to 144");
    }
    private void edit(Integer value) {
        if(busy||visible==null||!visible.canEdit(selected)) return;
        final int cell=selected;if(value==null)number.setText("");run("Checking…",false,()->coordinator.edit(cell,value));
    }
    private void restore() {
        if(busy) return;
        selected=-1;number.setText("");visible=null;run("Restoring saved practice…",true,coordinator::reload);
    }
    private void propose(String difficulty) {
        if(busy||visible==null||!visible.canStart()) return;
        if(!visible.needsReplacementConfirmation()) { start(difficulty,false);return; }
        boolean malformed=visible.status==PyramidPracticeCoordinator.Status.MALFORMED;
        new AlertDialog.Builder(this).setTitle(malformed?"Replace damaged practice?":"Start a new puzzle?")
            .setMessage(malformed
                ?"The saved local practice cannot be read. Replace it only after a new puzzle is validated and saved."
                :"Your current local Meru Prastara practice will be replaced only after a new puzzle is validated and saved.")
            .setNegativeButton("Keep current",null)
            .setPositiveButton(malformed?"Replace practice":"Start new",(d,w)->start(difficulty,true)).show();
    }
    private void start(String difficulty,boolean confirmed) {
        if(busy||visible==null||!visible.canStart()) return;
        String seed=Long.toUnsignedString(random.nextLong());
        run("Preparing your puzzle…",true,()->coordinator.startNew(difficulty,seed,confirmed));
    }
    private interface Work { PyramidPracticeCoordinator.ViewState execute() throws Exception; }
    private void run(String message,boolean resetSelection,Work work) {
        busy=true;status.setText(message);render();
        ENGINE.execute(()->{
            PyramidPracticeCoordinator.ViewState result;boolean failed=false;
            try { result=work.execute(); }
            catch(Exception|LinkageError unavailable) { failed=true;result=coordinator.snapshot(); }
            final PyramidPracticeCoordinator.ViewState next=result;final boolean problem=failed;
            runOnUiThread(()->{
                if(isDestroyed()||isFinishing()) return;
                visible=next;busy=false;
                if(resetSelection||!visible.canEdit(selected)) {selected=-1;number.setText("");}
                else {Integer committed=visible.session.entries()[selected];number.setText(committed==null?"":committed.toString());}
                status.setText(problem?(visible.status==PyramidPracticeCoordinator.Status.NEEDS_RELOAD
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
                (visible.session.board.conflicts().length>0?"Check the marked cells. ":"")+"Select a stone, then enter a number.";
            default:return "";
        }
    }
    private void render() {
        boolean enabled=!busy&&visible!=null&&visible.canStart();
        for(Button level:levelButtons)level.setEnabled(enabled);
        boolean hasBoard=visible!=null&&visible.session!=null;
        reload.setVisibility(visible==null||visible.status!=PyramidPracticeCoordinator.Status.PLAYABLE?View.VISIBLE:View.GONE);
        reload.setEnabled(!busy);
        board.setVisibility(hasBoard?View.VISIBLE:View.GONE);keypad.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        target.setVisibility(hasBoard?View.VISIBLE:View.GONE);clear.setVisibility(hasBoard?View.VISIBLE:View.GONE);undo.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        if(!hasBoard) return;
        ExtraPracticeSession session=visible.session;ensureGeometry(session.board.size);
        target.setText(ProductPracticeBands.title(session.board.band));
        Integer[] givens=session.board.givens(),entries=session.entries();
        int[] conflicts=session.board.conflicts();
        for(int i=0;i<cells.length;i++) {
            boolean given=givens[i]!=null,conflict=ExtraPracticeBoard.contains(conflicts,i),chosen=selected==i;
            String value=entries[i]==null?"·":entries[i].toString();
            cells[i].setText((chosen?"["+value+"]":value)+(conflict?" !":"")+(given?"\nClue":""));
            cells[i].setSelected(chosen);cells[i].setEnabled(enabled&&visible.canEdit(i));
            cells[i].setTextColor(conflict?0xffb00020:0xff202020);
            int row=0;while(i>=(row+1)*(row+2)/2)row++;
            cells[i].setContentDescription("Row "+(row+1)+", stone "+(i-row*(row+1)/2+1)+", "+
                (entries[i]==null?"blank":value)+(given?", locked clue":"")+
                (conflict?", conflict":"")+(chosen?", selected":""));

        }
        boolean editable=enabled&&visible.canEdit(selected);
        clear.setEnabled(editable);number.setEnabled(editable);apply.setEnabled(editable);undo.setEnabled(!busy&&visible.canUndo());
    }
}
