import AppKit
import XCTest
@testable import OpenYoink

final class FloatingPanelSpaceRecoveryPolicyTests: XCTestCase {
    func testEdgeTabRecoversVisiblePanelStillAssociatedWithPreviousSpace() {
        XCTAssertTrue(FloatingPanelSpaceRecovery.edgeTabNeedsPresentation(
            isEligible: true,
            isDragging: false,
            isPanelVisible: true,
            isOnActiveSpace: false
        ))
    }

    func testEdgeTabDoesNotReorderHealthyPanel() {
        XCTAssertFalse(FloatingPanelSpaceRecovery.edgeTabNeedsPresentation(
            isEligible: true,
            isDragging: false,
            isPanelVisible: true,
            isOnActiveSpace: true
        ))
    }

    func testEdgeTabPresentsMissingPanelButSkipsIneligibleOrDraggedTab() {
        XCTAssertTrue(FloatingPanelSpaceRecovery.edgeTabNeedsPresentation(
            isEligible: true,
            isDragging: false,
            isPanelVisible: false,
            isOnActiveSpace: true
        ))
        XCTAssertFalse(FloatingPanelSpaceRecovery.edgeTabNeedsPresentation(
            isEligible: false,
            isDragging: false,
            isPanelVisible: true,
            isOnActiveSpace: false
        ))
        XCTAssertFalse(FloatingPanelSpaceRecovery.edgeTabNeedsPresentation(
            isEligible: true,
            isDragging: true,
            isPanelVisible: true,
            isOnActiveSpace: false
        ))
    }

    func testClassicShelfRecoversVisiblePanelStillAssociatedWithPreviousSpace() {
        XCTAssertTrue(FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: true,
            isEnabled: true,
            isPanelVisible: true,
            isOnActiveSpace: false,
            isTransitioning: false
        ))
    }

    func testClassicShelfRecoversLogicallyVisiblePanelWhoseWindowWasOrderedOut() {
        XCTAssertTrue(FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: true,
            isEnabled: true,
            isPanelVisible: false,
            isOnActiveSpace: true,
            isTransitioning: false
        ))
    }

    func testClassicShelfDoesNotResurrectClosingDisabledOrTransitioningPanel() {
        XCTAssertFalse(FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: false,
            isEnabled: true,
            isPanelVisible: true,
            isOnActiveSpace: false,
            isTransitioning: false
        ))
        XCTAssertFalse(FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: true,
            isEnabled: false,
            isPanelVisible: true,
            isOnActiveSpace: false,
            isTransitioning: false
        ))
        XCTAssertFalse(FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: true,
            isEnabled: true,
            isPanelVisible: true,
            isOnActiveSpace: false,
            isTransitioning: true
        ))
    }

    func testClassicShelfCanRecoverAfterDragGuardClears() {
        let wasDragging = FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: true,
            isEnabled: true,
            isPanelVisible: true,
            isOnActiveSpace: false,
            isTransitioning: true
        )
        let dragEnded = FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: true,
            isEnabled: true,
            isPanelVisible: true,
            isOnActiveSpace: false,
            isTransitioning: false
        )
        XCTAssertFalse(wasDragging)
        XCTAssertTrue(dragEnded)
    }

    func testClassicShelfDoesNotReorderHealthyPanel() {
        XCTAssertFalse(FloatingPanelSpaceRecovery.classicPanelNeedsPresentation(
            isLogicallyVisible: true,
            isEnabled: true,
            isPanelVisible: true,
            isOnActiveSpace: true,
            isTransitioning: false
        ))
    }

    func testSpaceRecoveryRebuildsPanelBehaviorsForOtherApplications() {
        let joined = FloatingPanelSpaceRecovery.joinedCollectionBehavior
        XCTAssertTrue(joined.contains(.canJoinAllSpaces))
        XCTAssertTrue(joined.contains(.canJoinAllApplications))
        XCTAssertTrue(joined.contains(.fullScreenAuxiliary))
        XCTAssertTrue(joined.contains(.stationary))
        XCTAssertFalse(joined.contains(.moveToActiveSpace))

        let activeSpace = FloatingPanelSpaceRecovery.activeSpaceCollectionBehavior
        XCTAssertTrue(activeSpace.contains(.moveToActiveSpace))
        XCTAssertTrue(activeSpace.contains(.canJoinAllApplications))
        XCTAssertTrue(activeSpace.contains(.fullScreenAuxiliary))
        XCTAssertFalse(activeSpace.contains(.canJoinAllSpaces))
        XCTAssertFalse(activeSpace.contains(.stationary))
    }

    func testSpaceRecoveryRetriesOnceAtTwoSettlingPoints() {
        XCTAssertEqual(FloatingPanelSpaceRecovery.retryDelays,
                       [.milliseconds(200), .milliseconds(650)])
    }
}

final class ShelfVisibilityTransitionTests: XCTestCase {
    func testReopeningInvalidatesAnUnfinishedHide() throws {
        var transition = ShelfVisibilityTransitionState()
        _ = transition.request(visible: true)
        let hide = try XCTUnwrap(transition.request(visible: false))
        _ = transition.request(visible: true)

        XCTAssertFalse(transition.isCurrent(hide, visible: false))
    }

    func testOldHideCannotFinishDuringASecondHide() throws {
        var transition = ShelfVisibilityTransitionState()
        _ = transition.request(visible: true)
        let firstHide = try XCTUnwrap(transition.request(visible: false))
        _ = transition.request(visible: true)
        let secondHide = try XCTUnwrap(transition.request(visible: false))

        XCTAssertFalse(transition.isCurrent(firstHide, visible: false))
        XCTAssertTrue(transition.isCurrent(secondHide, visible: false))
    }

    func testRepeatedNotificationsDoNotRestartTheSameFade() throws {
        var transition = ShelfVisibilityTransitionState()
        let show = try XCTUnwrap(transition.request(visible: true))
        XCTAssertNil(transition.request(visible: true))
        XCTAssertTrue(transition.isCurrent(show, visible: true))

        let hide = try XCTUnwrap(transition.request(visible: false))
        XCTAssertNil(transition.request(visible: false))
        XCTAssertTrue(transition.isCurrent(hide, visible: false))
    }
}

@MainActor
final class ShelfEdgeHandoffTests: XCTestCase {
    func testClosingReleasesShelfToggleBeforeItReleasesEdge() {
        let appState = AppState()
        XCTAssertFalse(appState.isShelfVisible)
        XCTAssertTrue(appState.canShowEdgeTab)

        appState.showShelf()
        XCTAssertTrue(appState.isShelfVisible)
        XCTAssertFalse(appState.canShowEdgeTab)

        appState.beginShelfClose()
        XCTAssertFalse(appState.isShelfVisible)
        XCTAssertFalse(appState.canShowEdgeTab, "Keep the tab out while the Shelf is still animating")

        appState.hideShelf()
        XCTAssertTrue(appState.canShowEdgeTab, "The tab returns once the Shelf has been ordered out")
    }

    func testRapidReopenKeepsEdgeReservedAndInvalidatesOldClose() throws {
        let appState = AppState()
        var transition = ShelfVisibilityTransitionState()
        _ = transition.request(visible: true)
        appState.showShelf()
        let firstClose = try XCTUnwrap(transition.request(visible: false))
        appState.beginShelfClose()

        _ = transition.request(visible: true)
        appState.showShelf()
        XCTAssertFalse(appState.canShowEdgeTab)
        XCTAssertFalse(transition.isCurrent(firstClose, visible: false))

        let secondClose = try XCTUnwrap(transition.request(visible: false))
        appState.beginShelfClose()
        XCTAssertFalse(appState.canShowEdgeTab)
        XCTAssertFalse(transition.isCurrent(firstClose, visible: false))
        XCTAssertTrue(transition.isCurrent(secondClose, visible: false))
    }
}
