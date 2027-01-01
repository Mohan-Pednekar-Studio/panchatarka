package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Local graph practice only. Existing square Activity and square file are not shared. */
public final class GraphPracticeActivity extends Activity {
    static final String ROUTE = "localGraphFamily";
    // One executor across Activity recreations for both independent graph files.
    private static final ExecutorService ENGINE = Executors.newSingleThreadExecutor();
    private final SecureRandom random = new SecureRandom();
    private final PracticeRecovery recovery = new PracticeRecovery();
    private final Deque<GraphPracticeRecord> loopHistory = new ArrayDeque<>();
    private GraphPracticeTransport.Family family;
    private GraphPracticeStore store;
    private GraphPracticeStore.Snapshot committed;
    private GraphPracticeSession practice;
    private boolean busy;
    private int selectedTiger = -1;
    private TextView status;
    private Button beginner, easy, medium, reload, undo;
    private LinearLayout board;

    @Override public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        String route = getIntent().getStringExtra(ROUTE);
        if ("loop".equals(route)) family = GraphPracticeTransport.Family.LOOP;
        else if ("hunt".equals(route)) family = GraphPracticeTransport.Family.HUNT;
        else { finish(); return; }
        ScrollView scroll = new ScrollView(this);
        scroll.setFitsSystemWindows(true);
        LinearLayout page = column();
        page.setPadding(dp(16), dp(20), dp(16), dp(20));
        scroll.addView(page); setContentView(scroll);
        page.addView(label("PanchaTarka · पंचतर्क", 24));
        page.addView(label(family == GraphPracticeTransport.Family.LOOP
                ? "Pulli Kolam · புள்ளிக் கோலம்" : "Aadu Puli Attam · ஆடு புலி ஆட்டம்", 20));
        page.addView(label(family == GraphPracticeTransport.Family.LOOP
                ? "Connect every dot into one network without any cycles. Each number tells you how many links touch that dot."
                : "Capture the fifth goat in the displayed number of tiger moves.", 16));
        LinearLayout levels = row();
        beginner = button("Beginner", () -> propose("beginner"));
        easy = button("Easy", () -> propose("easy"));
        levels.addView(beginner, weighted());
        levels.addView(easy, weighted());
        if(ProductPracticeBands.supports(route,"medium")){
            medium=button("Medium",()->propose("medium"));levels.addView(medium,weighted());
        }
        page.addView(levels);
        status = label("Restoring saved practice…", 16);
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        page.addView(status);
        reload = button("Reload saved practice", this::restore);
        page.addView(reload);
        board = column(); page.addView(board);
        undo = button("Undo", this::undo);
        page.addView(undo);
        page.addView(button("Return to Sarvatobhadra", this::finish));
        store = new GraphPracticeStore(getNoBackupFilesDir(), family);
        restore();
    }

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }
    private LinearLayout row() {
        LinearLayout view = new LinearLayout(this); view.setOrientation(LinearLayout.HORIZONTAL); return view;
    }
    private LinearLayout column() {
        LinearLayout view = new LinearLayout(this); view.setOrientation(LinearLayout.VERTICAL); return view;
    }
    private LinearLayout.LayoutParams weighted() { return new LinearLayout.LayoutParams(0, -2, 1f); }
    private TextView label(String text, int size) {
        TextView view = new TextView(this); view.setText(text); view.setTextSize(size);
        view.setPadding(0, dp(5), 0, dp(5)); return view;
    }
    private Button button(String text, Runnable action) {
        Button b = new Button(this); b.setText(text); b.setAllCaps(false); b.setMinHeight(dp(48));
        b.setMinWidth(dp(48)); b.setMinimumWidth(0); b.setGravity(Gravity.CENTER);
        b.setOnClickListener(v -> action.run()); return b;
    }

    private void restore() {
        if (busy) return;
        recovery.requireReload(); practice = null; selectedTiger = -1; loopHistory.clear();
        setBusy(true, "Restoring saved practice…");
        ENGINE.execute(() -> {
            final GraphPracticeStore.Snapshot raw;
            try { raw = store.read(); }
            catch (Exception | LinkageError unavailable) {
                blocked("Saved practice unavailable. Reload to retry."); return;
            }
            if (raw == null) { empty(raw, "Choose a difficulty."); return; }
            final GraphPracticeRecord record;
            try { record = raw.decode(family); }
            catch (IllegalArgumentException invalid) {
                empty(raw, "Saved practice is unreadable. Choose a difficulty only to replace it."); return;
            }
            try { publish(GraphPracticeSession.restore(record), raw, true, null); }
            catch (GraphPracticeBoard.Rejected invalid) {
                if ("invalidInput".equals(invalid.reason)) {
                    empty(raw, "Saved inputs no longer match the puzzle. Choose a difficulty only to replace them.");
                } else blocked("Could not restore the real puzzle. Reload saved practice.");
            } catch (Exception | LinkageError unavailable) {
                blocked("Could not restore the real puzzle. Reload saved practice.");
            }
        });
    }
    private void empty(GraphPracticeStore.Snapshot raw, String message) {
        runOnUiThread(() -> {
            if (isDestroyed()) return;
            committed = raw; practice = null; selectedTiger = -1; loopHistory.clear();
            recovery.reconciled(); setBusy(false, message);
        });
    }
    private void blocked(String message) {
        runOnUiThread(() -> {
            if (isDestroyed()) return;
            recovery.requireReload(); practice = null; selectedTiger = -1; loopHistory.clear();
            setBusy(false, message);
        });
    }
    private void propose(String difficulty) {
        if (busy || !recovery.canWrite()) return;
        if (committed == null) { start(difficulty); return; }
        new AlertDialog.Builder(this).setTitle("Start a new puzzle?")
            .setMessage("Your saved graph practice will be replaced only after a new puzzle is validated and saved.")
            .setNegativeButton("Keep playing", null)
            .setPositiveButton("Start new", (d, w) -> start(difficulty)).show();
    }
    private void start(String difficulty) {
        if (busy || !recovery.canWrite()) return;
        String seed = Long.toUnsignedString(random.nextLong());
        GraphPracticeStore.Snapshot expected = committed;
        setBusy(true, "Preparing your puzzle…");
        ENGINE.execute(() -> {
            try {
                GraphPracticeSession next = GraphPracticeSession.generate(family, difficulty, seed);
                GraphPracticeStore.Snapshot saved = commit(expected, next.record);
                if (saved != null) publish(next, saved, true, null);
            } catch (Exception | LinkageError unavailable) {
                failed("Could not prepare a puzzle. Try again.");
            }
        });
    }
    private void cycle(int index) {
        if (!writable()) return;
        GraphPracticeRecord record = practice.cycle(index);
        if (record != null) submit(record, false);
    }
    private void move(int from, int to) {
        if (!writable()) return;
        GraphPracticeRecord record = practice.move(from, to);
        if (record != null) submit(record, false);
    }
    private void undo() {
        if (!writable() || practice.visible.solved()) return;
        GraphPracticeRecord next = family == GraphPracticeTransport.Family.LOOP
            ? loopHistory.peekLast() : practice.undoHunt();
        if (next != null) submit(next, true);
    }
    private boolean writable() { return !busy && recovery.canWrite() && practice != null; }

    private void submit(GraphPracticeRecord record, boolean undoing) {
        if (!writable()) return;
        GraphPracticeSession previous = practice;
        GraphPracticeStore.Snapshot expected = committed;
        setBusy(true, "Checking…");
        ENGINE.execute(() -> {
            try {
                GraphPracticeSession candidate = previous.candidate(record);
                GraphPracticeStore.Snapshot saved = commit(expected, candidate.record);
                if (saved != null) publish(candidate, saved, false, () -> {
                    if (family == GraphPracticeTransport.Family.LOOP) {
                        if (undoing) loopHistory.pollLast();
                        else {
                            loopHistory.addLast(previous.record);
                            if (loopHistory.size() > 128) loopHistory.removeFirst();
                        }
                    }
                });
            } catch (Exception | LinkageError unavailable) { failed("Move unavailable. Try again."); }
        });
    }
    private GraphPracticeStore.Snapshot commit(GraphPracticeStore.Snapshot expected, GraphPracticeRecord next) {
        try { return store.commit(expected, next); }
        catch (Exception | LinkageError uncertain) {
            blocked("Saved progress uncertain. Reload saved practice before editing.");
            return null;
        }
    }
    private void failed(String message) {
        runOnUiThread(() -> { if (!isDestroyed()) setBusy(false, message); });
    }
    private void publish(GraphPracticeSession next, GraphPracticeStore.Snapshot snapshot, boolean reset,
                         Runnable afterCommit) {
        runOnUiThread(() -> {
            if (isDestroyed()) return;
            practice = next; committed = snapshot; selectedTiger = -1;
            if (reset) loopHistory.clear();
            if (afterCommit != null) afterCommit.run();
            recovery.reconciled(); setBusy(false, summary());
        });
    }
    private String summary() {
        if (practice == null) return "Choose a difficulty.";
        if (practice.visible.solved()) return "Solved!";
        if (family == GraphPracticeTransport.Family.HUNT) {
            if (!practice.visible.playing()) return "Try a different move.";
            return "Captured " + practice.visible.captures + " · " + practice.visible.remaining + " moves left";
        }
        int decided = 0;
        for (Boolean link : practice.record.links()) if (link != null) decided++;
        return decided + "/12 links decided";
    }
    private void setBusy(boolean value, String text) {
        busy = value; status.setText(text); render();
    }

    private void render() {
        beginner.setEnabled(!busy && recovery.canWrite());
        easy.setEnabled(!busy && recovery.canWrite());
        if(medium!=null)medium.setEnabled(!busy && recovery.canWrite());
        reload.setVisibility(recovery.canWrite() ? View.GONE : View.VISIBLE);
        reload.setEnabled(!busy && !recovery.canWrite());
        undo.setEnabled(writable() && !practice.visible.solved() && (family == GraphPracticeTransport.Family.LOOP
                ? !loopHistory.isEmpty() : practice.record.moves().length > 0));
        board.removeAllViews();
        if (practice == null) return;
        if (!busy) {
            beginner.setSelected("beginner".equals(practice.record.difficulty));
            easy.setSelected("easy".equals(practice.record.difficulty));
            if(medium!=null)medium.setSelected("medium".equals(practice.record.difficulty));
        }
        if (family == GraphPracticeTransport.Family.LOOP) renderLoop();
        else renderHunt();
    }
    private void renderLoop() {
        GraphPracticeBoard visible = practice.visible;
        Boolean[] links = practice.record.links();
        GridLayout grid = new GridLayout(this);
        grid.setColumnCount(5); grid.setRowCount(5);
        for (int y = 0; y < 5; y++) for (int x = 0; x < 5; x++) {
            View item;
            if ((y % 2 == 0) && (x % 2 == 0)) {
                int point = y / 2 * 3 + x / 2;
                TextView clue = label(visible.clues[point] == -1 ? "·" : String.valueOf(visible.clues[point]), 20);
                clue.setGravity(Gravity.CENTER);
                clue.setContentDescription("Dot " + (point + 1) +
                        (visible.clues[point] == -1 ? ", no clue" : ", clue " + visible.clues[point]));
                item = clue;
            } else if ((y % 2 == 1) && (x % 2 == 1)) item = new View(this);
            else {
                final int index = loopIndex(visible, x, y);
                int[] pair = visible.topology[index];
                Boolean value = links[index];
                String symbol = value == null ? "?" : value ? (y % 2 == 0 ? "━" : "┃") : "×";
                Button edge = button(symbol, () -> cycle(index));
                edge.setPadding(0, 0, 0, 0);
                edge.setContentDescription("Link from dot " + (pair[0] + 1) + " to dot " + (pair[1] + 1) +
                        (value == null ? ", undecided" : value ? ", included" : ", excluded") +
                        (visible.fixed[index] != null ? ", fixed" : ""));
                edge.setEnabled(writable() && visible.playing() && visible.fixed[index] == null);
                item = edge;
            }
            GridLayout.LayoutParams params = new GridLayout.LayoutParams();
            params.width = 0; params.height = dp(50);
            params.rowSpec = GridLayout.spec(y);
            params.columnSpec = GridLayout.spec(x, 1, 1f);
            grid.addView(item, params);
        }
        board.addView(grid, new LinearLayout.LayoutParams(-1, -2));
        board.addView(label("Tap a link to cycle undecided, included, excluded.", 14));
    }
    private int loopIndex(GraphPracticeBoard state, int x, int y) {
        for (int i = 0; i < state.topology.length; i++) {
            int a = state.topology[i][0], b = state.topology[i][1];
            if (a % 3 + b % 3 == x && a / 3 + b / 3 == y) return i;
        }
        throw new IllegalStateException("Missing rendered loop link");
    }

    private void renderHunt() {
        GraphPracticeBoard visible = practice.visible;
        HuntDiagram diagram = new HuntDiagram(visible, selectedTiger);
        board.addView(diagram, new LinearLayout.LayoutParams(-1, dp(300)));
        board.addView(label("T = Tiger · G = Goat", 14));
        if (!visible.playing()) return;
        board.addView(label("Select a tiger", 16));
        for (int tiger : visible.hunters) {
            Button choice = button("Tiger at point " + (tiger + 1), () -> {
                selectedTiger = tiger; render();
            });
            choice.setSelected(selectedTiger == tiger);
            choice.setEnabled(writable());
            board.addView(choice);
        }
        if (selectedTiger < 0) return;
        board.addView(label("Legal destinations", 16));
        for (GraphPracticeTransport.Move m : visible.legal) if (m.from == selectedTiger) {
            Button destination = button("Move to point " + (m.to + 1), () -> move(m.from, m.to));
            destination.setEnabled(writable()); board.addView(destination);
        }
    }
    /** Draw the actual engine topology, not a solver. Full-sized visible
     * buttons underneath are the only input route, including accessibility. */
    private final class HuntDiagram extends View {
        private final GraphPracticeBoard value;
        private final int selected;
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        HuntDiagram(GraphPracticeBoard value, int selected) {
            super(GraphPracticeActivity.this); this.value = value; this.selected = selected;
            setContentDescription("Hunt graph. Tigers at points " + describe(value.hunters) +
                    "; goats at points " + describe(value.herd) + ". Choose a tiger and a legal destination below.");
        }
        private String describe(int[] points) {
            StringBuilder text = new StringBuilder();
            for (int point : points) { if (text.length() > 0) text.append(", "); text.append(point + 1); }
            return text.toString();
        }
        @Override protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);
            float left = dp(20), right = getWidth() - left, top = dp(18), bottom = getHeight() - top;
            float middle = (left + right) / 2;
            float[] x = new float[23], y = new float[23];
            x[0] = middle; y[0] = top;
            int index = 1;
            float[] heights = {.57f, .72f, .86f, 1f}, rays = {.08f, .36f, .64f, .92f};
            for (int row = 0; row < heights.length; row++) {
                float f = heights[row], py = top + (bottom - top) * f;
                if (row != 3) { x[index] = left; y[index++] = py; }
                for (float ray : rays) { x[index] = middle + (left + (right - left) * ray - middle) * f; y[index++] = py; }
                if (row != 3) { x[index] = right; y[index++] = py; }
            }
            paint.setColor(0xff745b36); paint.setStrokeWidth(dp(2));
            for (int[] pair : value.topology) canvas.drawLine(x[pair[0]], y[pair[0]], x[pair[1]], y[pair[1]], paint);
            paint.setTextAlign(Paint.Align.CENTER);
            for (int i = 0; i < x.length; i++) {
                boolean tiger = GraphPracticeBoard.contains(value.hunters, i), goat = GraphPracticeBoard.contains(value.herd, i);
                paint.setColor(tiger ? 0xffffca74 : goat ? 0xffa5c4a3 : 0xfff7f0df);
                canvas.drawCircle(x[i], y[i], dp(tiger || goat ? 13 : 8), paint);
                if (i == selected) {
                    paint.setStyle(Paint.Style.STROKE); paint.setColor(0xff235448);
                    paint.setStrokeWidth(dp(3)); canvas.drawCircle(x[i], y[i], dp(14), paint);
                    paint.setStyle(Paint.Style.FILL);
                }
                paint.setColor(0xff183c2e); paint.setTextSize(dp(tiger || goat ? 12 : 10));
                canvas.drawText(tiger ? "T" : goat ? "G" : String.valueOf(i + 1), x[i], y[i] + dp(4), paint);
                if (tiger || goat) {
                    paint.setTextSize(dp(10)); canvas.drawText(String.valueOf(i + 1), x[i], y[i] - dp(15), paint);
                }
            }
        }
    }
}
