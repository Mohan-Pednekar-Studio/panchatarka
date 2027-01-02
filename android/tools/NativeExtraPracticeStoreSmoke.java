package com.mohanpednekar.panchatarka;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.channels.FileChannel;
import java.nio.ByteBuffer;
import java.nio.file.StandardOpenOption;
import java.util.Arrays;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

public final class NativeExtraPracticeStoreSmoke {
    interface Checked { void run() throws Exception; }
    static void check(boolean value,String message) { if(!value) throw new AssertionError(message); }
    static void reject(Checked action,String message) throws Exception {
        try { action.run(); } catch(IOException|IllegalArgumentException|IllegalStateException expected) { return; }
        throw new AssertionError(message);
    }
    static final class HostBackend implements ExtraPracticeStore.Backend {
        final Path path;
        boolean failRead, failBeforeRename, failAfterRename, noWrite, failVerification;
        int writes;
        HostBackend(Path directory,ExtraPracticeWire.Family family) {
            path=directory.resolve(ExtraPracticeRecord.storageName(family));
        }
        @Override public byte[] read() throws IOException {
            if(failRead) throw new IOException("Injected read failure");
            if(!Files.exists(path)) return null;
            return Files.readAllBytes(path);
        }
        @Override public void write(byte[] data) throws IOException {
            writes++;
            if(noWrite) return;
            Path pending=path.resolveSibling(path.getFileName()+".pending");
            try {
                try(FileChannel file=FileChannel.open(pending,StandardOpenOption.CREATE_NEW,StandardOpenOption.WRITE)) {
                    ByteBuffer buffer=ByteBuffer.wrap(data);
                    while(buffer.hasRemaining()) file.write(buffer);
                    file.force(true);
                }
                if(failBeforeRename) throw new IOException("Injected failure before rename");
                Files.move(pending,path,StandardCopyOption.ATOMIC_MOVE,StandardCopyOption.REPLACE_EXISTING);
                if(failVerification) failRead=true;
                if(failAfterRename) throw new IOException("Injected error after atomic rename");
            } finally { Files.deleteIfExists(pending); }
        }
        void put(byte[] bytes) throws IOException { Files.write(path,bytes); }
    }
    static ExtraPracticeSession edit(ExtraPracticeSession initial,int direction) throws Exception {
        if(initial.board.family.numeric) {
            Integer[] entries=initial.entries();
            for(int i=0;i<entries.length;i++) if(entries[i]==null) return initial.edit(i,initial.board.symbols()[direction]);
            throw new AssertionError("No editable position");
        }
        int[] legal=initial.board.legal();
        return initial.play(legal[Math.min(direction,legal.length-1)]);
    }
    static void same(ExtraPracticeSession a,ExtraPracticeSession b) {
        check(a.board.sameVisibleState(b.board)&&ExtraPracticeRecord.from(a).equals(ExtraPracticeRecord.from(b)),
            "Restored state differs");
    }
    static void race(ExtraPracticeStore one,ExtraPracticeStore two,ExtraPracticeSession a,ExtraPracticeSession b) throws Exception {
        ExtraPracticeStore.Observation x=one.load(), y=two.load();
        CountDownLatch ready=new CountDownLatch(2), start=new CountDownLatch(1);
        AtomicInteger success=new AtomicInteger(), conflict=new AtomicInteger();
        AtomicReference<Throwable> unexpected=new AtomicReference<>();
        Runnable first=()->runRace(one,x,a,ready,start,success,conflict,unexpected);
        Runnable second=()->runRace(two,y,b,ready,start,success,conflict,unexpected);
        Thread t1=new Thread(first), t2=new Thread(second); t1.start();t2.start();
        ready.await();start.countDown();t1.join();t2.join();
        if(unexpected.get()!=null) throw new AssertionError(unexpected.get());
        check(success.get()==1&&conflict.get()==1,"CAS race did not reject one stale writer");
        ExtraPracticeSession actual=one.load().session;
        check(ExtraPracticeRecord.from(actual).equals(ExtraPracticeRecord.from(a)) ||
              ExtraPracticeRecord.from(actual).equals(ExtraPracticeRecord.from(b)),"Unexpected race winner");
    }
    static void runRace(ExtraPracticeStore store,ExtraPracticeStore.Observation expected,ExtraPracticeSession candidate,
                        CountDownLatch ready,CountDownLatch start,AtomicInteger success,AtomicInteger conflict,
                        AtomicReference<Throwable> unexpected) {
        try { ready.countDown(); start.await(); store.commitProgress(expected,candidate); success.incrementAndGet(); }
        catch(IOException stale) { conflict.incrementAndGet(); }
        catch(Throwable other) { unexpected.set(other); }
    }
    public static void main(String[] args) throws Exception {
        Path root=Files.createTempDirectory("pancha-v2-atomic-host-");
        try {
            ExtraPracticeWire wire=new ExtraPracticeWire(); int routes=0;
            for(ExtraPracticeWire.Family family:ExtraPracticeWire.Family.values()) {
                if(family.typedMoves()||family==ExtraPracticeWire.Family.SEED_CAPTURE||family==ExtraPracticeWire.Family.RING_MAZE) continue; // dedicated capture and regional host proofs
                for(String band:new String[]{"beginner","easy","medium","hard","expert"}) {
                    if(!family.supports(band)) continue;
                    Path directory=Files.createDirectory(root.resolve(family.wire+"-"+band));
                    HostBackend backend=new HostBackend(directory,family);
                    ExtraPracticeStore store=new ExtraPracticeStore(family,wire,backend);
                    // The record harness already proves that root 42 advances to
                    // this accepted hard Knight seed. Reuse it rather than re-run
                    // the expensive calibrated root search for a storage-only test.
                    ExtraPracticeSession initial=family==ExtraPracticeWire.Family.KNIGHT&&"hard".equals(band)
                        ? ExtraPracticeSession.generate(wire,family,band,"3388057563261382220")
                        : NativeExtraPracticeSmoke.find(wire,family,band);
                    ExtraPracticeStore.Observation empty=store.load();
                    check(empty.status==ExtraPracticeStore.Status.MISSING&&empty.session==null,"Absence not confirmed");
                    ExtraPracticeSession changed=edit(initial,0);
                    boolean faults=family==ExtraPracticeWire.Family.MAGIC&&"beginner".equals(band);
                    if(faults) {
                        ExtraPracticeStore.Observation first=empty;
                        reject(()->store.startNew(first,changed),"Noninitial state adopted as new");
                        check(!Files.exists(backend.path),"Rejected creation wrote bytes");
                        empty=store.load();
                    }
                    ExtraPracticeStore.Observation saved=store.startNew(empty,initial);
                    same(initial,saved.session);
                    if(faults) same(initial,store.load().session);
                    ExtraPracticeStore.Observation stale=faults?store.load():null, adopted=store.commitProgress(saved,changed);
                    same(changed,adopted.session);same(changed,store.load().session);
                    if(!faults) {
                        if(family==ExtraPracticeWire.Family.MILL&&"easy".equals(band)) {
                            String point=Integer.toString(initial.board.legal()[0]);
                            byte[] illegal=NativeExtraPracticeSmoke.changeLine(backend.read(),6,point+","+point);
                            backend.put(illegal); reject(store::load,"Checksummed repeated occupied mill point considered replaceable");
                            check(Arrays.equals(illegal,backend.read()),"Illegal history changed bytes");
                        }
                        routes++;
                        System.out.println(family.wire+" "+band+" durable host round trip passed");
                        continue;
                    }
                    reject(()->store.commitProgress(stale,initial),"Stale writer overwrote changed practice");
                    check(Arrays.equals(backend.read(),ExtraPracticeRecord.from(changed).encode()),"Stale write altered bytes");

                    // An error before atomic rename preserves old bytes and revokes this observation.
                    backend.failBeforeRename=true;
                    ExtraPracticeStore.Observation beforeError=store.load();
                    reject(()->store.commitProgress(beforeError,initial),"Before-rename error adopted");
                    backend.failBeforeRename=false;
                    same(changed,store.load().session);
                    reject(()->store.commitProgress(beforeError,initial),"Failed observation reused");
                    // Commit that physically finished but returned error cannot be adopted until reload.
                    backend.failAfterRename=true;
                    ExtraPracticeStore.Observation afterError=store.load();
                    reject(()->store.commitProgress(afterError,initial),"After-rename error adopted");
                    backend.failAfterRename=false;
                    same(initial,store.load().session);
                    reject(()->store.commitProgress(afterError,changed),"Uncertain observation reused");
                    backend.noWrite=true;
                    ExtraPracticeStore.Observation silent=store.load();
                    reject(()->store.commitProgress(silent,changed),"Silent platform write failure adopted");
                    backend.noWrite=false;same(initial,store.load().session);
                    backend.failVerification=true;
                    reject(()->store.commitProgress(store.load(),changed),"Unverified commit adopted");
                    backend.failVerification=false; backend.failRead=false;same(changed,store.load().session);

                    byte[] corruption={1,2,3};backend.put(corruption);
                    ExtraPracticeStore.Observation malformed=store.load();
                    check(malformed.status==ExtraPracticeStore.Status.MALFORMED&&malformed.session==null,"Corruption adopted");
                    reject(()->store.startNew(malformed,initial),"Implicit corruption replacement accepted");
                    backend.put(new byte[]{4,5,6});
                    reject(()->store.replaceMalformed(malformed,initial),"Changed corruption overwritten");
                    check(Arrays.equals(backend.read(),new byte[]{4,5,6}),"Rejected replacement changed bytes");
                    same(initial,store.replaceMalformed(store.load(),initial).session);
                    // Unavailable engine, invalid but checksummed inputs, oversized/unreadable are
                    // not structural-corruption authorizations.
                    byte[] current=backend.read();
                    ExtraPracticeStore unavailable=new ExtraPracticeStore(family,new ExtraPracticeWire(request->null),backend);
                    reject(unavailable::load,"Unavailable engine considered replaceable");
                    check(Arrays.equals(current,backend.read()),"Unavailable engine changed bytes");
                    byte[] invalid=NativeExtraPracticeSmoke.changeLine(current,6,family.numeric?"-":"0,0,0");
                    if(family.numeric) {
                        backend.put(invalid); reject(store::load,"Checksummed wrong geometry considered replaceable");
                        check(Arrays.equals(invalid,backend.read()),"Invalid replay changed bytes");
                    }
                    backend.put(new byte[ExtraPracticeRecord.MAX_BYTES+1]);
                    reject(store::load,"Oversized bytes treated as replaceable");
                    check(backend.read().length==ExtraPracticeRecord.MAX_BYTES+1,"Oversized record altered");
                    backend.put(current);backend.failRead=true;
                    reject(store::load,"Unavailable storage treated as missing");
                    backend.failRead=false;same(initial,store.load().session);

                    if(family==ExtraPracticeWire.Family.MAGIC&&"beginner".equals(band)) {
                        ExtraPracticeStore other=new ExtraPracticeStore(family,wire,new HostBackend(directory,family));
                        ExtraPracticeStore.Observation foreign=other.load();
                        reject(()->store.commitProgress(foreign,changed),"Foreign observation adopted");
                        ExtraPracticeSession differentBand=NativeExtraPracticeSmoke.find(wire,family,"easy");
                        reject(()->store.commitProgress(store.load(),differentBand),"Progress changed difficulty");
                        same(initial,store.load().session);
                        ExtraPracticeStore.Observation savedNew=store.startNew(store.load(),differentBand);
                        same(differentBand,savedNew.session);
                        same(initial,store.startNew(store.load(),initial).session);
                        race(store,other,changed,edit(initial,1));
                    }
                    routes++;
                    System.out.println(family.wire+" "+band+" durable host round trip and failure/CAS matrix passed");
                }
            }
            check(routes==17,"Not all routes tested");
            System.out.println("V2 storage: 17/17 actual JNI routes; real host atomic rename, failure fences, exact CAS/recovery and concurrent serialization passed.");
        } finally {
            try(java.util.stream.Stream<Path> paths=Files.walk(root)) {
                for(Path path:(Iterable<Path>)paths.sorted(java.util.Comparator.reverseOrder())::iterator) Files.delete(path);
            }
        }
    }
}
