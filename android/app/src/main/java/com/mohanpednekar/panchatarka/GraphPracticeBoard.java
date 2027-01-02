package com.mohanpednekar.panchatarka;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;
import org.json.JSONArray;
import org.json.JSONObject;

/** Strict, identity-bound display projection of actual native engine output.
 * The UI never derives topology, legal moves, solver results or opponents.
 */
final class GraphPracticeBoard {
    static final class Rejected extends Exception {
        final String reason;
        Rejected(String reason) { super("Graph engine rejected request"); this.reason = reason; }
    }
    final GraphPracticeTransport.Family family;
    final int[] clues;
    final Boolean[] fixed;
    final int[][] topology;
    final int[] hunters, herd;
    final GraphPracticeTransport.Move[] legal;
    final int captures, remaining;
    final String status;
    private GraphPracticeBoard(GraphPracticeTransport.Family family, int[] clues, Boolean[] fixed,
                               int[][] topology, int[] hunters, int[] herd,
                               GraphPracticeTransport.Move[] legal, int captures, int remaining, String status) {
        this.family = family; this.clues = clues; this.fixed = fixed; this.topology = topology;
        this.hunters = hunters; this.herd = herd; this.legal = legal;
        this.captures = captures; this.remaining = remaining; this.status = status;
    }
    boolean solved() { return "won".equals(status); }
    boolean playing() { return "playing".equals(status); }

    static GraphPracticeBoard parse(String raw, GraphPracticeTransport.Family family,
                                    String difficulty, String seed) throws Exception {
        StrictGraphJson.requireObject(raw);
        JSONObject r = new JSONObject(raw);
        if (bounded(r.get("schemaVersion"), 1, 2) != GraphPracticeTransport.schema(family,difficulty)) throw new IllegalStateException("Wrong graph schema");
        if (r.has("error") && !r.isNull("error")) {
            if (r.has("family") || r.has("recipeVersion") || r.has("difficulty") || r.has("seed") ||
                    r.has("loop") || r.has("hunt") || r.has("square")) {
                throw new IllegalStateException("Mixed accepted and rejected graph payload");
            }
            throw new Rejected(text(r.get("error")));
        }
        if (bounded(r.get("recipeVersion"), 1, 1) != 1 || !family.wire.equals(text(r.get("family"))) ||
                !difficulty.equals(text(r.get("difficulty"))) || !seed.equals(text(r.get("seed")))) {
            throw new IllegalStateException("Wrong graph identity");
        }
        if (GraphPracticeTransport.schema(family,difficulty)==2 && r.length()!=6) throw new IllegalStateException("Unexpected V2 graph fields");
        if (r.has("solution") || r.has("answer") || r.has("square")) throw new IllegalStateException("Unexpected graph data");
        if (family == GraphPracticeTransport.Family.LOOP) {
            if (r.has("hunt") && !r.isNull("hunt")) throw new IllegalStateException("Mixed graph payload");
            JSONObject b = r.getJSONObject("loop");
            if (bounded(b.get("size"), 3, 3) != 3 || b.has("solution")) throw new IllegalStateException("Wrong loop grid");
            JSONArray rawClues = b.getJSONArray("clues"), rawFixed = b.getJSONArray("fixed");
            if (rawClues.length() != 9 || rawFixed.length() != GraphPracticeTransport.LOOP_LINKS) {
                throw new IllegalStateException("Wrong loop clue or link count");
            }
            int[] clues = new int[9];
            Boolean[] fixed = new Boolean[GraphPracticeTransport.LOOP_LINKS];
            for (int i = 0; i < clues.length; i++) clues[i] = rawClues.isNull(i) ? -1 : bounded(rawClues.get(i), 0, 4);
            for (int i = 0; i < fixed.length; i++) {
                if (!rawFixed.isNull(i)) {
                    Object value = rawFixed.get(i);
                    if (!(value instanceof Boolean)) throw new IllegalStateException("Invalid fixed link");
                    fixed[i] = (Boolean) value;
                }
            }
            int[][] edges = edges(b.getJSONArray("edges"), 9, 12);
            // Rendering grid only: positions must be neighboring dots, never
            // invent a solver rule from graph geometry.
            for (int[] edge : edges) {
                int a = edge[0], z = edge[1];
                if (Math.abs(a / 3 - z / 3) + Math.abs(a % 3 - z % 3) != 1) throw new IllegalStateException("Loop edge outside board");
            }
            return new GraphPracticeBoard(family, clues, fixed, edges, new int[0], new int[0],
                    new GraphPracticeTransport.Move[0], 0, 0, flag(b.get("solved")) ? "won" : "playing");
        }
        if (r.has("loop") && !r.isNull("loop")) throw new IllegalStateException("Mixed graph payload");
        JSONObject b = r.getJSONObject("hunt");
        if (bounded(b.get("nodeCount"), 23, 23) != GraphPracticeTransport.HUNT_NODES || b.has("solution")) {
            throw new IllegalStateException("Wrong hunt graph");
        }
        int[] hunters = points(b.getJSONArray("hunters"), 23), herd = points(b.getJSONArray("herd"), 23);
        for (int p : hunters) if (contains(herd, p)) throw new IllegalStateException("Overlapping hunt pieces");
        int[][] topology = edges(b.getJSONArray("topology"), 23, -1);
        JSONArray rawMoves = b.getJSONArray("legalMoves");
        if (rawMoves.length() > 23 * 23) throw new IllegalStateException("Too many hunt moves");
        GraphPracticeTransport.Move[] moves = new GraphPracticeTransport.Move[rawMoves.length()];
        Set<Integer> seen = new HashSet<>();
        for (int i = 0; i < moves.length; i++) {
            JSONObject m = rawMoves.getJSONObject(i);
            int from = bounded(m.get("from"), 0, 22), to = bounded(m.get("to"), 0, 22);
            if (!contains(hunters, from) || contains(hunters, to) || contains(herd, to) || !seen.add(from * 23 + to)) {
                throw new IllegalStateException("Invalid displayed hunt move");
            }
            moves[i] = new GraphPracticeTransport.Move(from, to);
        }
        String status = text(b.get("status"));
        if (!Arrays.asList("playing", "won", "failed").contains(status) ||
                (!"playing".equals(status) && moves.length != 0)) throw new IllegalStateException("Invalid hunt status");
        int turns = bounded(b.get("remainingTurns"), 0, GraphPracticeTransport.huntTurns(difficulty));
        return new GraphPracticeBoard(family, new int[0], new Boolean[0], topology, hunters, herd, moves,
                bounded(b.get("captures"), 0, 23), turns, status);
    }
    static void requireSamePuzzle(GraphPracticeBoard initial, GraphPracticeBoard value) {
        if (initial.family != value.family || !Arrays.deepEquals(initial.topology, value.topology) ||
                !Arrays.equals(initial.fixed, value.fixed) || !Arrays.equals(initial.clues, value.clues)) {
            throw new IllegalStateException("Graph identity/content changed");
        }
    }
    static boolean contains(int[] values, int point) {
        for (int value : values) if (value == point) return true;
        return false;
    }
    private static String text(Object value) {
        if (!(value instanceof String)) throw new IllegalStateException("Expected exact string");
        return (String) value;
    }
    private static boolean flag(Object value) {
        if (!(value instanceof Boolean)) throw new IllegalStateException("Expected exact boolean");
        return (Boolean) value;
    }
    private static int bounded(Object value, int min, int max) {
        if (!(value instanceof Number)) throw new IllegalStateException("Expected integer");
        Number number = (Number) value; int n = number.intValue();
        if (number.doubleValue() != n || n < min || n > max) throw new IllegalStateException("Integer outside board");
        return n;
    }
    private static int[] points(JSONArray raw, int count) throws Exception {
        if (raw.length() > count) throw new IllegalStateException("Too many pieces");
        int[] result = new int[raw.length()]; Set<Integer> seen = new HashSet<>();
        for (int i = 0; i < result.length; i++) {
            int n = bounded(raw.get(i), 0, count - 1);
            if (!seen.add(n)) throw new IllegalStateException("Duplicate graph point");
            result[i] = n;
        }
        return result;
    }
    private static int[][] edges(JSONArray raw, int count, int expected) throws Exception {
        if (raw.length() == 0 || raw.length() > count * (count - 1) / 2 ||
                (expected >= 0 && raw.length() != expected)) throw new IllegalStateException("Wrong graph edge count");
        int[][] result = new int[raw.length()][2]; Set<Integer> seen = new HashSet<>();
        for (int i = 0; i < result.length; i++) {
            JSONObject edge = raw.getJSONObject(i);
            int a = bounded(edge.get("from"), 0, count - 1), z = bounded(edge.get("to"), 0, count - 1);
            if (a == z || !seen.add(Math.min(a, z) * count + Math.max(a, z))) throw new IllegalStateException("Duplicate graph edge");
            result[i][0] = a; result[i][1] = z;
        }
        return result;
    }
}
