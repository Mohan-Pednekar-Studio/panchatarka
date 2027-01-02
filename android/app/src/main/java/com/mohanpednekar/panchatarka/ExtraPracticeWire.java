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
        RELAY("relaySowing", 1, false), MILL("millPlacement", 1, false), PYRAMID("numberPyramid", 1, true),
        PRETWA("pretwa",1,false), DASH_GUTI("dashGuti",1,false), TERHUCHU("terhuchu",1,false),
        TIGER_TRAP("tigerTrap",1,false), SEED_CAPTURE("seedCapture",1,false), RING_MAZE("ringMaze",1,false);
        final String wire; final int recipe; final boolean numeric;
        Family(String wire, int recipe, boolean numeric) {
            this.wire = wire; this.recipe = recipe; this.numeric = numeric;
        }
        boolean leap() { return this==PRETWA || this==DASH_GUTI || this==TERHUCHU; }
        boolean typedMoves(){return leap()||this==TIGER_TRAP;}
        boolean tactical(){return this==RELAY||this==MILL||this==SEED_CAPTURE||this==RING_MAZE;}
        int pointCount() { return this==PRETWA?19:this==DASH_GUTI?21:typedMoves()?25:0; }
        int historyLimit(String band){return this==RING_MAZE?60:leap()?27:maxTurns(band);}
        int inputCap(){return this==RELAY?7:this==SEED_CAPTURE?6:this==RING_MAZE?61:24;}
        void requireInputs(String band,int[] inputs){
            if(!tactical()||!supports(band)||inputs==null||inputs.length>historyLimit(band))throw new IllegalArgumentException("Invalid tactical inputs");
            java.util.HashSet<Integer> seen=new java.util.HashSet<>();
            for(int input:inputs)if(input<0||input>=inputCap()||this==RING_MAZE&&(input==0||!seen.add(input)))throw new IllegalArgumentException("Invalid tactical input");
        }
        int maxEntry() { return this == PYRAMID ? 144 : 100; }
        String productFamily() {
            switch(this) {
                case MAGIC:return "magic";
                case KNIGHT:return "knight";
                case RELAY:return "relay";
                case MILL:return "mill";
                case PYRAMID:return "meru";
                case PRETWA:return "pretwa";
                case DASH_GUTI:return "dashGuti";
                case TERHUCHU:return "terhuchu";
                case TIGER_TRAP:return "baghBandi";
                case SEED_CAPTURE:return "vaiLungThlan";
                case RING_MAZE:return "chakravyuha";
                default:throw new IllegalStateException("Unmapped puzzle family");
            }
        }
        String[] bands() { return ProductPracticeBands.internalBands(productFamily()); }
        boolean supports(String band) { return Arrays.asList(bands()).contains(band); }
    }

    static final class Move {
        final int from,to;
        Move(int from,int to) {
            if(from<0||from>=25||to<0||to>=25||from==to)throw new IllegalArgumentException("Invalid leap endpoints");
            this.from=from;this.to=to;
        }
        @Override public boolean equals(Object other) { return other instanceof Move && from==((Move)other).from && to==((Move)other).to; }
        @Override public int hashCode() { return 31*from+to; }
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
    static int maxTurns(String band) { return "beginner".equals(band) ? 1 : "medium".equals(band) ? 3 : 2; }

    ExtraPracticeBoard generate(Family family, String band, String rootSeed) throws Exception {
        return request(family, band, rootSeed, null, null, null);
    }
    ExtraPracticeBoard numeric(Family family, String band, String seed, Integer[] entries) throws Exception {
        if (family == null || !family.numeric || entries == null || entries.length == 0 || entries.length > 100 || (family == Family.PYRAMID && entries.length != 15))
            throw new IllegalArgumentException("Invalid numeric inputs");
        for (Integer entry : entries) if (entry != null && (entry < 1 || entry > family.maxEntry()))
            throw new IllegalArgumentException("Invalid numeric entry");
        return request(family, band, seed, entries.clone(), null, null);
    }
    ExtraPracticeBoard tactical(Family family, String band, String seed, int[] inputs) throws Exception {
        if(family==null)throw new IllegalArgumentException("Missing tactical family");
        family.requireInputs(band,inputs);
        return request(family, band, seed, null, inputs.clone(), null);
    }
    ExtraPracticeBoard leap(Family family,String band,String seed,Move[] moves) throws Exception {
        if(family==null||!family.typedMoves()||moves==null||moves.length>family.historyLimit(band))throw new IllegalArgumentException("Invalid leap history");
        for(Move move:moves) if(move==null||move.from>=family.pointCount()||move.to>=family.pointCount())
            throw new IllegalArgumentException("Leap endpoint outside board");
        return request(family,band,seed,null,null,moves.clone());
    }
    private static String moveJSON(Move[] moves) {
        StringBuilder json=new StringBuilder("[");
        for(Move m:moves){if(json.length()>1)json.append(',');json.append("{\"from\":").append(m.from).append(",\"to\":").append(m.to).append('}');}
        return json.append(']').toString();
    }
    private ExtraPracticeBoard request(Family family, String band, String seed,
                                       Integer[] entries, int[] inputs, Move[] moves) throws Exception {
        if (family == null || !family.supports(band)) throw new IllegalArgumentException("Unsupported family or band");
        requireSeed(seed);
        boolean generated = entries == null && inputs == null && moves == null;
        String body = "{\"schemaVersion\":2,\"family\":\"" + family.wire +
            "\",\"recipeVersion\":" + family.recipe + ",\"operation\":\"" + (generated ? "generate" : "evaluate") +
            "\",\"difficulty\":\"" + band + "\",\"seed\":\"" + seed + "\"" +
            (entries != null ? ",\"entries\":" + Arrays.toString(entries) : "") +
            (inputs != null ? ",\"inputs\":" + Arrays.toString(inputs) : "") +
            (moves != null ? ",\"moves\":" + moveJSON(moves) : "") + "}";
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
