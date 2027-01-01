package com.mohanpednekar.panchatarka;

/** Meru Prastara shares the committed numeric record and undo boundary. */
final class PyramidPracticeCoordinator extends NumericPracticeCoordinator {
    PyramidPracticeCoordinator(ExtraPracticeWire wire,ExtraPracticeStore store) {
        super(ExtraPracticeWire.Family.PYRAMID,wire,store);
    }
    @Override protected boolean supportsSize(int size) { return size==5; }
}
