package com.mohanpednekar.panchatarka;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.regex.Pattern;

/** Host-only codec and actual JNI replay evidence; no Android storage/device claim. */
public final class PracticeRecordSmoke {
    private static void require(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }

    private static void reject(byte[] bytes, String name) {
        try {
            PracticeRecord.decode(bytes);
            throw new AssertionError("Accepted malformed record: " + name);
        } catch (IllegalArgumentException expected) {}
    }

    private static byte[] checked(String payload) throws Exception {
        StringBuilder hash = new StringBuilder();
        for (byte b : MessageDigest.getInstance("SHA-256").digest(payload.getBytes(StandardCharsets.US_ASCII))) {
            hash.append(Character.forDigit((b & 255) >>> 4, 16));
            hash.append(Character.forDigit(b & 15, 16));
        }
        return (payload + "sha256:" + hash + "\n").getBytes(StandardCharsets.US_ASCII);
    }

    private static int[] entries(String response) {
        var matcher = Pattern.compile("\"givens\"\\s*:\\s*\\[([^\\]]*)\\]").matcher(response);
        require(matcher.find(), "Missing actual engine givens");
        String[] cells = matcher.group(1).split(",");
        int[] values = new int[cells.length];
        for (int i = 0; i < cells.length; i++) {
            String cell = cells[i].trim();
            values[i] = cell.equals("null") ? 0 : Integer.parseInt(cell);
        }
        return values;
    }

    public static void main(String[] args) throws Exception {
        PracticeRecovery recovery = new PracticeRecovery();
        require(!recovery.canWrite(), "No writes before initial restore/reconciliation");
        recovery.reconciled();
        require(recovery.canWrite(), "Verified baseline permits writes");
        recovery.requireReload();
        require(!recovery.canWrite(), "CAS/readback uncertainty blocks edit and replacement");
        recovery.requireReload();
        require(!recovery.canWrite(), "Retrying reload itself cannot reopen writes");
        recovery.reconciled();
        require(recovery.canWrite(), "Only completed reconciliation permits writes again");
        for (boolean base : new boolean[]{false, true}) {
            for (boolean backup : new boolean[]{false, true}) {
                require(PracticeRecovery.isConfirmedMissing(base, backup) == (!base && !backup),
                        "A surviving legacy .bak is not a fresh practice even if base is missing");
            }
        }
        System.out.println("Practice recovery: fail-closed write fence and legacy-backup presence cases passed");
        int[] sample = {0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,16};
        PracticeRecord record = new PracticeRecord("beginner", "18446744073709551615", sample);
        byte[] original = record.encode();
        require(original.length <= PracticeRecord.MAX_BYTES, "Bounded canonical record");
        require(record.equals(PracticeRecord.decode(original)), "Exact round trip");
        require(record.hashCode() == PracticeRecord.decode(original).hashCode(), "Value equality");
        sample[0] = 99;
        int[] copy = record.entries();
        copy[1] = 99;
        require(Arrays.equals(original, record.encode()), "Defensive entry ownership");
        PracticeRecord changed = new PracticeRecord("beginner", record.seed, record.entries());
        require(record.equals(changed), "Stable accepted snapshot comparison");
        require(!record.equals(new PracticeRecord("easy", record.seed, record.entries())), "Difficulty distinguishes snapshots");

        reject(null, "null");
        reject(new byte[PracticeRecord.MAX_BYTES+1], "oversized");
        reject(Arrays.copyOf(original, original.length - 1), "truncated");
        byte[] damaged = original.clone();
        damaged[15] ^= (byte)0x01;
        reject(damaged, "checksum mismatch");
        String canonical = new String(original, StandardCharsets.US_ASCII);
        reject(canonical.replace("0,1,2", "1,1,2").getBytes(StandardCharsets.US_ASCII),
                "valid-looking entry change with old checksum");
        String validPayload = canonical.substring(0, canonical.indexOf("sha256:"));
        for (String invalid : new String[]{
                validPayload.replace("SARVATOBHADRA/1", "SARVATOBHADRA/2"),
                validPayload.replace("beginner", "expert"),
                validPayload.replace("18446744073709551615", "18446744073709551616"),
                validPayload.replace("18446744073709551615", "042"),
                validPayload.replace("0,1,2", "-1,1,2"),
                validPayload.replace("0,1,2", "00,1,2"),
                validPayload.replace("14,16", "14,17"),
                validPayload.replace("14,16", "14"),
                validPayload.replace("14,16", "14,16,0"),
                validPayload.replace("\n", "\r\n")}) {
            reject(checked(invalid), "unsupported/noncanonical payload even with valid checksum");
        }
        System.out.println("Practice record: canonical checksum, bounds, version, seed, range, defensive copying all passed");

        // Real mechanics replay. Use actual generated givens, not fixture answers.
        for (String difficulty : new String[]{"beginner", "easy"}) {
            String seed = "18446744073709551615";
            String generated = SquarePracticeTransport.generate(difficulty, seed);
            int[] initial = entries(generated);
            require(initial.length == 16, "Actual generated board length");
            int clue = -1, blank = -1;
            for (int i = 0; i < initial.length; i++) {
                if (initial[i] == 0) blank = i; else clue = i;
            }
            require(clue >= 0 && blank >= 0, "Actual clues and entries");
            int[] accepted = initial.clone();
            accepted[blank] = initial[clue];
            PracticeRecord active = new PracticeRecord(difficulty, seed, accepted);
            String expected = SquarePracticeTransport.evaluate(difficulty, seed, accepted);
            require(expected.contains("\"solved\":false") && !expected.contains("\"error\""), "Valid conflicting move accepted");
            PracticeRecord reopened = PracticeRecord.decode(active.encode());
            require(Arrays.equals(entries(SquarePracticeTransport.generate(reopened.difficulty, reopened.seed)), initial),
                    "Exact generated clues after reopen");
            require(expected.equals(SquarePracticeTransport.evaluate(reopened.difficulty, reopened.seed, reopened.entries())),
                    "Exact real-evaluated accepted move and conflict state after reopen");
            int[] bad = reopened.entries();
            bad[clue] = 0;
            PracticeRecord syntacticallyValidButWrong = new PracticeRecord(difficulty, seed, bad);
            PracticeRecord decodedWrong = PracticeRecord.decode(syntacticallyValidButWrong.encode());
            require(SquarePracticeTransport.evaluate(decodedWrong.difficulty, decodedWrong.seed, decodedWrong.entries())
                    .contains("\"error\":\"invalidInput\""), "Engine rejects a validly encoded changed given");
            System.out.println(difficulty + ": real host JNI generated/re-evaluated restored entries and rejects mismatched locked clue");
        }
        System.out.println("PracticeRecordSmoke passed; Android AtomicFile and device relaunch remain unverified");
    }
}
