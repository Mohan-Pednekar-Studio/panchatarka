package com.mohanpednekar.panchatarka;

/** Display coordinates only. Canonical engine point indices run clockwise
 * through outer, middle and inner rings; the engine supplies all lines,
 * legal moves and the completed line.
 */
final class MillBoardGeometry {
    static final int BOARD_DP=384,TARGET_DP=48,POINTS=24;
    private static final int[] RADII={156,104,52};
    private static final int[] X={-1,0,1,1,1,0,-1,-1};
    private static final int[] Y={-1,-1,-1,0,1,1,1,0};
    private static final String[] RINGS={"Outer","Middle","Inner"};
    private static final String[] SITES={"top left","top middle","top right","right middle","bottom right","bottom middle","bottom left","left middle"};
    private MillBoardGeometry() {}
    static int x(int point) { requirePoint(point);return BOARD_DP/2+X[point%8]*RADII[point/8]; }
    static int y(int point) { requirePoint(point);return BOARD_DP/2+Y[point%8]*RADII[point/8]; }
    static String name(int point) { requirePoint(point);return RINGS[point/8]+" ring, "+SITES[point%8]; }
    private static void requirePoint(int point) {
        if(point<0||point>=POINTS) throw new IllegalArgumentException("Unknown mill intersection");
    }
}
