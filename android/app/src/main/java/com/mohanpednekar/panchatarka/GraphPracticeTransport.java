package com.mohanpednekar.panchatarka;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.charset.StandardCharsets;

/** Input-only adapters for the existing neutral recipe-1 graph practice wire.
 * No local rules, generated answers, opponent logic or storage decisions.
 * Deliberately not exposed by UI until the actual rendered boards and durable
 * per-family records have independent validation.
 */
final class GraphPracticeTransport {
    enum Family {
        HUNT("huntGraph"), LOOP("loopTree");
        final String wire;
        Family(String wire) { this.wire = wire; }
    }

    static final int LOOP_LINKS = 12;
    static final int HUNT_NODES = 23;
    private GraphPracticeTransport() {}

    static String generate(Family family, String difficulty, String seed) {
        return request(family, difficulty, seed, null);
    }

    static String evaluateLoop(String difficulty, String seed, Boolean[] links) {
        if (links == null || links.length != LOOP_LINKS) {
            throw new IllegalArgumentException("Expected twelve recipe-1 links");
        }
        StringBuilder input = new StringBuilder(",\"links\":[");
        for (int i = 0; i < links.length; i++) {
            if (i > 0) input.append(',');
            input.append(links[i] == null ? "null" : links[i].toString());
        }
        return request(Family.LOOP, difficulty, seed, input.append(']').toString());
    }

    static final class Move {
        final int from;
        final int to;
        Move(int from, int to) {
            if (from < 0 || from >= HUNT_NODES || to < 0 || to >= HUNT_NODES) {
                throw new IllegalArgumentException("Invalid recipe-1 point");
            }
            this.from = from;
            this.to = to;
        }
    }

    static String evaluateHunt(String difficulty, String seed, Move[] moves) {
        requireDifficulty(Family.HUNT,difficulty);
        int maximumTurns = huntTurns(difficulty);
        if (moves == null || moves.length > maximumTurns) {
            throw new IllegalArgumentException("Invalid recipe-1 input count");
        }
        StringBuilder input = new StringBuilder(",\"moves\":[");
        for (int i = 0; i < moves.length; i++) {
            Move move = moves[i];
            if (move == null) throw new IllegalArgumentException("Missing input");
            if (i > 0) input.append(',');
            input.append("{\"from\":").append(move.from)
                .append(",\"to\":").append(move.to).append('}');
        }
        return request(Family.HUNT, difficulty, seed, input.append(']').toString());
    }

    static int huntTurns(String difficulty){return "beginner".equals(difficulty)?1:"medium".equals(difficulty)?3:2;}
    static int schema(Family family,String difficulty){return family==Family.HUNT&&"medium".equals(difficulty)?2:1;}
    static void requireDifficulty(Family family,String difficulty) {
        if (!ProductPracticeBands.supports(family==Family.HUNT?"hunt":"loop",difficulty)) {
            throw new IllegalArgumentException("Unsupported recipe-1 difficulty");
        }
    }

    private static String request(Family family, String difficulty, String seed, String input) {
        if (family == null) throw new IllegalArgumentException("Missing family");
        requireDifficulty(family,difficulty);
        if (seed == null || !seed.matches("0|[1-9][0-9]{0,19}") ||
                !Long.toUnsignedString(Long.parseUnsignedLong(seed)).equals(seed)) {
            throw new IllegalArgumentException("Noncanonical unsigned seed");
        }
        String json = "{\"schemaVersion\":"+schema(family,difficulty)+",\"family\":\"" + family.wire +
                "\",\"recipeVersion\":1,\"operation\":\"" + (input == null ? "generate" : "evaluate") +
                "\",\"difficulty\":\"" + difficulty + "\",\"seed\":\"" + seed + "\"" +
                (input == null ? "" : input) + "}";
        byte[] encoded=json.getBytes(StandardCharsets.UTF_8);
        byte[] result = schema(family,difficulty)==1?PuzzleMechanicsNative.handlePractice(encoded):PuzzleMechanicsNative.handlePracticeV2(encoded);
        if (result == null || result.length == 0 || result.length > 65536) {
            throw new IllegalStateException("Invalid mechanics response");
        }
        return new String(result, StandardCharsets.UTF_8);
    }
}
