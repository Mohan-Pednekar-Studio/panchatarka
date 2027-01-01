package com.mohanpednekar.panchatarka;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.ByteBuffer;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

/** Separate schema-2, input-only transport. Never expose a solution or fall back to v1. */
final class ExtraPracticeWire {
    enum Family {
        MAGIC("magicSquare", 2, true), KNIGHT("knightsTour", 2, true),
        RELAY("relaySowing", 1, false), MILL("millPlacement", 1, false), PYRAMID("numberPyramid", 1, true);
        final String wire; final int recipe; final boolean numeric;
        Family(String wire, int recipe, boolean numeric) {
            this.wire = wire; this.recipe = recipe; this.numeric = numeric;
        }
        int maxEntry() { return this == PYRAMID ? 144 : 100; }
        boolean supports(String band) {
            return "beginner".equals(band) || "easy".equals(band) ||
                (this == KNIGHT && ("medium".equals(band) || "hard".equals(band)));
        }
    }

    interface NativeCall { byte[] handle(byte[] request); }
    private final NativeCall nativeCall;
    ExtraPracticeWire() { this(PuzzleMechanicsNative::handlePracticeV2); }
    ExtraPracticeWire(NativeCall nativeCall) {
        if (nativeCall == null) throw new IllegalArgumentException("Missing engine");
        this.nativeCall = nativeCall;
    }
    static void requireSeed(String seed) {
        if (seed == null || !seed.matches("0|[1-9][0-9]{0,19}") ||
                !Long.toUnsignedString(Long.parseUnsignedLong(seed)).equals(seed))
            throw new IllegalArgumentException("Invalid canonical seed");
    }
    static int maxTurns(String band) { return "beginner".equals(band) ? 1 : 2; }

    ExtraPracticeBoard generate(Family family, String band, String rootSeed) throws Exception {
        return request(family, band, rootSeed, null, null);
    }
    ExtraPracticeBoard numeric(Family family, String band, String seed, Integer[] entries) throws Exception {
        if (family == null || !family.numeric || entries == null || entries.length == 0 || entries.length > 100 || (family == Family.PYRAMID && entries.length != 15))
            throw new IllegalArgumentException("Invalid numeric inputs");
        for (Integer entry : entries) if (entry != null && (entry < 1 || entry > family.maxEntry()))
            throw new IllegalArgumentException("Invalid numeric entry");
        return request(family, band, seed, entries.clone(), null);
    }
    ExtraPracticeBoard tactical(Family family, String band, String seed, int[] inputs) throws Exception {
        if (family == null || family.numeric || inputs == null || inputs.length > maxTurns(band))
            throw new IllegalArgumentException("Invalid tactical inputs");
        int cap = family == Family.RELAY ? 7 : 24;
        for (int input : inputs) if (input < 0 || input >= cap)
            throw new IllegalArgumentException("Invalid tactical input");
        return request(family, band, seed, null, inputs.clone());
    }
    private ExtraPracticeBoard request(Family family, String band, String seed,
                                       Integer[] entries, int[] inputs) throws Exception {
        if (family == null || !family.supports(band)) throw new IllegalArgumentException("Unsupported family or band");
        requireSeed(seed);
        boolean generated = entries == null && inputs == null;
        String body = "{\"schemaVersion\":2,\"family\":\"" + family.wire +
            "\",\"recipeVersion\":" + family.recipe + ",\"operation\":\"" + (generated ? "generate" : "evaluate") +
            "\",\"difficulty\":\"" + band + "\",\"seed\":\"" + seed + "\"" +
            (entries != null ? ",\"entries\":" + Arrays.toString(entries) : "") +
            (inputs != null ? ",\"inputs\":" + Arrays.toString(inputs) : "") + "}";
        byte[] encoded = body.getBytes(StandardCharsets.UTF_8);
        if (encoded.length > 4096) throw new IllegalArgumentException("Request too large");
        byte[] result = nativeCall.handle(encoded);
        if (result == null || result.length == 0 || result.length > 65536)
            throw new IllegalStateException("Invalid engine response size");
        // Numeric generation may advance a root seed to an accepted seed. Only
        // this initial generation can change identity; replay/evaluate cannot.
        String raw = StandardCharsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT).onUnmappableCharacter(CodingErrorAction.REPORT)
            .decode(ByteBuffer.wrap(result)).toString();
        return ExtraPracticeBoard.parse(raw, family, band, seed, generated && family.numeric && family != Family.PYRAMID);
    }
}
