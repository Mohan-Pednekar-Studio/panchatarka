package com.mohanpednekar.panchatarka;

import android.util.AtomicFile;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.IOException;
import java.util.Arrays;
import java.util.Objects;

/** Separate no-backup records; calls serialized by the graph process executor. */
final class GraphPracticeStore {
    private final GraphPracticeTransport.Family family;
    private final File directory;
    private final AtomicFile file;

    GraphPracticeStore(File directory, GraphPracticeTransport.Family family) {
        this.family = Objects.requireNonNull(family);
        this.directory = directory;
        file = directory == null ? null : new AtomicFile(new File(directory, GraphPracticeRecord.storageName(family)));
    }

    static final class Snapshot {
        private final byte[] bytes;
        Snapshot(byte[] bytes) { this.bytes = bytes.clone(); }
        GraphPracticeRecord decode(GraphPracticeTransport.Family family) {
            return GraphPracticeRecord.decode(family, bytes);
        }
        @Override public boolean equals(Object other) {
            return other instanceof Snapshot && Arrays.equals(bytes, ((Snapshot) other).bytes);
        }
        @Override public int hashCode() { return Arrays.hashCode(bytes); }
    }

    private void requireDirectory(boolean write) throws IOException {
        if (file == null || !directory.isDirectory() || !directory.canRead() ||
                (write && !directory.canWrite())) throw new IOException("Private graph directory unavailable");
    }
    private boolean legacyBackupExists() {
        return new File(file.getBaseFile().getPath() + ".bak").exists();
    }
    Snapshot read() throws IOException {
        requireDirectory(false);
        try (FileInputStream stream = file.openRead()) {
            if (legacyBackupExists()) throw new IOException("Graph backup recovery incomplete");
            byte[] bytes = new byte[GraphPracticeRecord.MAX_BYTES + 1];
            int count = 0;
            while (count < bytes.length) {
                int n = stream.read(bytes, count, bytes.length - count);
                if (n < 0) break;
                if (n == 0) throw new IOException("Unexpected empty graph read");
                count += n;
            }
            // Never compare truncated data as an exact corruption snapshot.
            // Oversized/unreadable records cannot be overwritten here.
            if (count > GraphPracticeRecord.MAX_BYTES) throw new IOException("Graph record exceeds bound");
            return new Snapshot(Arrays.copyOf(bytes, count));
        } catch (FileNotFoundException missing) {
            requireDirectory(false);
            if (!PracticeRecovery.isConfirmedMissing(file.getBaseFile().exists(), legacyBackupExists())) {
                throw new IOException("Graph record or recovery backup unavailable", missing);
            }
            return null;
        }
    }
    Snapshot commit(Snapshot expected, GraphPracticeRecord record) throws IOException {
        if (record.family != family) throw new IllegalArgumentException("Wrong graph route");
        requireDirectory(true);
        // Compare all observed raw bytes, including a bounded malformed
        // record. Explicit replacement does not accidentally erase a newer
        // valid or differently corrupted record from another Activity.
        if (!Objects.equals(expected, read())) throw new IOException("Graph practice changed elsewhere");
        Snapshot next = new Snapshot(record.encode());
        FileOutputStream stream = file.startWrite();
        try {
            stream.write(next.bytes); stream.flush(); stream.getFD().sync();
        } catch (IOException | RuntimeException failure) {
            file.failWrite(stream);
            throw failure;
        }
        file.finishWrite(stream);
        if (!next.equals(read())) throw new IOException("Graph commit could not be verified");
        return next;
    }
}
