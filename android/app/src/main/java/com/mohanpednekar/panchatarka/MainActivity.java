package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.Button;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** First local Android practice slice: Sarvatobhadra, with native neutral rules. */
public final class MainActivity extends Activity {
    private final ExecutorService engine = Executors.newSingleThreadExecutor();
    private final SecureRandom random = new SecureRandom();
    private final Button[] cells = new Button[SquarePracticeTransport.CELLS];
    private final Button[] numbers = new Button[SquarePracticeTransport.CELLS];
    private Button beginner, easy, clear;
    private TextView status;
    private int[] givens = new int[16], entries = new int[16];
    private boolean[] conflicts = new boolean[16];
    private String seed, difficulty;
    private boolean busy, ready, solved;
    private int selected = -1;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        ScrollView scroll = new ScrollView(this);
        scroll.setFitsSystemWindows(true);
        LinearLayout content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        content.setPadding(dp(16), dp(20), dp(16), dp(20));
        scroll.addView(content);
        setContentView(scroll);

        TextView title = label("PanchaTarka · पंचतर्क", 24);
        content.addView(title);
        content.addView(label("Sarvatobhadra · सर्वतोभद्र", 20));
        content.addView(label("Fill 1–16 once each. Rows, columns and wrapping diagonals must total 34.", 16));

        LinearLayout levels = new LinearLayout(this);
        beginner = button("Beginner", () -> start("beginner"));
        easy = button("Easy", () -> start("easy"));
        levels.addView(beginner, new LinearLayout.LayoutParams(0, -2, 1));
        levels.addView(easy, new LinearLayout.LayoutParams(0, -2, 1));
        content.addView(levels);
        status = label("Choose a difficulty to start.", 16);
        status.setAccessibilityLiveRegion(android.view.View.ACCESSIBILITY_LIVE_REGION_POLITE);
        content.addView(status);

        GridLayout board = new GridLayout(this);
        board.setColumnCount(4);
        board.setRowCount(4);
        for (int i = 0; i < cells.length; i++) {
            final int index = i;
            cells[i] = button("·", () -> { selected = index; render(); });
            addGridButton(board, cells[i]);
        }
        content.addView(board, new LinearLayout.LayoutParams(-1, -2));

        GridLayout keypad = new GridLayout(this);
        keypad.setColumnCount(4);
        keypad.setRowCount(4);
        for (int i = 0; i < numbers.length; i++) {
            final int value = i + 1;
            numbers[i] = button(Integer.toString(value), () -> edit(value));
            addGridButton(keypad, numbers[i]);
        }
        content.addView(keypad, new LinearLayout.LayoutParams(-1, -2));
        clear = button("Clear selected cell", () -> edit(0));
        content.addView(clear);
        render();

        if (state != null && state.getString("seed") != null) {
            String savedSeed = state.getString("seed");
            String savedDifficulty = state.getString("difficulty");
            int[] savedEntries = state.getIntArray("entries");
            load(savedDifficulty, savedSeed, savedEntries);
        }
    }

    private int dp(int n) { return Math.round(n * getResources().getDisplayMetrics().density); }
    private TextView label(String text, int size) {
        TextView v = new TextView(this);
        v.setText(text);
        v.setTextSize(size);
        v.setPadding(0, dp(5), 0, dp(5));
        return v;
    }
    private Button button(String text, Runnable action) {
        Button b = new Button(this);
        b.setText(text);
        b.setGravity(Gravity.CENTER);
        b.setMinHeight(dp(48));
        b.setMinWidth(0);
        b.setMinimumWidth(0);
        b.setOnClickListener(v -> action.run());
        return b;
    }
    private void addGridButton(GridLayout grid, Button button) {
        GridLayout.LayoutParams params = new GridLayout.LayoutParams();
        params.width = 0;
        params.height = dp(52);
        params.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1, 1f);
        params.setMargins(dp(2), dp(2), dp(2), dp(2));
        grid.addView(button, params);
    }

    private void start(String level) {
        load(level, Long.toUnsignedString(random.nextLong()), null);
    }

    private void load(String level, String nextSeed, int[] restoredEntries) {
        if (busy) return;
        setBusy(true, "Preparing a puzzle…");
        final int[] restore = restoredEntries == null ? null : restoredEntries.clone();
        engine.execute(() -> {
            try {
                Square result = Square.parse(SquarePracticeTransport.generate(level, nextSeed), level, nextSeed);
                int[] candidate = result.givens.clone();
                if (restore != null) {
                    result = Square.parse(SquarePracticeTransport.evaluate(level, nextSeed, restore), level, nextSeed);
                    candidate = restore;
                }
                final Square accepted = result;
                final int[] acceptedEntries = candidate;
                runOnUiThread(() -> {
                    if (isDestroyed()) return;
                    difficulty = level;
                    seed = nextSeed;
                    selected = -1;
                    accept(accepted, acceptedEntries);
                });
            } catch (Exception | LinkageError e) {
                reportFailure("Puzzle unavailable. Try another difficulty.");
            }
        });
    }

    private void edit(int value) {
        if (busy || !ready || solved || selected < 0 || givens[selected] != 0) return;
        final int[] candidate = entries.clone();
        candidate[selected] = value;
        final String level = difficulty, currentSeed = seed;
        setBusy(true, "Checking…");
        engine.execute(() -> {
            try {
                Square result = Square.parse(SquarePracticeTransport.evaluate(level, currentSeed, candidate), level, currentSeed);
                runOnUiThread(() -> {
                    if (isDestroyed()) return;
                    if (!Arrays.equals(givens, result.givens)) {
                        setBusy(false, "Puzzle data changed unexpectedly. Try again.");
                        return;
                    }
                    accept(result, candidate);
                });
            } catch (Exception | LinkageError e) {
                reportFailure("Could not check this move. Try again.");
            }
        });
    }

    private void reportFailure(String message) {
        runOnUiThread(() -> {
            if (!isDestroyed()) setBusy(false, message);
        });
    }

    private void accept(Square value, int[] candidate) {
        givens = value.givens.clone();
        entries = candidate.clone();
        conflicts = value.conflicts.clone();
        solved = value.solved;
        ready = true;
        setBusy(false, solved ? "Solved!" : "Target: 34 · Tap a blank cell, then a number.");
    }

    private void setBusy(boolean value, String message) {
        busy = value;
        status.setText(message);
        render();
    }
    private void render() {
        beginner.setEnabled(!busy);
        easy.setEnabled(!busy);
        for (int i = 0; i < cells.length; i++) {
            boolean given = givens[i] != 0;
            String number = entries[i] == 0 ? "·" : Integer.toString(entries[i]);
            cells[i].setText(number);
            cells[i].setEnabled(!busy && ready && !solved && !given);
            cells[i].setSelected(selected == i);
            cells[i].setAlpha(selected == i ? .65f : 1f);
            cells[i].setTextColor(conflicts[i] ? 0xffb00020 : 0xff202020);
            cells[i].setContentDescription("Row " + (i/4+1) + ", column " + (i%4+1) +
                    ", " + (entries[i] == 0 ? "blank" : number) + (given ? ", given" : "") +
                    (conflicts[i] ? ", conflict" : "") + (selected == i ? ", selected" : ""));
        }
        for (Button n : numbers) n.setEnabled(!busy && ready && !solved && selected >= 0);
        clear.setEnabled(!busy && ready && !solved && selected >= 0);
    }

    @Override protected void onSaveInstanceState(Bundle out) {
        super.onSaveInstanceState(out);
        if (ready) {
            out.putString("seed", seed);
            out.putString("difficulty", difficulty);
            out.putIntArray("entries", entries.clone());
        }
    }
    @Override protected void onDestroy() {
        engine.shutdownNow();
        super.onDestroy();
    }

    private static final class Square {
        final int[] givens;
        final boolean[] conflicts;
        final boolean solved;

        private Square(int[] givens, boolean[] conflicts, boolean solved) {
            this.givens = givens;
            this.conflicts = conflicts;
            this.solved = solved;
        }

        static Square parse(String json, String difficulty, String seed) throws Exception {
            JSONObject response = new JSONObject(json);
            if (response.has("error") && !response.isNull("error")) throw new IllegalStateException("Practice rejected");
            if (response.getInt("schemaVersion") != 1 || response.getInt("recipeVersion") != 1 ||
                    !response.getString("family").equals("pandiagonal") ||
                    !response.getString("difficulty").equals(difficulty) ||
                    !response.getString("seed").equals(seed)) throw new IllegalStateException("Wrong practice identity");
            JSONObject square = response.getJSONObject("square");
            if (square.getInt("size") != 4 || square.getInt("target") != 34) throw new IllegalStateException("Wrong practice grid");
            JSONArray data = square.getJSONArray("givens");
            if (data.length() != 16) throw new IllegalStateException("Wrong given count");
            int[] givens = new int[16];
            for (int i = 0; i < givens.length; i++) {
                if (!data.isNull(i)) {
                    givens[i] = data.getInt(i);
                    if (givens[i] < 1 || givens[i] > 16) throw new IllegalStateException("Invalid given");
                }
            }
            boolean[] conflicts = new boolean[16];
            JSONArray bad = square.getJSONArray("conflicts");
            for (int i = 0; i < bad.length(); i++) {
                int index = bad.getInt(i);
                if (index < 0 || index >= 16) throw new IllegalStateException("Invalid conflict");
                conflicts[index] = true;
            }
            return new Square(givens, conflicts, square.getBoolean("solved"));
        }
    }
}
