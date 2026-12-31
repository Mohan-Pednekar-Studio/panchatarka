package com.mohanpednekar.panchatarka;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;

/** Canonical input-only graph replay record, never a stored board or solution.
 * Separate immutable family identity excludes cross-route adoption. Future
 * storage must verify engine replay and atomic commit before presentation.
 */
final class GraphPracticeRecord {
    private static final String HEADER = "GRAPH-PRACTICE/1";
    static final int MAX_BYTES = 256;
    final GraphPracticeTransport.Family family;
    final String difficulty;
    final String seed;
    private final Boolean[] links;
    private final GraphPracticeTransport.Move[] moves;

    private GraphPracticeRecord(GraphPracticeTransport.Family family, String difficulty, String seed,
                                Boolean[] links, GraphPracticeTransport.Move[] moves) {
        if (family == null) throw new IllegalArgumentException("Family required");
        if (!"beginner".equals(difficulty) && !"easy".equals(difficulty)) throw new IllegalArgumentException("Unsupported difficulty");
        if (seed == null || !seed.matches("0|[1-9][0-9]{0,19}") ||
                !Long.toUnsignedString(Long.parseUnsignedLong(seed)).equals(seed)) {
            throw new IllegalArgumentException("Noncanonical unsigned seed");
        }
        if (family == GraphPracticeTransport.Family.LOOP) {
            if (links == null || links.length != GraphPracticeTransport.LOOP_LINKS || moves != null) {
                throw new IllegalArgumentException("Invalid recipe-1 loop input");
            }
        } else {
            int limit = "beginner".equals(difficulty) ? 1 : 2;
            if (moves == null || moves.length > limit || links != null) {
                throw new IllegalArgumentException("Invalid recipe-1 hunt input count");
            }
            for (GraphPracticeTransport.Move move : moves) {
                if (move == null) throw new IllegalArgumentException("Missing hunt move");
            }
        }
        this.family = family; this.difficulty = difficulty; this.seed = seed;
        this.links = links == null ? null : links.clone();
        this.moves = moves == null ? null : moves.clone();
    }

    static GraphPracticeRecord loop(String difficulty, String seed, Boolean[] links) {
        return new GraphPracticeRecord(GraphPracticeTransport.Family.LOOP, difficulty, seed, links, null);
    }
    static GraphPracticeRecord hunt(String difficulty, String seed, GraphPracticeTransport.Move[] moves) {
        return new GraphPracticeRecord(GraphPracticeTransport.Family.HUNT, difficulty, seed, null, moves);
    }

    static String storageName(GraphPracticeTransport.Family family) {
        if (family == GraphPracticeTransport.Family.LOOP) return "loop-practice-v1";
        if (family == GraphPracticeTransport.Family.HUNT) return "hunt-practice-v1";
        throw new IllegalArgumentException("Unknown graph family");
    }

    Boolean[] links() { return links == null ? null : links.clone(); }
    GraphPracticeTransport.Move[] moves() { return moves == null ? null : moves.clone(); }

    /** Actual engine evaluates the private immutable input. Caller must reject
     * failure/mismatched identity before committing or displaying this record. */
    String evaluate() {
        if (family == GraphPracticeTransport.Family.LOOP) return GraphPracticeTransport.evaluateLoop(difficulty, seed, links);
        return GraphPracticeTransport.evaluateHunt(difficulty, seed, moves);
    }

    byte[] encode() {
        StringBuilder payload = new StringBuilder(HEADER).append('\n')
                .append(family.wire).append('\n').append(difficulty).append('\n').append(seed).append('\n');
        if (family == GraphPracticeTransport.Family.LOOP) {
            for (Boolean link : links) payload.append(link == null ? '-' : link ? '1' : '0');
        } else {
            for (int i = 0; i < moves.length; i++) {
                if (i > 0) payload.append(',');
                payload.append(moves[i].from).append(':').append(moves[i].to);
            }
        }
        String body = payload.append('\n').toString();
        byte[] data = (body + "sha256:" + checksum(body) + "\n").getBytes(StandardCharsets.US_ASCII);
        if (data.length > MAX_BYTES) throw new IllegalStateException("Excess record length");
        return data;
    }

    static GraphPracticeRecord decode(GraphPracticeTransport.Family expected, byte[] data) {
        if (expected == null || data == null || data.length == 0 || data.length > MAX_BYTES) {
            throw new IllegalArgumentException("Invalid graph record length or family");
        }
        String[] lines = new String(data, StandardCharsets.US_ASCII).split("\n", -1);
        if (lines.length != 7 || !HEADER.equals(lines[0]) || !expected.wire.equals(lines[1]) ||
                !lines[5].matches("sha256:[0-9a-f]{64}") || !lines[6].isEmpty()) {
            throw new IllegalArgumentException("Invalid graph identity or record shape");
        }
        GraphPracticeRecord record;
        if (expected == GraphPracticeTransport.Family.LOOP) {
            if (!lines[4].matches("[-01]{12}")) throw new IllegalArgumentException("Invalid link encoding");
            Boolean[] links = new Boolean[GraphPracticeTransport.LOOP_LINKS];
            for (int i = 0; i < links.length; i++) {
                char value = lines[4].charAt(i);
                links[i] = value == '-' ? null : value == '1';
            }
            record = loop(lines[2], lines[3], links);
        } else {
            String[] encoded = lines[4].isEmpty() ? new String[0] : lines[4].split(",", -1);
            GraphPracticeTransport.Move[] moves = new GraphPracticeTransport.Move[encoded.length];
            for (int i = 0; i < encoded.length; i++) {
                if (!encoded[i].matches("(0|[1-9]|1[0-9]|2[0-2]):(0|[1-9]|1[0-9]|2[0-2])")) {
                    throw new IllegalArgumentException("Noncanonical move");
                }
                String[] parts = encoded[i].split(":");
                moves[i] = new GraphPracticeTransport.Move(Integer.parseInt(parts[0]), Integer.parseInt(parts[1]));
            }
            record = hunt(lines[2], lines[3], moves);
        }
        // Exact re-encoding verifies checksum and canonical ASCII including
        // seed, family and recipe header. It is corruption detection, not auth.
        if (!Arrays.equals(data, record.encode())) throw new IllegalArgumentException("Corrupt graph record");
        return record;
    }
    private static String checksum(String body) {
        try {
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(body.getBytes(StandardCharsets.US_ASCII));
            StringBuilder out = new StringBuilder(64);
            for (byte value : hash) {
                out.append(Character.forDigit((value & 0xff) >>> 4, 16));
                out.append(Character.forDigit(value & 15, 16));
            }
            return out.toString();
        } catch (NoSuchAlgorithmException impossible) {
            throw new IllegalStateException("Required SHA-256 unavailable", impossible);
        }
    }

    @Override public boolean equals(Object other) {
        return other instanceof GraphPracticeRecord && Arrays.equals(encode(), ((GraphPracticeRecord) other).encode());
    }
    @Override public int hashCode() { return Arrays.hashCode(encode()); }
}
