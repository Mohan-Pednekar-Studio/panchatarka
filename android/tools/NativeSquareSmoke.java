package com.mohanpednekar.panchatarka;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.regex.Pattern;

/** Real host JNI smoke for the same Java request adapter used by the Activity. */
public final class NativeSquareSmoke {
    private static void require(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }

    private static int[] numbers(String json, String field) {
        var matcher = Pattern.compile("\"" + field + "\"\\s*:\\s*\\[([^\\]]*)\\]").matcher(json);
        require(matcher.find(), "Missing field: " + field);
        String[] values = matcher.group(1).split(",");
        int[] result = new int[values.length];
        for (int i = 0; i < values.length; i++) {
            String value = values[i].trim();
            result[i] = "null".equals(value) ? 0 : Integer.parseInt(value);
        }
        return result;
    }

    public static void main(String[] args) throws Exception {
        String fixtures = Files.readString(Path.of(args[0]));
        for (String level : new String[] {"beginner", "easy"}) {
            String response = SquarePracticeTransport.generate(level, "42");
            require(response.equals(SquarePracticeTransport.generate(level, "42")), "determinism");
            require(!response.contains("\"error\"") && !response.contains("\"solution\""), "valid, answer-free response");
            int[] givens = numbers(response, "givens");
            require(givens.length == 16, "board size");
            require(response.equals(SquarePracticeTransport.evaluate(level, "42", givens)), "exact empty-entry replay");
            int[] solution = numbers(fixtures, level);
            String solved = SquarePracticeTransport.evaluate(level, "42", solution);
            require(solved.contains("\"solved\":true") && solved.contains("\"conflicts\":[]"), "actual engine solution");
            int clue = -1, empty = -1;
            for (int i = 0; i < 16; i++) if (givens[i] != 0) clue = i; else empty = i;
            require(clue >= 0 && empty >= 0, "actual clues and blanks");
            int[] wrong = givens.clone();
            wrong[clue] = 0;
            require(SquarePracticeTransport.evaluate(level, "42", wrong).contains("\"error\":\"invalidInput\""), "locked clue rejection");
            int[] duplicate = givens.clone();
            duplicate[empty] = givens[clue];
            String result = SquarePracticeTransport.evaluate(level, "42", duplicate);
            require(result.contains("\"solved\":false"), "duplicate cannot solve");
            int[] conflicts = numbers(result, "conflicts");
            final int clueIndex = clue, emptyIndex = empty;
            require(Arrays.stream(conflicts).anyMatch(i -> i == clueIndex) && Arrays.stream(conflicts).anyMatch(i -> i == emptyIndex), "visible conflict positions");
            require(SquarePracticeTransport.generate(level, "18446744073709551615").contains("\"seed\":\"18446744073709551615\""), "full unsigned seed bits");
            try {
                SquarePracticeTransport.generate(level, "042");
                throw new AssertionError("accepted malformed seed");
            } catch (IllegalArgumentException expected) {}
            System.out.println(level + ": actual JNI generation, replay, solve, clue rejection, conflict indices, unsigned seed");
        }
        System.out.println("NativeSquareSmoke passed under -Xcheck:jni");
    }
}
