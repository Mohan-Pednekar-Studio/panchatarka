package com.mohanpednekar.panchatarka;

/** Bhadra Ganita: the same worker-only, committed numeric practice boundary. */
final class MagicPracticeCoordinator extends NumericPracticeCoordinator {
    MagicPracticeCoordinator(ExtraPracticeWire wire,ExtraPracticeStore store) {
        super(ExtraPracticeWire.Family.MAGIC,wire,store);
    }
    @Override protected boolean supportsSize(int size) { return size>=3&&size<=5; }
}
