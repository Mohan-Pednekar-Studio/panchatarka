package com.mohanpednekar.panchatarka;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.ArrayList;
import java.util.List;
import java.nio.charset.StandardCharsets;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.panchatarka.NativeExtraPracticeStoreSmoke.*;

/** Real V2 regional mechanics over the actual JNI host, with independent visible search. */
public final class NativeRegionalPracticeSmoke {
    // Test-only witnesses from the exact neutral engine, not sent to the
    // installed app. Verify each move is in the actual displayed legal set.
    static List<ExtraPracticeWire.Move> tigerWin(String band){
        if(band.equals("beginner"))return List.of(new ExtraPracticeWire.Move(15,16));
        return List.of(new ExtraPracticeWire.Move(20,15),new ExtraPracticeWire.Move(10,16));
    }
    static List<Integer> seedWin(String band){
        return band.equals("beginner")?List.of(0):band.equals("easy")?List.of(1,2):List.of(0,5,2);
    }
    static List<Integer> pathToCentre(int[][] open){
        int[] prev=new int[61];Arrays.fill(prev,-1);prev[0]=0;
        java.util.ArrayDeque<Integer> queue=new java.util.ArrayDeque<>();queue.add(0);
        while(!queue.isEmpty()){
            int i=queue.remove();for(int j:open[i])if(prev[j]<0){prev[j]=i;queue.add(j);}
        }
        List<Integer> p=new ArrayList<>();for(int i=60;i!=0;i=prev[i]){check(prev[i]>=0,"missing route");p.add(0,i);}return p;
    }
    static void verifyTigerGuide(ExtraPracticeBoard b){
        LeapBoardGuide guide=new LeapBoardGuide(b);int[] goats=b.pits();
        check(guide.pointCount()==25,"Tiger guide point count");
        for(int p=0;p<25;p++){
            String occupant=goats[p]>0?goats[p]+(goats[p]==1?" goat":" goats"):ExtraPracticeBoard.contains(b.defender(),p)?"tiger":"empty";
            check(guide.pointAndOccupant(p).endsWith(occupant),"Tiger guide occupant");
            check(guide.pointAndOccupant(p).contains("row "+(p/5+1)+" from top, column "+(p%5+1)+" from left"),"Tiger guide geometry");
            check(guide.connections(p).length>0,"Tiger guide missing links");
            for(int link:guide.connections(p))check(ExtraPracticeBoard.contains(guide.connections(link),p),"Tiger guide link asymmetric");
        }
        for(var move:b.leap.moves())check(goats[move.from]>0&&guide.occupant(move.to).equals("empty")&&ExtraPracticeBoard.contains(guide.connections(move.from),move.to),"Actual Tiger move not represented in guide");
    }
    static void checkRestart(ExtraPracticeSession initial,ExtraPracticeSession actual,HostBackend backend,byte[] startingBytes)throws Exception{
        same(initial,actual);
        check(Arrays.equals(actual.inputs(),new int[0])&&actual.moves().length==0,"Restart retained moves");
        check(actual.board.seed.equals(initial.board.seed)&&actual.board.band.equals(initial.board.band),"Restart changed original identity");
        check(Arrays.equals(startingBytes,backend.read()),"Restart changed canonical starting record or namespace");
    }
    static void tiger(ExtraPracticeWire w,Path root,String band)throws Exception{
        var f=ExtraPracticeWire.Family.TIGER_TRAP;
        HostBackend backend=new HostBackend(Files.createDirectory(root.resolve("tiger-"+band)),f);
        LeapPracticeCoordinator c=new LeapPracticeCoordinator(f,w,new ExtraPracticeStore(f,w,backend));c.reload();
        var initial=c.startNew(band,"42",false).session;byte[] startingBytes=backend.read();
        check(initial.board.leap.points().length==25&&initial.board.pits().length==25&&initial.board.defender().length==2,"tiger piles and topology");
        verifyTigerGuide(initial.board);List<ExtraPracticeWire.Move> path=tigerWin(band);check(path!=null&&!path.isEmpty(),"no actual winning tactic");
        var first=path.get(0);backend.failBeforeRename=true;reject(()->c.hop(first.from,first.to),"failed commit");backend.failBeforeRename=false;
        check(c.snapshot().status==LeapPracticeCoordinator.Status.NEEDS_RELOAD,"failed transaction adopted");same(initial,c.reload().session);
        if(path.size()>1){c.hop(first.from,first.to);var partial=c.snapshot().session;byte[] changed=backend.read();
            reject(()->c.restart(false),"unconfirmed restart");same(partial,c.snapshot().session);check(Arrays.equals(changed,backend.read()),"unconfirmed restart wrote");
            checkRestart(initial,c.restart(true).session,backend,startingBytes);same(initial,c.reload().session);}
        for(var move:path){check(c.snapshot().canPlay(move.from,move.to),"actual move disappeared");c.hop(move.from,move.to);verifyTigerGuide(c.snapshot().session.board);}
        check(c.snapshot().session.board.solved()&&!c.snapshot().canUndo(),"tiger terminal");same(c.snapshot().session,c.reload().session);verifyTigerGuide(c.snapshot().session.board);
        var solved=c.snapshot().session;byte[] completed=backend.read();reject(()->c.restart(false),"unconfirmed solved restart");same(solved,c.snapshot().session);check(Arrays.equals(completed,backend.read()),"unconfirmed solved restart wrote");
        checkRestart(initial,c.restart(true).session,backend,startingBytes);checkRestart(initial,c.reload().session,backend,startingBytes);verifyTigerGuide(c.snapshot().session.board);
        System.out.println("Bagh Bandi "+band+": actual winning path "+path.size()+" moves, durable replay");
    }
    static void seed(ExtraPracticeWire w,Path root,String band)throws Exception{
        var f=ExtraPracticeWire.Family.SEED_CAPTURE;
        HostBackend backend=new HostBackend(Files.createDirectory(root.resolve("seed-"+band)),f);
        TacticalPracticeCoordinator c=new TacticalPracticeCoordinator(f,w,new ExtraPracticeStore(f,w,backend));c.reload();
        var initial=c.startNew(band,"1",false).session;byte[] startingBytes=backend.read();
        check(initial.board.pits().length==12&&initial.board.target>=3,"real seed board");
        List<Integer> path=seedWin(band);check(path!=null&&!path.isEmpty(),"no actual winning tactic");
        reject(()->c.play(6),"opponent pit");same(initial,c.snapshot().session);
        if(path.size()>1){c.play(path.get(0));same(initial,c.undo().session);c.play(path.get(0));
            var partial=c.snapshot().session;byte[] changed=backend.read();reject(()->c.restart(false),"unconfirmed restart");same(partial,c.snapshot().session);check(Arrays.equals(changed,backend.read()),"unconfirmed restart wrote");
            checkRestart(initial,c.restart(true).session,backend,startingBytes);checkRestart(initial,c.reload().session,backend,startingBytes);}
        for(int point:path){check(c.snapshot().canPlay(point),"actual legal point unavailable");c.play(point);}
        check(c.snapshot().session.board.solved()&&c.snapshot().session.board.collected>=c.snapshot().session.board.target,"seed terminal");
        same(c.snapshot().session,c.reload().session);
        var solved=c.snapshot().session;byte[] completed=backend.read();reject(()->c.restart(false),"unconfirmed solved restart");same(solved,c.snapshot().session);check(Arrays.equals(completed,backend.read()),"unconfirmed solved restart wrote");
        checkRestart(initial,c.restart(true).session,backend,startingBytes);checkRestart(initial,c.reload().session,backend,startingBytes);
        System.out.println("Vai Lung Thlan "+band+": actual target and winning path "+path.size()+", durable replay");
    }
    static void maze(ExtraPracticeWire w,Path root)throws Exception{
        var f=ExtraPracticeWire.Family.RING_MAZE;
        HostBackend backend=new HostBackend(Files.createDirectory(root.resolve("maze")),f);
        TacticalPracticeCoordinator c=new TacticalPracticeCoordinator(f,w,new ExtraPracticeStore(f,w,backend));c.reload();
        var initial=c.startNew("beginner","1",false).session;byte[] startingBytes=backend.read();check(!f.supports("easy"),"artificial maze band");
        List<Integer> path=pathToCentre(initial.board.lines());check(path.size()>=2,"invalid path");
        reject(()->c.play(60),"closed shortcut");same(initial,c.snapshot().session);
        c.play(path.get(0));check(c.snapshot().session.inputs().length==1,"input missing");
        c.play(0);same(initial,c.snapshot().session); // explicit backtrack, not a new entered cell
        c.play(path.get(0));same(initial,c.undo().session);
        c.play(path.get(0));var partial=c.snapshot().session;byte[] changed=backend.read();reject(()->c.restart(false),"unconfirmed restart");same(partial,c.snapshot().session);check(Arrays.equals(changed,backend.read()),"unconfirmed restart wrote");
        backend.failBeforeRename=true;reject(()->c.restart(true),"restart commit failure");backend.failBeforeRename=false;
        check(c.snapshot().status==TacticalPracticeCoordinator.Status.NEEDS_RELOAD,"failed restart adopted");same(partial,c.reload().session);
        checkRestart(initial,c.restart(true).session,backend,startingBytes);checkRestart(initial,c.reload().session,backend,startingBytes);
        for(int point:path){check(c.snapshot().canPlay(point),"actual legal point unavailable");c.play(point);}
        var finished=c.snapshot().session;check(finished.board.solved()&&finished.inputs().length==path.size(),"centre not reached");
        same(finished,c.reload().session);
        check(Arrays.equals(ExtraPracticeRecord.from(finished).encode(),backend.read()),"persisted path not canonical");
        byte[] completed=backend.read();reject(()->c.restart(false),"unconfirmed solved restart");same(finished,c.snapshot().session);check(Arrays.equals(completed,backend.read()),"unconfirmed solved restart wrote");
        checkRestart(initial,c.restart(true).session,backend,startingBytes);checkRestart(initial,c.reload().session,backend,startingBytes);
        System.out.println("Chakravyuha beginner: "+path.size()+" actual open passages, backtrack/undo/replay and centre solved");
    }
    static String generated(String family,String band,String root){
        return new String(PuzzleMechanicsNative.handlePracticeV2(("{\"schemaVersion\":2,\"operation\":\"generate\",\"family\":\""+family+"\",\"recipeVersion\":1,\"difficulty\":\""+band+"\",\"seed\":\""+root+"\"}").getBytes(StandardCharsets.UTF_8)),StandardCharsets.UTF_8);
    }
    static void adversarial(ExtraPracticeWire w)throws Exception{
        var tiger=ExtraPracticeWire.Family.TIGER_TRAP;
        String t=generated("tigerTrap","beginner","42");
        // A goat stack outside the physical limits cannot be displayed.
        org.json.JSONObject badTiger=new org.json.JSONObject(t);
        badTiger.getJSONObject("tiger").getJSONArray("goats").put(0,6);
        reject(()->new ExtraPracticeWire(input->badTiger.toString().getBytes(StandardCharsets.UTF_8)).generate(tiger,"beginner","42"),"bad goat pile");
        var seed=ExtraPracticeWire.Family.SEED_CAPTURE;
        org.json.JSONObject badSeed=new org.json.JSONObject(generated("seedCapture","beginner","1"));
        badSeed.getJSONObject("seedCapture").getJSONArray("seeds").put(0,61);
        reject(()->new ExtraPracticeWire(input->badSeed.toString().getBytes(StandardCharsets.UTF_8)).generate(seed,"beginner","1"),"bad seed population");
        var maze=ExtraPracticeWire.Family.RING_MAZE;
        org.json.JSONObject badMaze=new org.json.JSONObject(generated("ringMaze","beginner","1"));
        badMaze.getJSONObject("maze").getJSONArray("open").getJSONArray(0).put(0,60);
        reject(()->new ExtraPracticeWire(input->badMaze.toString().getBytes(StandardCharsets.UTF_8)).generate(maze,"beginner","1"),"invalid non-adjacent passage");
        reject(()->w.tactical(maze,"beginner","1",new int[]{1,1}),"duplicate path");
        reject(()->w.tactical(maze,"beginner","1",new int[]{0}),"entrance in encoded path");
        reject(()->w.generate(maze,"easy","1"),"unadmitted maze level");
    }
    static void rules(){
        var keys=new java.util.HashSet<String>();
        for(var f:ExtraPracticeWire.Family.values()){
            if(!RegionalPracticeRules.supports(f)){check(!f.wire.equals("tigerTrap")&&!f.wire.equals("seedCapture")&&!f.wire.equals("ringMaze"),"Missing regional rules");continue;}
            check(keys.add(RegionalPracticeRules.seenKey(f)),"Rules namespace collided");
            String text=RegionalPracticeRules.instructions(f);
            check(text.contains("Untimed local practice")&&text.contains("Restart restores this same board"),"Missing common rules");
            if(f==ExtraPracticeWire.Family.TIGER_TRAP)check(text.contains("automatically replies")&&text.contains("taking one goat")&&text.contains("Trap both tigers"),"Tiger rule mismatch");
            if(f==ExtraPracticeWire.Family.SEED_CAPTURE)check(text.contains("your pits 1 to 6, then opponent pits 1 to 6")&&text.contains("automatically chooses a pit")&&text.contains("exactly one seed"),"Seed rule mismatch");
            if(f==ExtraPracticeWire.Family.RING_MAZE)check(text.contains("open passage")&&text.contains("centre")&&text.contains("previous cell"),"Maze rule mismatch");
        }
        check(keys.size()==3,"Only regional rules may use this marker");
    }
    public static void main(String[] args)throws Exception{
        Path root=Files.createTempDirectory("pancha-regional-host-");try{
            ExtraPracticeWire w=new ExtraPracticeWire();rules();
            for(String b:new String[]{"beginner","easy"})tiger(w,root,b);
            for(String b:new String[]{"beginner","easy","medium"})seed(w,root,b);
            maze(w,root);adversarial(w);
            System.out.println("6/6 actual regional JNI routes, same-board confirmed restart, isolated rules, host only");
        }finally{try(var walk=Files.walk(root)){for(Path p:walk.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(p);}}
    }
}
