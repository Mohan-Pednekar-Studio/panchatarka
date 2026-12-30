package com.mohanpednekar.panchatarka;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

/** Exact bounded local replay envelope; no answer, reward, given or solved flag. */
final class PracticeRecord {
    // Family + record/recipe version are fixed by header. Bump this format if
    // future mechanics cannot replay recipe 1 identically.
    private static final String HEADER = "SARVATOBHADRA/1";
    static final int MAX_BYTES = 192;
    static final int CELLS = 16;

    final String difficulty;
    final String seed;
    private final int[] entries;

    PracticeRecord(String difficulty, String seed, int[] entries) {
        if (!"beginner".equals(difficulty) && !"easy".equals(difficulty)) {
            throw new IllegalArgumentException("Unsupported difficulty");
        }
        if (seed == null || !seed.matches("0|[1-9][0-9]{0,19}") ||
                !Long.toUnsignedString(Long.parseUnsignedLong(seed)).equals(seed)) {
            throw new IllegalArgumentException("Noncanonical unsigned seed");
        }
        if (entries == null || entries.length != CELLS) {
            throw new IllegalArgumentException("Wrong entry count");
        }
        this.entries = entries.clone();
        for (int entry : this.entries) {
            if (entry < 0 || entry > CELLS) throw new IllegalArgumentException("Invalid entry");
        }
        this.difficulty = difficulty;
        this.seed = seed;
    }

    int[] entries() { return entries.clone(); }

    byte[] encode() {
        StringBuilder text = new StringBuilder(HEADER).append('\n').append(difficulty)
                .append('\n').append(seed).append('\n');
        for (int i = 0; i < entries.length; i++) {
            if (i > 0) text.append(',');
            text.append(entries[i]);
        }
        String payload = text.append('\n').toString();
        // The checksum detects accidental corruption, not hostile tampering.
        // It is derived solely from the replay envelope, not additional game state.
        byte[] data = (payload + "sha256:" + checksum(payload) + "\n")
                .getBytes(StandardCharsets.US_ASCII);
        if (data.length > MAX_BYTES) throw new IllegalStateException("Record exceeds bound");
        return data;
    }

    private static String checksum(String payload) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(payload.getBytes(StandardCharsets.US_ASCII));
            StringBuilder value = new StringBuilder(64);
            for (byte b : digest) {
                value.append(Character.forDigit((b & 0xff) >>> 4, 16));
                value.append(Character.forDigit(b & 15, 16));
            }
            return value.toString();
        } catch (NoSuchAlgorithmException impossible) {
            throw new IllegalStateException("Required SHA-256 unavailable", impossible);
        }
    }

    static PracticeRecord decode(byte[] data) {
        if (data == null || data.length == 0 || data.length > MAX_BYTES) {
            throw new IllegalArgumentException("Invalid record length");
        }
        String[] lines = new String(data, StandardCharsets.US_ASCII).split("\n", -1);
        if (lines.length != 6 || !HEADER.equals(lines[0]) ||
                !lines[4].matches("sha256:[0-9a-f]{64}") || !lines[5].isEmpty()) {
            throw new IllegalArgumentException("Invalid record header or shape");
        }
        String[] cells = lines[3].split(",", -1);
        if (cells.length != CELLS) throw new IllegalArgumentException("Wrong entry count");
        int[] entries = new int[CELLS];
        for (int i = 0; i < CELLS; i++) {
            if (!cells[i].matches("0|[1-9]|1[0-6]")) throw new IllegalArgumentException("Noncanonical entry");
            entries[i] = Integer.parseInt(cells[i]);
        }
        PracticeRecord result = new PracticeRecord(lines[1], lines[2], entries);
        // Exact re-encoding verifies both checksum and canonical representation
        // (including non-ASCII replacements, whitespace and trailing data).
        if (!Arrays.equals(result.encode(), data)) throw new IllegalArgumentException("Noncanonical record");
        return result;
    }

    @Override public boolean equals(Object other) {
        if (!(other instanceof PracticeRecord)) return false;
        PracticeRecord record = (PracticeRecord) other;
        return difficulty.equals(record.difficulty) && seed.equals(record.seed) &&
                Arrays.equals(entries, record.entries);
    }

    @Override public int hashCode() {
        return 31 * (31 * difficulty.hashCode() + seed.hashCode()) + Arrays.hashCode(entries);
    }
}
