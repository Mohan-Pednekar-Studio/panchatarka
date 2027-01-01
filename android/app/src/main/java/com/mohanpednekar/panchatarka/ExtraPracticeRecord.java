package com.mohanpednekar.panchatarka;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;

/** Canonical schema-2 local replay envelope, not a board or a solution.
 * No storage or provider access. Decoding only checks structure/corruption;
 * restore must succeed against real mechanics before adoption.
 */
final class ExtraPracticeRecord {
    private static final String HEADER = "EXTRA-PRACTICE/2";
    static final int MAX_BYTES = 512;
    final ExtraPracticeWire.Family family;
    final int recipe;
    final String band, seed;
    private final Integer[] entries;
    private final int[] inputs;
    private final ExtraPracticeWire.Move[] moves;

    private ExtraPracticeRecord(ExtraPracticeWire.Family family, String band, String seed,
                                Integer[] entries, int[] inputs, ExtraPracticeWire.Move[] moves) {
        if (family == null || !family.supports(band)) throw new IllegalArgumentException("Invalid family or band");
        ExtraPracticeWire.requireSeed(seed);
        if (family.numeric) {
            if (entries == null || inputs != null || moves != null || entries.length == 0 || entries.length > 100)
                throw new IllegalArgumentException("Invalid numeric input count");
            entries = entries.clone();
            for (Integer entry : entries)
                if (entry != null && (entry < 1 || entry > family.maxEntry()))
                    throw new IllegalArgumentException("Invalid numeric entry");
        } else if(family.typedMoves()) {
            if(moves==null||entries!=null||inputs!=null||moves.length>family.historyLimit(band))throw new IllegalArgumentException("Invalid leap history");
            moves=moves.clone();
            for(ExtraPracticeWire.Move move:moves)if(move==null||move.from>=family.pointCount()||move.to>=family.pointCount())throw new IllegalArgumentException("Invalid leap endpoints");
        } else {
            if(entries!=null||moves!=null)throw new IllegalArgumentException("Invalid tactical record");
            family.requireInputs(band,inputs);
            inputs=inputs.clone();
        }
        this.family = family; this.recipe = family.recipe; this.band = band; this.seed = seed;
        this.entries = entries; this.inputs = inputs; this.moves=moves;
    }

    static String storageName(ExtraPracticeWire.Family family) {
        if (family == ExtraPracticeWire.Family.MAGIC) return "magic-square-practice-v2";
        if (family == ExtraPracticeWire.Family.KNIGHT) return "knights-tour-practice-v2";
        if (family == ExtraPracticeWire.Family.RELAY) return "relay-sowing-practice-v2";
        if (family == ExtraPracticeWire.Family.MILL) return "mill-placement-practice-v2";
        if (family == ExtraPracticeWire.Family.PYRAMID) return "number-pyramid-practice-v2";
        if(family.leap()) return family.wire+"-capture-practice-v2";
        if(family==ExtraPracticeWire.Family.TIGER_TRAP||family==ExtraPracticeWire.Family.SEED_CAPTURE||family==ExtraPracticeWire.Family.RING_MAZE)return family.wire+"-practice-v2";
        throw new IllegalArgumentException("Unknown extra practice family");
    }

    /** Snapshots the accepted session seed, never the originally requested root seed. */
    static ExtraPracticeRecord from(ExtraPracticeSession session) {
        if (session == null) throw new IllegalArgumentException("Missing session");
        ExtraPracticeBoard b = session.board;
        return new ExtraPracticeRecord(b.family,b.band,b.seed,
            b.family.numeric ? session.entries() : null, !b.family.numeric&&!b.family.typedMoves() ? session.inputs() : null, b.family.typedMoves()?session.moves():null);
    }

    Integer[] entries() { return entries == null ? null : entries.clone(); }
    int[] inputs() { return inputs == null ? null : inputs.clone(); }
    ExtraPracticeWire.Move[] moves() { return moves==null?null:moves.clone(); }

    /** No fallback to a new puzzle on any failure. A caller must preserve the
     * observed bytes on rejection or engine failure and decide recovery separately. */
    ExtraPracticeSession restore(ExtraPracticeWire wire) throws Exception {
        if (wire == null) throw new IllegalArgumentException("Missing engine");
        ExtraPracticeSession restored = family.numeric
            ? ExtraPracticeSession.reopenNumeric(wire,family,band,seed,entries())
            : family.typedMoves()?ExtraPracticeSession.reopenLeap(wire,family,band,seed,moves()):ExtraPracticeSession.reopenTactical(wire,family,band,seed,inputs());
        if (!equals(from(restored))) throw new IllegalStateException("Replay changed record identity or inputs");
        return restored;
    }

    byte[] encode() {
        StringBuilder payload = new StringBuilder(HEADER).append('\n').append(family.wire).append('\n')
            .append(recipe).append('\n').append(band).append('\n').append(seed).append('\n')
            .append(family.numeric ? "entries" : family.typedMoves()?"moves":"inputs").append('\n');
        if (family.numeric) {
            for (int i=0;i<entries.length;i++) {
                if (i>0) payload.append(',');
                payload.append(entries[i] == null ? "-" : entries[i].toString());
            }
        } else if(family.typedMoves()) {
            for(int i=0;i<moves.length;i++){if(i>0)payload.append(',');payload.append(moves[i].from).append(':').append(moves[i].to);}
        } else {
            for (int i=0;i<inputs.length;i++) {
                if (i>0) payload.append(',');
                payload.append(inputs[i]);
            }
        }
        String body = payload.append('\n').toString();
        byte[] bytes = (body + "sha256:" + checksum(body) + "\n").getBytes(StandardCharsets.US_ASCII);
        if (bytes.length > MAX_BYTES) throw new IllegalStateException("Excess record length");
        return bytes;
    }

    static ExtraPracticeRecord decode(ExtraPracticeWire.Family expected, byte[] bytes) {
        if (expected == null || bytes == null || bytes.length == 0 || bytes.length > MAX_BYTES)
            throw new IllegalArgumentException("Invalid record length or family");
        byte[] data = bytes.clone();
        String[] lines = new String(data,StandardCharsets.US_ASCII).split("\n",-1);
        if (lines.length != 9 || !HEADER.equals(lines[0]) || !expected.wire.equals(lines[1]) ||
            !Integer.toString(expected.recipe).equals(lines[2]) ||
            !(expected.numeric ? "entries" : expected.typedMoves()?"moves":"inputs").equals(lines[5]) ||
            !lines[7].matches("sha256:[0-9a-f]{64}") || !lines[8].isEmpty())
            throw new IllegalArgumentException("Invalid record identity or shape");
        String[] tokens = lines[6].isEmpty() ? new String[0] : lines[6].split(",",-1);
        ExtraPracticeRecord record;
        if (expected.numeric) {
            if (tokens.length < 1 || tokens.length > 100)
                throw new IllegalArgumentException("Invalid numeric count");
            Integer[] values = new Integer[tokens.length];
            for (int i=0;i<values.length;i++) {
                if ("-".equals(tokens[i])) continue;
                if (!tokens[i].matches(expected==ExtraPracticeWire.Family.PYRAMID?"[1-9][0-9]{0,2}":"[1-9][0-9]?|100"))
                    throw new IllegalArgumentException("Noncanonical numeric value");
                values[i] = Integer.parseInt(tokens[i]);
            }
            record = new ExtraPracticeRecord(expected,lines[3],lines[4],values,null,null);
        } else if(expected.typedMoves()) {
            if(tokens.length>expected.historyLimit(lines[3]))throw new IllegalArgumentException("Invalid leap history");
            ExtraPracticeWire.Move[] values=new ExtraPracticeWire.Move[tokens.length];
            for(int i=0;i<tokens.length;i++){
                if(!tokens[i].matches("(0|[1-9]|1[0-9]|2[0-4]):(0|[1-9]|1[0-9]|2[0-4])"))throw new IllegalArgumentException("Noncanonical leap move");
                String[] pair=tokens[i].split(":");values[i]=new ExtraPracticeWire.Move(Integer.parseInt(pair[0]),Integer.parseInt(pair[1]));
            }
            record=new ExtraPracticeRecord(expected,lines[3],lines[4],null,null,values);
        } else {
            if (tokens.length > expected.historyLimit(lines[3]))
                throw new IllegalArgumentException("Invalid tactical count");
            int[] values = new int[tokens.length];
            for (int i=0;i<values.length;i++) {
                if (!tokens[i].matches("0|[1-9]|[1-5][0-9]|60"))
                    throw new IllegalArgumentException("Noncanonical tactical point");
                values[i] = Integer.parseInt(tokens[i]);
            }
            record = new ExtraPracticeRecord(expected,lines[3],lines[4],null,values,null);
        }
        if (!Arrays.equals(data,record.encode())) throw new IllegalArgumentException("Corrupt or noncanonical record");
        return record;
    }

    /** Accidental corruption detection, not tamper-resistant authentication. */
    private static String checksum(String body) {
        try {
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(body.getBytes(StandardCharsets.US_ASCII));
            StringBuilder out = new StringBuilder(64);
            for (byte b : hash) {
                out.append(Character.forDigit((b & 0xff) >>> 4,16));
                out.append(Character.forDigit(b & 15,16));
            }
            return out.toString();
        } catch (NoSuchAlgorithmException impossible) {
            throw new IllegalStateException("Required SHA-256 unavailable",impossible);
        }
    }

    @Override public boolean equals(Object other) {
        return other instanceof ExtraPracticeRecord &&
            Arrays.equals(encode(),((ExtraPracticeRecord) other).encode());
    }
    @Override public int hashCode() { return Arrays.hashCode(encode()); }
}
