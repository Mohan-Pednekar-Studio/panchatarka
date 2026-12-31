package com.mohanpednekar.panchatarka;

import java.io.IOException;
import java.util.Arrays;

/** Off-UI-thread local persistence boundary. Never adopt an unverified
 * candidate. All instances share one process lock; no multi-process writer
 * is supported. No storage is opened/created here until the caller requests it.
 */
final class ExtraPracticeStore {
    private static final Object PROCESS_LOCK = new Object();
    interface Backend {
        /** Null means confirmed absence, never unreadable/oversized data. */
        byte[] read() throws IOException;
        /** Write and finish atomically; throwing means outcome is uncertain. */
        void write(byte[] data) throws IOException;
    }
    enum Status { MISSING, MALFORMED, RESTORED }
    static final class Observation {
        final Status status;
        final ExtraPracticeSession session;
        private final ExtraPracticeStore owner;
        private final byte[] bytes;
        private boolean spent;
        private Observation(ExtraPracticeStore owner, byte[] bytes, Status status, ExtraPracticeSession session) {
            this.owner=owner; this.bytes=bytes==null?null:bytes.clone(); this.status=status; this.session=session;
        }
    }

    private final ExtraPracticeWire.Family family;
    private final ExtraPracticeWire wire;
    private final Backend backend;
    ExtraPracticeStore(ExtraPracticeWire.Family family, ExtraPracticeWire wire, Backend backend) {
        if(family==null||wire==null||backend==null) throw new IllegalArgumentException("Missing practice boundary");
        this.family=family; this.wire=wire; this.backend=backend;
    }
    boolean ownsFamily(ExtraPracticeWire.Family expected) { return family==expected; }
    private byte[] readBounded() throws IOException {
        byte[] bytes=backend.read();
        if(bytes!=null&&bytes.length>ExtraPracticeRecord.MAX_BYTES)
            throw new IOException("Extra practice record exceeds bound");
        return bytes==null?null:bytes.clone();
    }

    Observation load() throws Exception {
        synchronized(PROCESS_LOCK) {
            byte[] data=readBounded();
            if(data==null) return new Observation(this,null,Status.MISSING,null);
            final ExtraPracticeRecord record;
            try { record=ExtraPracticeRecord.decode(family,data); }
            catch(IllegalArgumentException malformed) {
                return new Observation(this,data,Status.MALFORMED,null);
            }
            // Engine refusal or unavailability is NOT evidence that the bytes
            // are structurally corrupt. No replacement observation is issued.
            ExtraPracticeSession restored=record.restore(wire);
            return new Observation(this,data,Status.RESTORED,restored);
        }
    }

    Observation commitProgress(Observation expected, ExtraPracticeSession candidate) throws Exception {
        return commit(expected,candidate,Status.RESTORED,false);
    }
    /** Explicit new puzzle selection from a valid record, or first creation. */
    Observation startNew(Observation expected, ExtraPracticeSession initial) throws Exception {
        if(expected==null) throw new IllegalArgumentException("Observed baseline required");
        if(expected.status==Status.MALFORMED) throw new IOException("Explicit malformed-record recovery required");
        return commit(expected,initial,expected.status,true);
    }
    /** An explicit caller decision may replace only the exact structurally
     * malformed snapshot seen in this store. Never automatic or used for
     * an unavailable engine or oversized/unreadable record. */
    Observation replaceMalformed(Observation expected, ExtraPracticeSession initial) throws Exception {
        return commit(expected,initial,Status.MALFORMED,true);
    }

    private Observation commit(Observation expected,ExtraPracticeSession candidate,Status required,boolean initialOnly) throws Exception {
        synchronized(PROCESS_LOCK) {
            if(expected==null||expected.owner!=this||expected.spent||expected.status!=required)
                throw new IOException("Unreconciled extra practice baseline");
            // After any attempted commit the old observation is unusable.
            // A failure (including after atomic rename) requires an exact reload.
            expected.spent=true;
            if(candidate==null||candidate.board.family!=family)
                throw new IllegalArgumentException("Candidate route mismatch");
            ExtraPracticeRecord next=ExtraPracticeRecord.from(candidate);
            if(!initialOnly) {
                ExtraPracticeRecord before=ExtraPracticeRecord.from(expected.session);
                if(before.family!=next.family||before.recipe!=next.recipe||!before.band.equals(next.band)||!before.seed.equals(next.seed))
                    throw new IllegalArgumentException("Candidate changed puzzle identity");
            }
            ExtraPracticeSession verified=initialOnly
                ? ExtraPracticeSession.generate(wire,family,next.band,next.seed)
                : next.restore(wire);
            if(!next.equals(ExtraPracticeRecord.from(verified)))
                throw new IllegalArgumentException("Candidate differs from accepted inputs or initial state");
            if(!candidate.board.sameVisibleState(verified.board))
                throw new IllegalStateException("Candidate differs from authoritative replay");
            // Compare exact observed bytes, not just decoded identity/checksum.
            if(!Arrays.equals(expected.bytes,readBounded())) throw new IOException("Extra practice changed elsewhere");
            byte[] encoded=next.encode();
            backend.write(encoded.clone());
            if(!Arrays.equals(encoded,readBounded())) throw new IOException("Extra practice commit could not be verified");
            return new Observation(this,encoded,Status.RESTORED,verified);
        }
    }
}
