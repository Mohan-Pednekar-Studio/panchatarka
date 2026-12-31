package com.mohanpednekar.panchatarka;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import static com.mohanpednekar.panchatarka.NativeExtraPracticeStoreSmoke.*;

/** Drives the exact worker coordinator used by the ordinary Relay Activity.
 * Host-only atomic rename is not Android AtomicFile/runtime proof.
 */
public final class NativeTacticalPracticeCoordinatorSmoke {
    static TacticalPracticeCoordinator make(ExtraPracticeWire.Family family,ExtraPracticeWire wire,HostBackend backend) {
        return new TacticalPracticeCoordinator(family,wire,new ExtraPracticeStore(family,wire,backend));
    }
    static int[] terminalPath(ExtraPracticeSession start,boolean win) throws Exception {
        for(int point:start.board.legal()) {
            ExtraPracticeSession first=start.play(point);
            if(!first.board.playing()&&first.board.solved()==win) return new int[]{point};
            if(first.board.playing()) for(int follow:first.board.legal()) {
                ExtraPracticeSession second=first.play(follow);
                if(!second.board.playing()&&second.board.solved()==win) return new int[]{point,follow};
            }
        }
        throw new AssertionError("No actual terminal path (win="+win+")");
    }
    static void follow(TacticalPracticeCoordinator c,int[] inputs) throws Exception {
        for(int input:inputs) {
            check(c.snapshot().canPlay(input),"Actual exposed legal input not playable");
            c.play(input);
        }
    }
    public static void main(String[] args) throws Exception {
        Path dir=Files.createTempDirectory("pancha-tactical-coordinator-");
        try {
            ExtraPracticeWire wire=new ExtraPracticeWire();
            HostBackend relay=new HostBackend(dir,ExtraPracticeWire.Family.RELAY);
            HostBackend mill=new HostBackend(dir,ExtraPracticeWire.Family.MILL);
            reject(()->new TacticalPracticeCoordinator(ExtraPracticeWire.Family.RELAY,wire,
                new ExtraPracticeStore(ExtraPracticeWire.Family.MILL,wire,mill)),"Wrong family store accepted");
            reject(()->new TacticalPracticeCoordinator(ExtraPracticeWire.Family.KNIGHT,wire,
                new ExtraPracticeStore(ExtraPracticeWire.Family.KNIGHT,wire,mill)),"Numeric family admitted");
            int tested=0;
            for(ExtraPracticeWire.Family family:new ExtraPracticeWire.Family[]{ExtraPracticeWire.Family.RELAY,ExtraPracticeWire.Family.MILL}) {
                HostBackend backend=family==ExtraPracticeWire.Family.RELAY?relay:mill;
                HostBackend other=family==ExtraPracticeWire.Family.RELAY?mill:relay;
                for(String band:new String[]{"beginner","easy"}) {
                    byte[] otherBytes=other.read();
                    ExtraPracticeSession initial=NativeExtraPracticeSmoke.find(wire,family,band);
                    TacticalPracticeCoordinator c=make(family,wire,backend);
                    reject(()->c.startNew(band,initial.board.seed,true),"Unloaded creation accepted");
                    TacticalPracticeCoordinator.ViewState before=c.reload();
                    if(before.needsReplacementConfirmation())
                        reject(()->c.startNew(band,initial.board.seed,false),"Implicit replacement accepted");
                    c.startNew(band,initial.board.seed,before.needsReplacementConfirmation());
                    same(c.snapshot().session,initial);
                    check(!c.snapshot().canUndo(),"Empty undo admitted");
                    int writes=backend.writes;reject(()->c.play(-1),"Illegal move accepted");
                    reject(c::undo,"Empty undo accepted");check(backend.writes==writes,"Invalid action wrote");
                    int[] loss=terminalPath(initial,false),win=terminalPath(initial,true);
                    follow(c,loss);check(!c.snapshot().session.board.playing()&&!c.snapshot().session.board.solved(),"Not actual failure");
                    check(c.snapshot().canUndo(),"Failed board must allow undo");
                    reject(()->c.play(0),"Post-failure play accepted");
                    // Recreated screen must recover the same accepted history and allow undo of failure.
                    TacticalPracticeCoordinator resumed=make(family,wire,backend);
                    same(c.snapshot().session,resumed.reload().session);
                    while(resumed.snapshot().canUndo()) resumed.undo();
                    same(initial,resumed.snapshot().session);
                    follow(resumed,win);
                    check(resumed.snapshot().session.board.solved()&&!resumed.snapshot().canUndo(),"Won board not frozen");
                    reject(resumed::undo,"Solved undo accepted");
                    same(resumed.snapshot().session,make(family,wire,backend).reload().session);
                    check(Arrays.equals(otherBytes,other.read()),"Tactical family changed another family");
                    tested++;
                    System.out.println(family.wire+" "+band+": visible legal inputs, failure/relaunch/undo, real terminal win, isolation passed");
                }
            }
            // A fresh transaction against an actually committed exact relay root, then stale writer and uncertain durable undo.
            ExtraPracticeSession seed=NativeExtraPracticeSmoke.find(wire,ExtraPracticeWire.Family.RELAY,"beginner");
            TacticalPracticeCoordinator c=make(ExtraPracticeWire.Family.RELAY,wire,relay);
            c.reload();c.startNew("beginner",seed.board.seed,true);
            TacticalPracticeCoordinator stale=make(ExtraPracticeWire.Family.RELAY,wire,relay);stale.reload();
            int wrong=terminalPath(seed,false)[0];c.play(wrong);
            byte[] failed=relay.read();reject(()->stale.play(wrong),"Stale tactical input adopted");
            check(stale.snapshot().status==TacticalPracticeCoordinator.Status.NEEDS_RELOAD&&Arrays.equals(failed,relay.read()),
                "Stale CAS not fenced");
            relay.failAfterRename=true;reject(c::undo,"Uncertain undo adopted");relay.failAfterRename=false;
            check(c.snapshot().status==TacticalPracticeCoordinator.Status.NEEDS_RELOAD,"Uncertain undo stale state visible");
            reject(()->c.startNew("beginner",seed.board.seed,true),"Uncertain outcome replaced");
            same(seed,c.reload().session);
            relay.put(new byte[]{1,2,3});
            check(c.reload().status==TacticalPracticeCoordinator.Status.MALFORMED,"Malformed recovery unavailable");
            reject(()->c.startNew("beginner",seed.board.seed,false),"Malformed auto replacement");
            check(Arrays.equals(relay.read(),new byte[]{1,2,3}),"Malformed bytes overwritten");
            c.startNew("beginner",seed.board.seed,true);same(seed,c.snapshot().session);
            TacticalPracticeCoordinator unavailable=make(ExtraPracticeWire.Family.RELAY,new ExtraPracticeWire(req->null),relay);
            byte[] preserved=relay.read();reject(unavailable::reload,"Unavailable engine adopted");
            check(!unavailable.snapshot().canStart()&&Arrays.equals(preserved,relay.read()),"Unavailable engine permits write");
            System.out.println("Tactical coordinator: "+tested+"/4 real JNI routes, actual replay/undo, stale CAS and uncertain-commit recovery passed; no Android UI runtime claimed.");
        } finally {
            try(var files=Files.walk(dir)) { for(Path p:files.sorted(java.util.Comparator.reverseOrder()).toList()) Files.deleteIfExists(p); }
        }
    }
}
