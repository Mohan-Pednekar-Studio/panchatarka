package com.mohanpednekar.panchatarka;

import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Arrays;

/** Actual JNI graph practice contract, compared with a test-only typed engine oracle. */
public final class NativeGraphSmoke {
    private static void require(boolean condition, String reason) {
        if (!condition) throw new AssertionError(reason);
    }
    private static String decode(String field) {
        return new String(Base64.getDecoder().decode(field), StandardCharsets.UTF_8);
    }
    private static Boolean[] links(String field) {
        String[] values = field.split(",");
        Boolean[] result = new Boolean[values.length];
        for (int i = 0; i < values.length; i++) {
            result[i] = "-".equals(values[i]) ? null : "1".equals(values[i]);
        }
        return result;
    }
    private static void rejected(Runnable request) {
        try { request.run(); }
        catch (IllegalArgumentException expected) { return; }
        throw new AssertionError("Malformed input accepted");
    }
    private static void recordRoundTrip(GraphPracticeRecord record, String expected) {
        byte[] bytes = record.encode();
        require(bytes.length <= GraphPracticeRecord.MAX_BYTES, "bounded local input");
        GraphPracticeRecord copy = GraphPracticeRecord.decode(record.family, bytes);
        require(copy.equals(record) && copy.hashCode() == record.hashCode(), "canonical record replay identity");
        require(copy.evaluate().equals(expected), "actual engine evaluation following record reload");
        require(!new String(bytes, StandardCharsets.US_ASCII).contains("solution"), "input-only data");
        byte[] broken = bytes.clone(); broken[broken.length - 3] ^= 1;
        rejected(() -> GraphPracticeRecord.decode(record.family, broken));
        rejected(() -> GraphPracticeRecord.decode(record.family, Arrays.copyOf(bytes, bytes.length - 5)));
        rejected(() -> GraphPracticeRecord.decode(record.family, new byte[GraphPracticeRecord.MAX_BYTES + 1]));
        GraphPracticeTransport.Family other = record.family == GraphPracticeTransport.Family.LOOP
            ? GraphPracticeTransport.Family.HUNT : GraphPracticeTransport.Family.LOOP;
        rejected(() -> GraphPracticeRecord.decode(other, bytes));
        require(!GraphPracticeRecord.storageName(record.family).equals(GraphPracticeRecord.storageName(other)), "separate private record names");
    }
    private static boolean noAnswer(String response) {
        return !response.contains("\"solution\"") && !response.contains("\"error\"");
    }
    public static void main(String[] args) throws Exception {
        int cases = 0;
        for (String line : Files.readAllLines(Path.of(args[0]))) {
            String[] f = line.split("\t");
            String level = f[1], seed = f[2];
            if (f[0].equals("loop")) {
                String initial = GraphPracticeTransport.generate(GraphPracticeTransport.Family.LOOP, level, seed);
                StrictGraphJson.requireObject(initial);
                require(initial.equals(decode(f[6])) && noAnswer(initial), "exact loop generation");
                require(initial.equals(GraphPracticeTransport.evaluateLoop(level, seed, links(f[3]))), "loop untouched replay");
                String solved = GraphPracticeTransport.evaluateLoop(level, seed, links(f[4]));
                StrictGraphJson.requireObject(solved);
                require(solved.equals(decode(f[7])) && solved.contains("\"solved\":true") && noAnswer(solved), "actual solved loop");
                require(solved.equals(GraphPracticeTransport.evaluateLoop(level, seed, links(f[4]))), "exact solved loop replay");
                Boolean[] solvedInputs = links(f[4]);
                GraphPracticeRecord record = GraphPracticeRecord.loop(level, seed, solvedInputs);
                solvedInputs[0] = !solvedInputs[0];
                Boolean[] returned = record.links(); returned[1] = !returned[1];
                recordRoundTrip(record, solved);
                recordRoundTrip(GraphPracticeRecord.loop(level, seed, links(f[3])), initial);
                // Checksummed local input is not trusted as an accepted engine
                // position. A locked-link contradiction stays an engine error.
                require(GraphPracticeRecord.decode(GraphPracticeTransport.Family.LOOP,
                    GraphPracticeRecord.loop(level, seed, links(f[5])).encode())
                    .evaluate().contains("\"error\":\"invalidInput\""), "valid codec not valid engine state");
                require(GraphPracticeTransport.evaluateLoop(level, seed, links(f[5])).contains("\"error\":\"invalidInput\""), "locked-link rejection");
                rejected(() -> GraphPracticeTransport.evaluateLoop(level, seed, new Boolean[1]));
            } else {
                require(f[0].equals("hunt"), "unknown fixture");
                String initial = GraphPracticeTransport.generate(GraphPracticeTransport.Family.HUNT, level, seed);
                StrictGraphJson.requireObject(initial);
                require(initial.equals(decode(f[5])) && noAnswer(initial), "exact hunt generation");
                require(initial.equals(GraphPracticeTransport.evaluateHunt(level, seed, new GraphPracticeTransport.Move[0])), "hunt untouched replay");
                GraphPracticeTransport.Move move = new GraphPracticeTransport.Move(Integer.parseInt(f[3]), Integer.parseInt(f[4]));
                GraphPracticeTransport.Move[] played = {move};
                String after = GraphPracticeTransport.evaluateHunt(level, seed, played);
                StrictGraphJson.requireObject(after);
                require(!after.equals(initial) && after.equals(decode(f[6])) && noAnswer(after), "actual player and deterministic opponent");
                require(after.equals(GraphPracticeTransport.evaluateHunt(level, seed, played)), "exact hunt replay");
                GraphPracticeRecord record = GraphPracticeRecord.hunt(level, seed, played);
                GraphPracticeTransport.Move[] returned = record.moves(); returned[0] = null;
                played[0] = null;
                recordRoundTrip(record, after);
                recordRoundTrip(GraphPracticeRecord.hunt(level, seed, new GraphPracticeTransport.Move[0]), initial);
                require(GraphPracticeRecord.decode(GraphPracticeTransport.Family.HUNT,
                    GraphPracticeRecord.hunt(level, seed, new GraphPracticeTransport.Move[] {
                        new GraphPracticeTransport.Move(move.from, move.from)}).encode())
                    .evaluate().contains("\"error\":\"invalidInput\""), "valid codec not valid legal move");
                require(GraphPracticeTransport.evaluateHunt(level, seed,
                    new GraphPracticeTransport.Move[] {new GraphPracticeTransport.Move(move.from, move.from)}).contains("\"error\":\"invalidInput\""), "invalid legal-shape move rejection");
                rejected(() -> GraphPracticeTransport.evaluateHunt(level, seed, new GraphPracticeTransport.Move[3]));
                rejected(() -> new GraphPracticeTransport.Move(-1, 23));
            }
            System.out.println(f[0] + "/" + level + " actual JNI generation and deterministic input replay match typed engine");
            cases++;
        }
        require(cases == 4, "all 4 family-band combinations required");
        for (GraphPracticeTransport.Family family : GraphPracticeTransport.Family.values()) {
            rejected(() -> GraphPracticeTransport.generate(family, "medium", "1"));
            rejected(() -> GraphPracticeTransport.generate(family, "easy", "01"));
            rejected(() -> GraphPracticeTransport.generate(family, "easy", "18446744073709551616"));
            // A maximal UInt64 may be unavailable for a particular generated
            // puzzle, but must not fail wire seed parsing or lose precision.
            String response = GraphPracticeTransport.generate(family, "easy", "18446744073709551615");
            require(response.contains("\"seed\":\"18446744073709551615\"") ||
                    response.contains("\"error\":\"unavailable\""), "full unsigned seed transport");
        }
        System.out.println("NativeGraphSmoke passed under -Xcheck:jni");
    }
}
