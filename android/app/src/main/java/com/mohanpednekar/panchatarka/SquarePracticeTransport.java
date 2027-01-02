package com.mohanpednekar.panchatarka;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.charset.StandardCharsets;

/** The local practice schema is intentionally separate from competitive board transport. */
final class SquarePracticeTransport {
    static final int CELLS = 16;

    private SquarePracticeTransport() {}
    static int schema(String difficulty){return "beginner".equals(difficulty)||"easy".equals(difficulty)?1:2;}

    static String generate(String difficulty, String seed) {
        return request(difficulty, seed, null);
    }

    static String evaluate(String difficulty, String seed, int[] entries) {
        if (entries == null || entries.length != CELLS) {
            throw new IllegalArgumentException("Expected sixteen entries");
        }
        return request(difficulty, seed, entries.clone());
    }

    private static String request(String difficulty, String seed, int[] entries) {
        if (!ProductPracticeBands.supports("pandiagonal",difficulty)) {
            throw new IllegalArgumentException("Unsupported difficulty");
        }
        if (seed == null || !seed.matches("0|[1-9][0-9]{0,19}") ||
                !Long.toUnsignedString(Long.parseUnsignedLong(seed)).equals(seed)) {
            throw new IllegalArgumentException("Non-canonical unsigned seed");
        }
        StringBuilder request = new StringBuilder("{\"schemaVersion\":").append(schema(difficulty)).append(",\"family\":\"pandiagonal\",\"recipeVersion\":1,\"operation\":\"")
                .append(entries == null ? "generate" : "evaluate")
                .append("\",\"difficulty\":\"").append(difficulty)
                .append("\",\"seed\":\"").append(seed).append("\"");
        if (entries != null) {
            request.append(",\"entries\":[");
            for (int i = 0; i < entries.length; i++) {
                int value = entries[i];
                if (value < 0 || value > CELLS) throw new IllegalArgumentException("Invalid entry");
                if (i > 0) request.append(',');
                request.append(value == 0 ? "null" : Integer.toString(value));
            }
            request.append(']');
        }
        request.append('}');
        byte[] encoded=request.toString().getBytes(StandardCharsets.UTF_8);
        byte[] result = schema(difficulty)==1?PuzzleMechanicsNative.handlePractice(encoded):PuzzleMechanicsNative.handlePracticeV2(encoded);
        if (result == null || result.length == 0 || result.length > 65536) {
            throw new IllegalStateException("Invalid mechanics response");
        }
        return new String(result, StandardCharsets.UTF_8);
    }
}
