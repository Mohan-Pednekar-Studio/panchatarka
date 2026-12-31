package com.mohanpednekar.panchatarka;

import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.Base64;
import org.json.JSONObject;

/** Host execution of actual production parser/session against actual JNI.
 * Requires supplied Android platform org.json sources only for the host JVM.
 * No Android Activity, storage runtime or device behavior is inferred.
 */
public final class NativeGraphSessionSmoke {
    private interface Attempt { void run() throws Exception; }
    private static void require(boolean condition, String reason) {
        if (!condition) throw new AssertionError(reason);
    }
    private static void reject(Attempt action) throws Exception {
        try { action.run(); }
        catch (Exception expected) { return; }
        throw new AssertionError("Invalid response/input was accepted");
    }
    private static String decode(String field) {
        return new String(Base64.getDecoder().decode(field), StandardCharsets.UTF_8);
    }
    private static Boolean[] links(String field) {
        String[] fields = field.split(","); Boolean[] result = new Boolean[fields.length];
        for (int i = 0; i < fields.length; i++) result[i] = "-".equals(fields[i]) ? null : "1".equals(fields[i]);
        return result;
    }
    public static void main(String[] args) throws Exception {
        int cases = 0;
        for (String line : Files.readAllLines(Path.of(args[0]))) {
            String[] f = line.split("\t");
            GraphPracticeTransport.Family family = "loop".equals(f[0])
                ? GraphPracticeTransport.Family.LOOP : GraphPracticeTransport.Family.HUNT;
            String level = f[1], seed = f[2];
            String raw = decode(f[6 - (family == GraphPracticeTransport.Family.HUNT ? 1 : 0)]);
            GraphPracticeSession start = GraphPracticeSession.generate(family, level, seed);
            require(start.record.evaluate().equals(raw), "real engine untouched generation");
            GraphPracticeSession restored = GraphPracticeSession.restore(GraphPracticeRecord.decode(family, start.record.encode()));
            GraphPracticeBoard.requireSamePuzzle(start.visible, restored.visible);
            require(restored.record.equals(start.record), "initial durable record exact");

            for (String name : new String[] {"schemaVersion", "recipeVersion", "family", "difficulty", "seed"}) {
                JSONObject changed = new JSONObject(raw);
                changed.put(name, "tampered");
                reject(() -> GraphPracticeBoard.parse(changed.toString(), family, level, seed));
            }
            reject(() -> GraphPracticeBoard.parse(raw + "{}", family, level, seed));
            reject(() -> GraphPracticeBoard.parse("{\"schemaVersion\":0," + raw.substring(1), family, level, seed));
            reject(() -> GraphPracticeBoard.parse("{\"schema\\u0056ersion\":0," + raw.substring(1), family, level, seed));
            reject(() -> GraphPracticeBoard.parse(raw.replaceFirst("\\{", "{/* comment */"), family, level, seed));
            reject(() -> GraphPracticeBoard.parse(raw.substring(0, raw.length() - 1) + ",}", family, level, seed));
            JSONObject mixed = new JSONObject(raw);
            mixed.put("error", "invalidInput");
            reject(() -> GraphPracticeBoard.parse(mixed.toString(), family, level, seed));
            JSONObject coercion = new JSONObject(raw);
            coercion.put("schemaVersion", "1");
            reject(() -> GraphPracticeBoard.parse(coercion.toString(), family, level, seed));
            JSONObject answer = new JSONObject(raw);
            answer.put("solution", 1);
            reject(() -> GraphPracticeBoard.parse(answer.toString(), family, level, seed));

            if (family == GraphPracticeTransport.Family.LOOP) {
                int edge = -1, locked = -1;
                for (int i = 0; i < start.visible.fixed.length; i++) {
                    if (start.visible.fixed[i] == null) edge = i; else locked = i;
                }
                require(edge >= 0 && locked >= 0 && start.cycle(locked) == null, "locked link cannot be edited");
                GraphPracticeSession edited = start.candidate(start.cycle(edge));
                require(!edited.record.equals(start.record) && edited.record.links()[edge] == Boolean.TRUE, "real accepted loop input");
                GraphPracticeSession reopened = GraphPracticeSession.restore(GraphPracticeRecord.decode(family, edited.record.encode()));
                require(Arrays.equals(reopened.record.links(), edited.record.links()), "exact loop input restore");
                GraphPracticeBoard.requireSamePuzzle(start.visible, reopened.visible);
                GraphPracticeSession undone = edited.candidate(start.record);
                require(undone.record.equals(start.record), "actual engine undo input");
                GraphPracticeSession solved = start.candidate(GraphPracticeRecord.loop(level, seed, links(f[4])));
                require(solved.visible.solved() && solved.cycle(edge) == null, "actual completion and terminal freeze");
                reject(() -> GraphPracticeSession.restore(GraphPracticeRecord.loop(level, seed, links(f[5]))));
            } else {
                int from = Integer.parseInt(f[3]), to = Integer.parseInt(f[4]);
                require(start.move(from, from) == null, "illegal destination never offered as input");
                GraphPracticeSession played = start.candidate(start.move(from, to));
                require(played.record.evaluate().equals(decode(f[6])), "actual player and deterministic opponent");
                GraphPracticeSession reopened = GraphPracticeSession.restore(GraphPracticeRecord.decode(family, played.record.encode()));
                require(reopened.record.equals(played.record) && Arrays.equals(reopened.visible.hunters, played.visible.hunters) &&
                        Arrays.equals(reopened.visible.herd, played.visible.herd) && reopened.visible.status.equals(played.visible.status),
                        "exact hunt moves and native opponent replay");
                if (!played.visible.solved()) {
                    GraphPracticeSession undone = played.candidate(played.undoHunt());
                    require(undone.record.equals(start.record), "engine-backed hunt undo");
                }
                reject(() -> GraphPracticeSession.restore(GraphPracticeRecord.hunt(level, seed,
                        new GraphPracticeTransport.Move[] {new GraphPracticeTransport.Move(from, from)})));
            }
            cases++;
            System.out.println(f[0] + "/" + level + " strict production response parsing, actual candidate and input-only reopen");
        }
        require(cases == 4, "all four graph family-band cases");
        System.out.println("NativeGraphSessionSmoke passed under -Xcheck:jni");
    }
}
