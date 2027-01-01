package com.mohanpednekar.panchatarka;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.TreeSet;

/** Describes the public drawing geometry, not game rules or suggested moves.
 * Point numbers are shared by the canvas, the guide and the actual move buttons.
 * Only the engine decides which of those connections can legally be played. */
final class LeapBoardGuide {
    private final ExtraPracticeBoard board;
    private final List<TreeSet<Integer>> links;

    LeapBoardGuide(ExtraPracticeBoard board) {
        if(board==null||board.leap==null)throw new IllegalArgumentException("Missing capture board");
        this.board=board;
        ExtraPracticeBoard.LeapProjection p=board.leap;
        int[][] points=p.points();
        links=new ArrayList<>();
        for(int i=0;i<points.length;i++)links.add(new TreeSet<>());
        // A drawn segment may span several intermediate points. Order the
        // collinear points from its first endpoint and link successive points.
        // Coordinates are rounded by the wire to integers; two units of
        // tolerance accommodate rounding without joining distinct lines.
        for(int[] segment:p.segments()){
            int[] a=points[segment[0]],b=points[segment[1]];
            long dx=(long)b[0]-a[0],dy=(long)b[1]-a[1],length=dx*dx+dy*dy;
            List<Integer> on=new ArrayList<>();
            for(int i=0;i<points.length;i++){
                long x=(long)points[i][0]-a[0],y=(long)points[i][1]-a[1],along=x*dx+y*dy;
                if(along>=0&&along<=length&&Math.abs(x*dy-y*dx)<=2*Math.max(Math.abs(dx),Math.abs(dy)))on.add(i);
            }
            on.sort(Comparator.comparingLong(i->((long)points[i][0]-a[0])*dx+((long)points[i][1]-a[1])*dy));
            for(int i=1;i<on.size();i++)connect(on.get(i-1),on.get(i));
        }
        // Ring geometry is public too. Link consecutive points on each circle
        // in angular order, including the last-to-first curved connection.
        for(int ring:p.rings()){
            List<Integer> on=new ArrayList<>();
            for(int i=0;i<points.length;i++)
                if(Math.abs(Math.hypot(points[i][0],points[i][1])-ring)<=2)on.add(i);
            on.sort(Comparator.comparingDouble(i->Math.atan2(points[i][1],points[i][0])));
            if(on.size()>1)for(int i=0;i<on.size();i++)connect(on.get(i),on.get((i+1)%on.size()));
        }
    }

    private void connect(int a,int b){if(a!=b){links.get(a).add(b);links.get(b).add(a);}}
    int pointCount(){return links.size();}
    int[] connections(int point){return links.get(point).stream().mapToInt(Integer::intValue).toArray();}
    static String pointLabel(ExtraPracticeWire.Family family,int point){
        if(family==null||!family.typedMoves()||point<0||point>=family.pointCount())throw new IllegalArgumentException("Unknown capture point");
        String location;
        if(family==ExtraPracticeWire.Family.PRETWA){
            if(point==0)location="centre";
            else{
                String[] rings={"inner ring","middle ring","outer ring"};
                String[] spokes={"12 o’clock","2 o’clock","4 o’clock","6 o’clock","8 o’clock","10 o’clock"};
                location=rings[(point-1)/6]+", "+spokes[(point-1)%6];
            }
        }else if(family==ExtraPracticeWire.Family.DASH_GUTI){
            if(point==0)location="centre";
            else if(point>=19)location=point==19?"left cross-line end":"right cross-line end";
            else{
                String[] rows={"outer row","middle row","inner row"};
                String[] columns={"left","middle","right"};
                int within=(point-1)%9;
                location=(point<=9?"top triangle, ":"bottom triangle, ")+rows[within/3]+", "+columns[within%3];
            }
        }else location="row "+(point/5+1)+" from top, column "+(point%5+1)+" from left";
        return "Point "+(point+1)+", "+location;
    }
    String occupant(int point){
        if(board.family==ExtraPracticeWire.Family.TIGER_TRAP){
            int goats=board.pits()[point];
            if(goats>0)return goats+(goats==1?" goat":" goats");
            if(ExtraPracticeBoard.contains(board.defender(),point))return "tiger";
            return "empty";
        }
        if(ExtraPracticeBoard.contains(board.player(),point))return "your stone";
        if(ExtraPracticeBoard.contains(board.defender(),point))return "opposing stone";
        return "empty";
    }
    String pointAndOccupant(int point){return pointLabel(board.family,point)+", "+occupant(point);}
    String describe(int point){
        StringBuilder out=new StringBuilder(pointAndOccupant(point));
        int[] neighbours=connections(point);
        if(neighbours.length==0)return out.append(". No drawn connections.").toString();
        out.append(". Drawn connections to points ");
        boolean first=true;
        for(int other:neighbours){
            if(!first)out.append(", ");
            out.append(other+1);first=false;
        }
        return out.append(".").toString();
    }
}
