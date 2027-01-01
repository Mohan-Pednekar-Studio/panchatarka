package com.mohanpednekar.panchatarka;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;

/** Actual host JNI and durable session proof. Winning fixtures are test-only
 * seed-42 witnesses obtained from the existing protected neutral engine. */
public final class NativeLeapPracticeSmoke {
    private static void check(boolean condition,String message){if(!condition)throw new AssertionError(message);}
    interface Checked{void run()throws Exception;}
    private static void reject(Checked action)throws Exception{
        try{action.run();}catch(IllegalArgumentException|IllegalStateException|java.io.IOException expected){return;}
        throw new AssertionError("Unexpected accepted invalid input");
    }
    private static final String[][] WINNING={
        {"5:1,1:3,3:15","1:2,2:5,5:3","9:10,15:17,17:13,7:11,11:0,0:12"},
        {"7:18,18:12","0:8,11:17","10:13,8:0,4:0,0:13"},
        {"11:21","8:14,2:4","7:5,19:14,2:4"}
    };
    /** Actual engine projection is the only board input, including geometry
     * and stone occupancy after moves. These connections describe the drawing,
     * not an alternate tactical rule engine. */
    private static void verifyGuide(ExtraPracticeBoard board){
        LeapBoardGuide guide=new LeapBoardGuide(board);
        check(guide.pointCount()==board.family.pointCount(),"Guide missed a board point");
        int[][] points=board.leap.points();
        for(int point=0;point<guide.pointCount();point++){
            String occupant=ExtraPracticeBoard.contains(board.player(),point)?"your stone":
                ExtraPracticeBoard.contains(board.defender(),point)?"opposing stone":"empty";
            String label=guide.pointAndOccupant(point);
            check(label.startsWith("Point "+(point+1)+", ")&&label.endsWith(occupant),"Point identity/occupancy mismatch");
            check(guide.describe(point).startsWith(label+". Drawn connections to points "),"Guide and move labels diverged");
            check(!guide.describe(point).contains("hint")&&!guide.describe(point).contains("solution"),"Non-public answer in guide");
            int[] links=guide.connections(point);
            check(links.length>0,"Guide omitted drawing links");
            for(int link:links)check(link!=point&&ExtraPracticeBoard.contains(guide.connections(link),point),"Asymmetric drawing link");
            if(board.family==ExtraPracticeWire.Family.PRETWA&&point>0){
                int ring=(point-1)/6;
                check(Math.abs(Math.hypot(points[point][0],points[point][1])-board.leap.rings()[ring])<=2,"Wrong labelled ring geometry");
                check(label.contains(new String[]{"inner ring","middle ring","outer ring"}[ring]),"Wrong ring label");
            }else if(board.family==ExtraPracticeWire.Family.DASH_GUTI&&point>0&&point<19){
                check(label.contains(points[point][1]<0?"top triangle":"bottom triangle"),"Triangle label contradicts drawing");
            }else if(board.family==ExtraPracticeWire.Family.TERHUCHU){
                check(label.contains("row "+(point/5+1)+" from top, column "+(point%5+1)+" from left"),"Wrong grid label");
                check(points[point][0]==points[point%5][0]&&points[point][1]==points[point/5*5][1],"Grid label not backed by geometry");
            }
        }
        if(board.family==ExtraPracticeWire.Family.PRETWA){
            check(Arrays.equals(guide.connections(0),new int[]{1,2,3,4,5,6}),"Pretwa centre spokes");
            check(Arrays.equals(guide.connections(13),new int[]{7,14,18}),"Pretwa ring wrap and radial links");
            check(guide.pointAndOccupant(13).contains("outer ring, 12 o’clock"),"Pretwa clock direction");
        }else if(board.family==ExtraPracticeWire.Family.DASH_GUTI){
            check(Arrays.equals(guide.connections(0),new int[]{7,8,9,16,17,18,19,20}),"Dash Guti centre and cross line");
            check(Arrays.equals(guide.connections(1),new int[]{2,4}),"Dash Guti top outer left");
            check(guide.pointAndOccupant(19).contains("left cross-line end"),"Dash Guti lateral label");
        }else{
            check(Arrays.equals(guide.connections(12),new int[]{6,7,8,11,13,16,17,18}),"Terhüchü centre row/column/diagonal links");
        }
        // The legal moves remain the authoritative engine projection; each is
        // annotated with the same labels and correct current occupant.
        for(ExtraPracticeWire.Move move:board.leap.moves()){
            check(guide.pointAndOccupant(move.from).endsWith("your stone")&&guide.pointAndOccupant(move.to).endsWith("empty"),"Legal control not described by public board");
            boolean reachable=ExtraPracticeBoard.contains(guide.connections(move.from),move.to);
            for(int adjacent:guide.connections(move.from))reachable|=ExtraPracticeBoard.contains(guide.connections(adjacent),move.to);
            check(reachable,"Engine step/leap not represented by public drawing links");
        }
    }
    public static void main(String[] args)throws Exception{
        Path root=Files.createTempDirectory("pancha-leap-host-");
        ExtraPracticeWire wire=new ExtraPracticeWire();int routes=0;
        ExtraPracticeWire.Family[] families={ExtraPracticeWire.Family.PRETWA,ExtraPracticeWire.Family.DASH_GUTI,ExtraPracticeWire.Family.TERHUCHU};
        String[] bands={"beginner","easy","medium"};
        try{
            for(int f=0;f<families.length;f++)for(int b=0;b<bands.length;b++){
                ExtraPracticeWire.Family family=families[f];String band=bands[b];
                Path dir=Files.createDirectory(root.resolve(family.wire+"-"+band));
                NativeExtraPracticeStoreSmoke.HostBackend backend=new NativeExtraPracticeStoreSmoke.HostBackend(dir,family);
                ExtraPracticeStore store=new ExtraPracticeStore(family,wire,backend);
                LeapPracticeCoordinator coordinator=new LeapPracticeCoordinator(family,wire,store);
                check(coordinator.reload().status==LeapPracticeCoordinator.Status.MISSING,"Confirmed missing");
                LeapPracticeCoordinator.ViewState initial=coordinator.startNew(band,"42",false);
                check(initial.session.board.leap.points().length==family.pointCount(),"Actual board geometry");
                verifyGuide(initial.session.board);
                check(initial.session.board.playing()&&initial.session.moves().length==0,"Playable root");
                ExtraPracticeRecord start=ExtraPracticeRecord.from(initial.session);
                check(start.equals(ExtraPracticeRecord.decode(family,start.encode())),"Exact canonical root");
                for(ExtraPracticeWire.Family other:ExtraPracticeWire.Family.values())if(other!=family)
                    reject(()->ExtraPracticeRecord.decode(other,start.encode()));
                reject(()->coordinator.hop(-1,0));
                check(start.equals(ExtraPracticeRecord.from(coordinator.snapshot().session)),"Bad hop changed state");
                String[] hops=WINNING[f][b].split(",");
                String[] first=hops[0].split(":");int from=Integer.parseInt(first[0]),to=Integer.parseInt(first[1]);
                check(initial.canPlay(from,to),"Actual legal first hop");
                // Failure-before-rename leaves exact root revision; a readback is mandatory.
                backend.failBeforeRename=true;reject(()->coordinator.hop(from,to));backend.failBeforeRename=false;
                check(coordinator.snapshot().status==LeapPracticeCoordinator.Status.NEEDS_RELOAD,"Uncertain commit adopted");
                check(start.equals(ExtraPracticeRecord.from(coordinator.reload().session)),"Failed hop altered file");
                LeapPracticeCoordinator.ViewState changed=coordinator.hop(from,to);
                check(changed.session.moves().length==1,"Typed move not committed");
                verifyGuide(changed.session.board);
                ExtraPracticeRecord after=ExtraPracticeRecord.from(changed.session);
                check(after.equals(ExtraPracticeRecord.decode(family,after.encode())),"Exact typed move record");
                check(after.equals(ExtraPracticeRecord.from(coordinator.reload().session)),"Recreated coordinator lost remainder");
                verifyGuide(coordinator.snapshot().session.board);
                if(!changed.session.board.solved()){
                    check(coordinator.snapshot().canUndo(),"Undo unavailable");
                    check(start.equals(ExtraPracticeRecord.from(coordinator.undo().session)),"Undo not exact");
                    coordinator.hop(from,to);
                }
                for(int i=1;i<hops.length;i++){
                    String[] pair=hops[i].split(":");int a=Integer.parseInt(pair[0]),z=Integer.parseInt(pair[1]);
                    check(coordinator.snapshot().canPlay(a,z),"Actual continued hop unavailable");
                    coordinator.hop(a,z);
                }
                check(coordinator.snapshot().session.board.solved(),"Known winning route did not terminate");
                verifyGuide(coordinator.snapshot().session.board);
                check(!coordinator.snapshot().canUndo()&&!coordinator.snapshot().canPlay(from,to),"Won game remained mutable");
                ExtraPracticeRecord solved=ExtraPracticeRecord.from(coordinator.reload().session);
                check(solved.moves().length==hops.length&&Arrays.equals(solved.encode(),backend.read()),"Terminal durable replay");
                routes++;System.out.println(family.wire+" "+band+": actual geometry/point guide, typed legal hops, committed replay, undo, recovery and terminal solve passed");
            }
            check(routes==9,"Not all capture routes tested");
            System.out.println("Leap practice 9/9 actual JNI routes, host storage and terminal replay passed; no physical device claim.");
        }finally{
            try(java.util.stream.Stream<Path> paths=Files.walk(root)){
                for(Path path:(Iterable<Path>)paths.sorted(java.util.Comparator.reverseOrder())::iterator)Files.delete(path);
            }
        }
    }
}
