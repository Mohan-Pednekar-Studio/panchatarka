package com.mohanpednekar.panchatarka;

/** UI-thread write fence and legacy-record presence rule; no Android dependency. */
final class PracticeRecovery {
    private boolean reconciled;

    boolean canWrite() { return reconciled; }

    void requireReload() { reconciled = false; }

    // Only a verified restore, confirmed absence, or explicit replacement
    // decision for a genuinely invalid record can establish a new baseline.
    void reconciled() { reconciled = true; }

    static boolean isConfirmedMissing(boolean baseExists, boolean legacyBackupExists) {
        // An interrupted API 26 AtomicFile rename may leave only the .bak.
        return !baseExists && !legacyBackupExists;
    }
}
