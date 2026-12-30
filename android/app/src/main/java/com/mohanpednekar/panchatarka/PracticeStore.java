package com.mohanpednekar.panchatarka;

import android.util.AtomicFile;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.IOException;
import java.util.Arrays;
import java.util.Objects;

/**
 * One local practice only, under the app-private no-backup directory.
 * Calls are serialized by the process-wide practice executor, not the Activity.
 */
final class PracticeStore {
    private final AtomicFile file;
    private final File directory;

    PracticeStore(File noBackupDirectory) {
        directory = noBackupDirectory;
        // A failed platform directory lookup must never fall back to a
        // relative path outside the intended private storage.
        file = directory == null ? null : new AtomicFile(new File(directory, "sarvatobhadra-practice-v1"));
    }

    private void requirePrivateDirectory(boolean writing) throws IOException {
        if (file == null || !directory.isDirectory() || !directory.canRead() ||
                (writing && !directory.canWrite())) {
            throw new IOException("Private practice directory unavailable");
        }
    }

    static final class InvalidRecord extends IOException {
        InvalidRecord(String message, Throwable cause) { super(message, cause); }
        InvalidRecord(String message) { super(message); }
    }

    PracticeRecord read() throws IOException {
        requirePrivateDirectory(false);
        // AtomicFile.openRead recovers the last completed version after an
        // interrupted write. Never read a potentially unbounded file.
        try (FileInputStream input = file.openRead()) {
            // API 26 AtomicFile.openRead attempts a backup rename but does not
            // check its result. A surviving legacy backup means recovery is
            // incomplete even if a base stream opened: do not adopt either.
            if (legacyBackupExists()) throw new IOException("Legacy practice backup could not be recovered");
            byte[] data = new byte[PracticeRecord.MAX_BYTES + 1];
            int count = 0;
            while (count < data.length) {
                int n = input.read(data, count, data.length - count);
                if (n < 0) break;
                if (n == 0) throw new IOException("Unexpected empty read");
                count += n;
            }
            if (count > PracticeRecord.MAX_BYTES) throw new InvalidRecord("Record too large");
            try {
                return PracticeRecord.decode(Arrays.copyOf(data, count));
            } catch (IllegalArgumentException malformed) {
                throw new InvalidRecord("Invalid local practice record", malformed);
            }
        } catch (FileNotFoundException missing) {
            // A missing file is a new player's empty local practice. If a file
            // exists but could not be opened, propagate rather than overwrite.
            requirePrivateDirectory(false);
            if (!PracticeRecovery.isConfirmedMissing(file.getBaseFile().exists(), legacyBackupExists())) {
                throw new IOException("Saved practice or its recovery backup is unavailable", missing);
            }
            return null;
        }
    }

    private boolean legacyBackupExists() {
        // Native AtomicFile on android-8.0.0_r1 (min API 26) uses base + ".bak".
        // The platform itself owns recovery; never delete/overwrite this file.
        return new File(file.getBaseFile().getPath() + ".bak").exists();
    }

    void commit(PracticeRecord expected, PracticeRecord next, boolean replaceInvalid) throws IOException {
        Objects.requireNonNull(next, "Accepted record required");
        requirePrivateDirectory(true);
        // Prevent two Activity instances from silently overwriting one
        // another's more recent accepted practice.
        PracticeRecord current;
        try {
            current = read();
        } catch (InvalidRecord corrupt) {
            // An explicitly chosen new puzzle may replace an unreadable record,
            // but only if the previous restore actually encountered corruption.
            if (!replaceInvalid || expected != null) throw corrupt;
            current = null;
        }
        if (!Objects.equals(expected, current)) throw new IOException("Practice changed in another view");
        byte[] data = next.encode();
        FileOutputStream stream = file.startWrite();
        try {
            stream.write(data);
            stream.flush();
            stream.getFD().sync(); // explicit checked sync, before AtomicFile rename
        } catch (IOException | RuntimeException failure) {
            file.failWrite(stream);
            throw failure;
        }
        file.finishWrite(stream); // platform atomic commit
        // AtomicFile finishWrite is void; verify the exact committed record
        // by reopening before the Activity may display any changed state.
        if (!next.equals(read())) throw new IOException("Practice commit could not be verified");
    }
}
