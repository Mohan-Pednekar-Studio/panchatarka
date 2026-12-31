package com.mohanpednekar.panchatarka;

import java.util.Arrays;
import java.util.HashSet;
import static com.mohanpednekar.panchatarka.NativeExtraPracticeStoreSmoke.*;
/** Pure display coordinates bound to actual engine geometry; no Android runtime. */
public final class NativeMillBoardGeometrySmoke {
    public static void main(String[] args) throws Exception {
        HashSet<String> names=new HashSet<>();
        final int size=MillBoardGeometry.BOARD_DP,target=MillBoardGeometry.TARGET_DP;
        check(target>=48,"Touch target must be at least 48dp");
        for(int p=0;p<MillBoardGeometry.POINTS;p++) {
            int x=MillBoardGeometry.x(p),y=MillBoardGeometry.y(p);
            check(x-target/2>=0&&y-target/2>=0&&x+target/2<=size&&y+target/2<=size,"Point outside fixed board");
            check(names.add(MillBoardGeometry.name(p)),"Duplicate point accessibility label");
            for(int q=0;q<p;q++) check(Math.abs(x-MillBoardGeometry.x(q))>=target||
                Math.abs(y-MillBoardGeometry.y(q))>=target,"Overlapping square touch targets");
        }
        reject(()->MillBoardGeometry.name(24),"Out-of-range label accepted");
        reject(()->MillBoardGeometry.x(-1),"Out-of-range coordinate accepted");
        ExtraPracticeWire wire=new ExtraPracticeWire();
        for(String band:new String[]{"beginner","easy"}) {
            ExtraPracticeSession initial=NativeExtraPracticeSmoke.find(wire,ExtraPracticeWire.Family.MILL,band);
            int[][] lines=initial.board.lines();check(lines.length==16,"Missing actual topology");
            HashSet<Integer> points=new HashSet<>();
            for(int[] line:lines) {
                check(line.length==3,"Unexpected actual line width");
                for(int point:line) points.add(point);
                int x=MillBoardGeometry.x(line[0]),y=MillBoardGeometry.y(line[0]);
                check(Arrays.stream(line).allMatch(p->MillBoardGeometry.x(p)==x)||
                    Arrays.stream(line).allMatch(p->MillBoardGeometry.y(p)==y),"Actual line not axis-aligned by display geometry");
            }
            check(points.size()==MillBoardGeometry.POINTS,"Missing displayed actual intersections");
            int[] input=NativeTacticalPracticeCoordinatorSmoke.terminalPath(initial,true);
            for(int point:input) initial=initial.play(point);
            int[] completed=initial.board.completed();
            check(initial.board.solved()&&completed.length==3&&Arrays.stream(lines).anyMatch(l->Arrays.equals(l,completed)),
                "Actual completed line not present in display topology");
            System.out.println("Mill "+band+": 16 real lines + actual completed line mapped, 24 labelled non-overlapping 48dp targets");
        }
        System.out.println("Mill display geometry: 2/2 real JNI bands, no UI/device runtime claimed.");
    }
}
