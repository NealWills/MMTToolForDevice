import Foundation
@testable import MMTToolForDevice
import Testing

#if os(iOS)
import UIKit

private typealias MMTToolForDeviceTestWindow = UIWindow
#elseif os(macOS)
import AppKit

private typealias MMTToolForDeviceTestWindow = NSWindow
#endif

// NotificationCenter and the SDK registry are process-wide, even across windows.
@Suite(.serialized)
struct MMTToolForDeviceTests {
    @MainActor
    private func makeWindow() -> MMTToolForDeviceTestWindow {
        let rect = CGRect(x: 0, y: 0, width: 400, height: 600)
        #if os(iOS)
        return UIWindow(frame: rect)
        #else
        _ = NSApplication.shared
        let window = NSWindow(contentRect: rect, styleMask: [.titled, .resizable],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
        #endif
    }

    @MainActor
    private func resize(_ window: MMTToolForDeviceTestWindow, to size: CGSize) {
        #if os(iOS)
        window.bounds.size = size
        window.layoutIfNeeded()
        #else
        window.setContentSize(size)
        // Exercise the production notification path without displaying a desktop window.
        NotificationCenter.default.post(name: NSWindow.didResizeNotification, object: window)
        #endif
    }

    @MainActor
    private func setActive(_ active: Bool) {
        #if os(iOS)
        let name = active ? UIApplication.didBecomeActiveNotification : UIApplication.willResignActiveNotification
        #else
        let name = active ? NSApplication.didBecomeActiveNotification : NSApplication.didResignActiveNotification
        #endif
        NotificationCenter.default.post(name: name, object: nil)
    }

    @MainActor
    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ProcessInfo.processInfo.systemUptime + 2
        while !condition(), ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        try #require(condition(), "Expected callback did not arrive within two seconds")
    }

    @Test @MainActor func resizeLifecycleDebouncesAndIgnoresDuplicates() async throws {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        defer { monitor.stop() }
        #expect(monitor.start(delegates: [recorder]) === monitor)
        monitor.start()
        #expect(recorder.events.isEmpty)

        resize(window, to: CGSize(width: 420, height: 620))
        resize(window, to: CGSize(width: 420, height: 620))
        try await Task.sleep(nanoseconds: 150_000_000)
        resize(window, to: CGSize(width: 460, height: 640))
        #expect(recorder.phases == ["begin", "resize"])
        #expect(recorder.events.map(\.size) == [
            CGSize(width: 420, height: 620), CGSize(width: 460, height: 640),
        ])
        try await Task.sleep(nanoseconds: 150_000_000)
        #expect(recorder.phases == ["begin", "resize"], "Each resize must reset the 250 ms debounce")
        try await waitUntil { recorder.phases.last == "end" }
        #expect(recorder.phases == ["begin", "resize", "end"])
        #expect(recorder.events.last?.size == CGSize(width: 460, height: 640))
        #expect(monitor.currentSize == CGSize(width: 460, height: 640))
        resize(window, to: CGSize(width: 480, height: 660))
        #expect(recorder.phases.last == "begin")
        monitor.stop()
        #expect(recorder.phases.last == "cancel")
        #if os(iOS)
        let expectedDevice = MMTToolForDeviceDevice.version()
        #else
        let expectedDevice = MMTToolForDeviceMacDeviceIdentity.current().version
        #endif
        #expect(recorder.events.allSatisfy { $0.deviceType == expectedDevice && $0.rotate == .unknown })
        #if os(iOS)
        // A window without a scene reports .zero for the full screen size.
        let expectedScreenSize = CGSize.zero
        #else
        // macOS reports the frame size of the screen the window sits on.
        let expectedScreenSize = window.screen?.frame.size ?? .zero
        #endif
        #expect(recorder.events.allSatisfy { $0.screenSize == expectedScreenSize })
    }

    @Test @MainActor func windowsAreIndependentAndStoppingCancelsOnlyOnce() async throws {
        let firstWindow = makeWindow()
        let secondWindow = makeWindow()
        let first = MMTToolForDeviceTestRecorder()
        let second = MMTToolForDeviceTestRecorder()
        let firstMonitor = MMTToolForDeviceWindowSizeMonitor(window: firstWindow).start(delegates: [first])
        let secondMonitor = MMTToolForDeviceWindowSizeMonitor(window: secondWindow).start(delegates: [second])
        defer { firstMonitor.stop(); secondMonitor.stop() }
        resize(firstWindow, to: CGSize(width: 420, height: 620))
        #expect(second.events.isEmpty)
        resize(secondWindow, to: CGSize(width: 440, height: 640))
        firstMonitor.stop()
        firstMonitor.stop()
        resize(firstWindow, to: CGSize(width: 460, height: 660))
        try await waitUntil { second.phases.last == "end" }
        #expect(first.phases == ["begin", "cancel"])
        #expect(first.events.last?.size == CGSize(width: 420, height: 620))
        #expect(second.phases == ["begin", "end"])
        firstMonitor.start()
        #expect(firstMonitor.currentSize == CGSize(width: 460, height: 660))
        resize(firstWindow, to: CGSize(width: 480, height: 680))
        #expect(first.phases == ["begin", "cancel", "begin"])
    }

    @Test @MainActor func suspensionCancelsAndResumeRefreshesBaseline() async throws {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        resize(window, to: CGSize(width: 420, height: 620))
        setActive(false)
        resize(window, to: CGSize(width: 440, height: 640))
        try await Task.sleep(nanoseconds: 350_000_000)
        #expect(recorder.phases == ["begin", "cancel"])
        setActive(true)
        #expect(monitor.currentSize == CGSize(width: 440, height: 640))
        #expect(recorder.phases == ["begin", "cancel"])
        resize(window, to: CGSize(width: 460, height: 660))
        try await waitUntil { recorder.phases.last == "end" }
        #expect(recorder.phases == ["begin", "cancel", "begin", "end"])
    }

    @Test @MainActor func delegatesAreDeduplicatedAndRemovalIsIsolated() async throws {
        let window = makeWindow()
        let first = MMTToolForDeviceTestRecorder()
        let second = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [first, second, first])
        defer { monitor.stop() }
        resize(window, to: CGSize(width: 420, height: 620))
        resize(window, to: CGSize(width: 440, height: 640))
        try await waitUntil { first.phases.last == "end" && second.phases.last == "end" }
        #expect(first.phases == ["begin", "resize", "end"])
        #expect(first.events == second.events)
        monitor.removeDelegate(second)
        resize(window, to: CGSize(width: 460, height: 660))
        monitor.stop()
        #expect(first.phases == ["begin", "resize", "end", "begin", "cancel"])
        #expect(second.phases == ["begin", "resize", "end"])
    }

    @Test @MainActor func weakDelegatesAndSelfRemovalDuringDelivery() {
        let window = makeWindow()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        let remaining = MMTToolForDeviceTestRecorder()
        weak var weakDelegate: MMTToolForDeviceTestRecorder?
        autoreleasepool {
            let released = MMTToolForDeviceTestRecorder()
            weakDelegate = released
            monitor.addDelegate(released)
        }
        monitor.addDelegate(remaining)
        #expect(weakDelegate == nil)
        let oneShot = MMTToolForDeviceTestRecorder()
        oneShot.onBegin = { [weak oneShot, weak monitor] in
            if let oneShot { monitor?.removeDelegate(oneShot) }
        }
        monitor.start(delegates: [oneShot])
        defer { monitor.stop() }
        resize(window, to: CGSize(width: 420, height: 620))
        resize(window, to: CGSize(width: 440, height: 640))
        monitor.stop()
        #expect(oneShot.phases == ["begin"])
        #expect(remaining.phases == ["begin", "resize", "cancel"])
    }

    @Test @MainActor func publicRegistrySharesMonitorsAndReleasesLastRegistration() {
        let window = makeWindow()
        let otherWindow = makeWindow()
        let first = MMTToolForDeviceTestRecorder()
        let second = MMTToolForDeviceTestRecorder()
        let other = MMTToolForDeviceTestRecorder()
        MMTToolForDevice.addDelegate(first, window: window)
        MMTToolForDevice.addDelegate(first, window: window)
        MMTToolForDevice.addDelegate(second, window: window)
        MMTToolForDevice.addDelegate(other, window: otherWindow)
        defer {
            MMTToolForDevice.removeDelegate(first, window: window)
            MMTToolForDevice.removeDelegate(second, window: window)
            MMTToolForDevice.removeDelegate(other, window: otherWindow)
        }
        resize(window, to: CGSize(width: 420, height: 620))
        #expect(first.phases == ["begin"])
        #expect(second.phases == ["begin"])
        #expect(first.lastMonitor === second.lastMonitor)
        #expect(other.events.isEmpty)
        resize(otherWindow, to: CGSize(width: 420, height: 620))
        #expect(first.lastMonitor !== other.lastMonitor)
        MMTToolForDevice.removeDelegate(second, window: window)
        resize(window, to: CGSize(width: 440, height: 640))
        #expect(first.phases == ["begin", "resize"])
        #expect(second.phases == ["begin"])
        MMTToolForDevice.removeDelegate(first, window: window)
        #expect(first.lastMonitor == nil)
        #expect(other.lastMonitor?.isMonitoring == true)
        MMTToolForDevice.addDelegate(first, window: window)
        resize(window, to: CGSize(width: 460, height: 660))
        #expect(first.phases == ["begin", "resize", "begin"])
    }

    @Test @MainActor func releasedWindowIsPrunedOnNextRegistration() {
        let listener = MMTToolForDeviceTestRecorder()
        weak var releasedWindow: MMTToolForDeviceTestWindow?
        autoreleasepool {
            let window = makeWindow()
            releasedWindow = window
            MMTToolForDevice.addDelegate(listener, window: window)
            resize(window, to: CGSize(width: 420, height: 620))
            #expect(listener.lastMonitor != nil)
        }
        #expect(releasedWindow == nil)
        let nextWindow = makeWindow()
        MMTToolForDevice.addDelegate(listener, window: nextWindow)
        defer { MMTToolForDevice.removeDelegate(listener, window: nextWindow) }
        #expect(listener.lastMonitor == nil)
        resize(nextWindow, to: CGSize(width: 440, height: 640))
        #expect(listener.phases == ["begin", "begin"])
    }

    @Test @MainActor func releasingLastDelegateStopsOnNextObservation() {
        let window = makeWindow()
        weak var weakListener: MMTToolForDeviceTestRecorder?
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        autoreleasepool {
            let listener = MMTToolForDeviceTestRecorder()
            weakListener = listener
            monitor.start(delegates: [listener])
        }
        defer { monitor.stop() }
        #expect(weakListener == nil)
        resize(window, to: CGSize(width: 420, height: 620))
        #expect(!monitor.isMonitoring)
    }

    @Test @MainActor func releasedWindowCannotBeRestarted() {
        let recorder = MMTToolForDeviceTestRecorder()
        var monitor: MMTToolForDeviceWindowSizeMonitor?
        weak var weakWindow: MMTToolForDeviceTestWindow?
        autoreleasepool {
            let window = makeWindow()
            weakWindow = window
            monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
            monitor?.stop()
        }
        defer { monitor?.stop() }
        #expect(weakWindow == nil)
        monitor?.start()
        #expect(monitor?.isMonitoring == false)
        #expect(recorder.events.isEmpty)
    }

    #if os(iOS)
    @Test(arguments: [
        ("iPhone2,1", MMTToolForDeviceVersion.iPhone3GS),
        ("iPhone8,3", .iPhoneSE), ("iPhone8,4", .iPhoneSE),
        ("iPhone16,1", .iPhone15Pro), ("iPhone19,3", .iPhone18Pro_Max),
        ("iPhone19,7", .iPhone18Pro_Max), ("iPhone19,4", .iPhoneDuo),
        ("iPad1,2", .iPad1), ("iPad11,1", .iPadMini5),
        ("iPad15,7", .iPad_A16), ("iPod9,1", .iPodTouch7Gen),
        ("i386", .simulator), ("x86_64", .simulator), ("arm64", .simulator),
    ])
    func hardwareModelAliases(code: String, expected: MMTToolForDeviceVersion) {
        #expect(MMTToolForDeviceDevice.getVersion(code: code) == expected)
    }

    @Test(arguments: [
        ("iPhone16,1", MMTToolForDeviceType.iPhone), ("iPad15,7", .iPad),
        ("iPod9,1", .iPod), ("i386", .simulator), ("x86_64", .simulator),
        ("arm64", .simulator), ("unrecognized", .unknown), ("", .unknown)
    ])
    func hardwareFamilyUsesSuppliedIdentifier(code: String, expected: MMTToolForDeviceType) {
        #expect(MMTToolForDeviceDevice.getType(code: code) == expected)
    }

    @Test(arguments: [
        (MMTToolForDeviceVersion.iPhone12Mini, 375.0, 812.0, 3.0, MMTToolForDeviceSize.screen5_4Inch),
        (.iPhoneX, 375, 812, 3, .screen5_8Inch),
        (.iPhone6, 375, 667, 2, .screen4_7Inch),
        (.iPhone6Plus, 375, 667, 3, .screen5_5Inch),
        (.iPhoneXS_Max, 414, 896, 3, .screen6_5Inch),
        (.iPhoneXR, 414, 896, 2, .screen6_1Inch),
        (.iPadMini5, 768, 1024, 2, .screen7_9Inch),
        (.iPad1, 768, 1024, 1, .screen9_7Inch),
        (.iPhoneDuo, 375, 812, 3, .screen7_6Inch),
        (.iPhone4, 320, 480, 2, .screen3_5Inch),
        (.iPhone5, 320, 568, 2, .screen4Inch),
        (.iPhone6Plus, 414, 736, 3, .screen5_5Inch),
        (.iPhone12, 390, 844, 3, .screen6_1Inch),
        (.iPhone15Pro, 393, 852, 3, .screen6_1Inch_2),
        (.iPhone16Pro, 402, 874, 3, .screen6_3Inch),
        (.iPhone12Pro_Max, 428, 926, 3, .screen6_7Inch),
        (.iPhone14Pro_Max, 430, 932, 3, .screen6_7Inch_2),
        (.iPhone16Pro_Max, 440, 956, 3, .screen6_9Inch),
        (.iPad9, 810, 1080, 2, .screen10_2Inch),
        (.iPadPro10_5Inch, 768, 1024, 2, .screen10_5Inch),
        (.iPadPro10_5Inch, 834, 1112, 2, .screen10_5Inch),
        (.iPadMini6, 744, 1133, 2, .screen8_3Inch),
        (.iPad_A16, 820, 1180, 2, .screen10_9Inch),
        (.simulator, 834, 1194, 2, .screen11Inch),
        (.simulator, 834, 1210, 2, .screen11Inch),
        (.simulator, 1024, 1366, 2, .screen12_9Inch),
        (.simulator, 1032, 1376, 2, .screen13Inch),
        (.unknown, 123, 456, 2, .unknownSize)
    ])
    func screenSizeUsesModelScaleAndBothOrientations(
        version: MMTToolForDeviceVersion, width: Double, height: Double,
        scale: Double, expected: MMTToolForDeviceSize
    ) {
        for size in [CGSize(width: width, height: height), CGSize(width: height, height: width)] {
            #expect(MMTToolForDeviceDevice.size(version: version, screenSize: size, scale: scale) == expected)
        }
    }

    @Test(arguments: [
        (MMTToolForDeviceVersion.iPhone14, false), (.iPhone14Pro, true),
        (.iPhone15, true), (.iPhone16E, false), (.iPad_A16, false), (.simulator, false)
    ])
    func dynamicIslandDistinguishesModels(version: MMTToolForDeviceVersion, expected: Bool) {
        #expect(MMTToolForDeviceDevice.hasDynamicIsland(version: version) == expected)
    }

    @Test(arguments: [
        (UIUserInterfaceIdiom.phone, Optional("iPad15,7"), MMTToolForDeviceSimulatorFamily.iPad),
        (.pad, "iPhone18,3", .iPhone), (.phone, "iPod9,1", .iPod),
        (.pad, nil, .iPad), (.phone, "Unrecognized", .iPhone),
        (.unspecified, nil, .unknown)
    ])
    func simulatorIdentifierTakesPriority(
        idiom: UIUserInterfaceIdiom, identifier: String?, expected: MMTToolForDeviceSimulatorFamily
    ) {
        #expect(MMTToolForDeviceSimulatorDeviceVersion.resolveFamily(idiom: idiom, modelIdentifier: identifier) == expected)
    }

    @Test(arguments: [
        (UIUserInterfaceIdiom.phone, 320.0, 568.0, MMTToolForDeviceVersion.simulatorIphone4_0Inch),
        (.phone, 375, 667, .simulatorIphone4_7Inch), (.phone, 414, 736, .simulatorIphone5_5Inch),
        (.phone, 375, 812, .simulatorIphone5_8Inch), (.phone, 390, 844, .simulatorIphone6_1Inch),
        (.phone, 393, 852, .simulatorIphone6_1Inch), (.phone, 414, 896, .simulatorIphone6_1Inch),
        (.phone, 402, 874, .simulatorIphone6_3Inch), (.phone, 420, 912, .simulatorIphone6_5Inch),
        (.phone, 428, 926, .simulatorIphone6_7Inch), (.phone, 430, 932, .simulatorIphone6_7Inch),
        (.phone, 440, 956, .simulatorIphone6_9Inch), (.pad, 768, 1024, .simulatorIpad9_7Inch),
        (.pad, 744, 1133, .simulatorIpad8_3Inch), (.pad, 810, 1080, .simulatorIpad10_2Inch),
        (.pad, 834, 1112, .simulatorIpad10_5Inch), (.pad, 820, 1180, .simulatorIpad10_9Inch),
        (.pad, 834, 1194, .simulatorIpad11Inch), (.pad, 834, 1210, .simulatorIpad11Inch),
        (.pad, 1024, 1366, .simulatorIpad12_9Inch), (.pad, 1032, 1376, .simulatorIpad13Inch)
    ])
    func simulatorScreenCategories(
        idiom: UIUserInterfaceIdiom, width: Double, height: Double, expected: MMTToolForDeviceVersion
    ) {
        for size in [CGSize(width: width, height: height), CGSize(width: height, height: width)] {
            #expect(MMTToolForDeviceSimulatorDeviceVersion.resolve(screenSize: size, idiom: idiom) == expected)
        }
    }

    @Test func simulatorIphoneDuoUsesModelIdentifier() {
        for size in [CGSize(width: 375, height: 812), CGSize(width: 812, height: 700)] {
            #expect(MMTToolForDeviceSimulatorDeviceVersion.resolve(
                screenSize: size, idiom: .phone, modelIdentifier: "iPhone19,4"
            ) == .simulatorIphoneDuo)
        }
        #expect(MMTToolForDeviceSimulatorDeviceVersion.resolve(
            screenSize: nil, idiom: .phone, modelIdentifier: "iPhone19,4"
        ) == .simulator)
    }

    @Test(arguments: [
        (768.0, 1024.0, "iPad11,1", MMTToolForDeviceVersion.simulatorIpad7_9Inch),
        (768, 1024, "iPad6,11", .simulatorIpad9_7Inch),
        (820, 1180, "iPad14,8", .simulatorIpad11Inch),
        (820, 1180, "iPad13,18", .simulatorIpad10_9Inch),
        (1024, 1366, "iPad16,10", .simulatorIpad13Inch),
        (1024, 1366, "iPad14,5", .simulatorIpad12_9Inch)
    ])
    func sharedIpadDimensionsOverrideCompatibilityIdiom(
        width: Double, height: Double, identifier: String, expected: MMTToolForDeviceVersion
    ) {
        for size in [CGSize(width: width, height: height), CGSize(width: height, height: width)] {
            #expect(MMTToolForDeviceSimulatorDeviceVersion.resolve(
                screenSize: size, idiom: .phone, modelIdentifier: identifier
            ) == expected)
        }
    }

    @Test func simulatorFallbacks() {
        #expect(MMTToolForDeviceSimulatorDeviceVersion.resolve(
            screenSize: nil, idiom: .pad, modelIdentifier: "iPad11,1"
        ) == .simulator)
        for (size, idiom) in [
            (CGSize(width: 400, height: 844), UIUserInterfaceIdiom.phone),
            (CGSize(width: 390, height: 844), .pad),
            (CGSize(width: 820, height: 1180), .phone),
            (CGSize(width: 390, height: 844), .unspecified),
        ] {
            #expect(MMTToolForDeviceSimulatorDeviceVersion.resolve(screenSize: size, idiom: idiom) == .simulator)
        }
        #expect(MMTToolForDeviceSimulatorDeviceVersion.resolve(
            screenSize: CGSize(width: 320, height: 568), idiom: .phone, modelIdentifier: "iPod9,1"
        ) == .simulator)
    }

    @Test @MainActor func configurationWithoutSceneAndRuntimeHelpers() {
        let model = MMTToolForDevice.configDevice()
        #expect(model.screenSize == nil)
        #expect(model.interfaceOrientation == .unknown)
        #expect(model.iphoneDuoFoldStatus == .fullyOpen)
        #expect(model.hingeStatus == .full)
        #expect(model.type == MMTToolForDeviceDevice.type())
        #expect(model.version == MMTToolForDeviceDevice.version())
        #expect(model.isSimulator == MMTToolForDeviceDevice.isSimulator())
        #expect(model.isPhone == (model.type == .iPhone || model.simulatorFamily == .iPhone))
        #expect(model.isPhoneDuo == (model.version == .iPhoneDuo || model.version == .simulatorIphoneDuo))
        #expect(model.isPod == (model.type == .iPod || model.simulatorFamily == .iPod))
        #expect(model.isPad == (model.type == .iPad || model.simulatorFamily == .iPad))
        #expect(model.isMac == false)
        #expect(MMTToolForDeviceDevice.isPhone() == (model.type == .iPhone))
        #expect(MMTToolForDeviceDevice.isPad() == (model.type == .iPad))
        #expect(MMTToolForDeviceDevice.isPod() == (model.type == .iPod))
        #expect(MMTToolForDeviceDevice.isRetina() == (UIScreen.main.scale > 1))
        #expect(!MMTToolForDeviceDevice.getDeviceCode().isEmpty)
        #if targetEnvironment(simulator)
        #expect(model.type == .simulator)
        #expect(model.simulatorFamily != nil)
        #expect(MMTToolForDeviceDevice.isPhoneDuo() ==
            (ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] == "iPhone19,4"))
        #else
        #expect(model.simulatorFamily == nil)
        #expect(MMTToolForDeviceDevice.isPhoneDuo() == (model.version == .iPhoneDuo))
        #endif
    }

    @Test @MainActor func configurationPreservesKnownDuoHingeStatus() {
        let initial = MMTToolForDevice.configDevice()
        initial.version = .iPhoneDuo
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        monitor.updateHingeStatus(.closed)

        let reconfigured = MMTToolForDevice.configDevice(window: window)
        #expect(reconfigured.iphoneDuoFoldStatus == .closed)
        #expect(reconfigured.hingeStatus == .closed)
        #expect(MMTToolForDeviceTool.share.iphoneDuoFoldStatus == .closed)
        #expect(MMTToolForDeviceTool.share.hasKnownIphoneDuoFoldStatus == true)
    }

    @Test @MainActor func lateDelegateReceivesKnownInitialDuoHingeStatus() {
        let window = makeWindow()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start()
        defer { monitor.stop() }
        monitor.updateHingeStatus(.closed)

        let lateRecorder = MMTToolForDeviceTestRecorder()
        monitor.start(delegates: [lateRecorder])
        #expect(lateRecorder.initialHingeStatuses == [.closed])
    }

    @Test @MainActor func hingeTransitionsReportWindowSizeAndIgnoreRepeatedStates() {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateHingeStatus(.closed)
        monitor.updateHingeStatus(.closed)
        #expect(recorder.hingeTransitions.isEmpty)
        #expect(recorder.initialHingeStatuses == [.closed])

        let partiallyOpenSize = CGSize(width: 570, height: 640)
        window.bounds.size = partiallyOpenSize
        monitor.updateHingeStatus(.partiallyOpen)
        monitor.updateHingeStatus(.partiallyOpen)
        let fullyOpenSize = CGSize(width: 690, height: 960)
        window.bounds.size = fullyOpenSize
        monitor.updateHingeStatus(.fullyOpen)
        monitor.updateHingeStatus(.closed)

        monitor.stop()
        monitor.updateHingeStatus(.fullyOpen)
        monitor.start()
        monitor.updateHingeStatus(.partiallyOpen)
        #expect(recorder.hingeTransitions == [
            .init(from: .closed, to: .partiallyOpen, size: partiallyOpenSize, screenSize: .zero, rotate: .unknown),
            .init(from: .partiallyOpen, to: .fullyOpen, size: fullyOpenSize, screenSize: .zero, rotate: .unknown),
            .init(from: .fullyOpen, to: .closed, size: fullyOpenSize, screenSize: .zero, rotate: .unknown),
        ])
        #expect(recorder.transitions.isEmpty)
    }

    @Test @MainActor func rotationReportsLatestHingeStatusAndFullyOpenFallback() {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        monitor.updateHingeStatus(.closed)
        monitor.updateInterfaceOrientation(.landscapeRight)
        monitor.updateHingeStatus(.partiallyOpen)
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateHingeStatus(.fullyOpen)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        monitor.stop()
        monitor.start()
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeRight)
        #expect(recorder.rotationHingeStatuses == [.fullyOpen, .closed, .partiallyOpen, .fullyOpen, .fullyOpen])
    }

    @Test @MainActor func rotationTransitionsIgnoreUnknownAndDuplicateSamples() {
        let window = makeWindow()
        let otherWindow = makeWindow()
        let first = MMTToolForDeviceTestRecorder()
        let second = MMTToolForDeviceTestRecorder()
        let other = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [first, second, first])
        let otherMonitor = MMTToolForDeviceWindowSizeMonitor(window: otherWindow).start(delegates: [other])
        defer { monitor.stop(); otherMonitor.stop() }
        monitor.updateInterfaceOrientation(.unknown)
        monitor.updateInterfaceOrientation(.portrait)
        otherMonitor.updateInterfaceOrientation(.portrait)
        #expect(first.transitions.isEmpty && first.orientations.isEmpty)
        resize(window, to: CGSize(width: 500, height: 600))
        monitor.updateInterfaceOrientation(.portrait)
        #expect(first.transitions.isEmpty && first.orientations.isEmpty)
        let resizeCount = first.events.count
        for orientation: MMTToolForDeviceWindowInterfaceOrientation in [
            .landscapeLeft, .landscapeLeft, .landscapeRight, .unknown, .landscapeRight,
        ] {
            monitor.updateInterfaceOrientation(orientation)
        }
        #expect(first.orientations == [.landscapeLeft, .landscapeRight])
        #expect(first.transitions.map(\.from) == [.portrait, .landscapeLeft])
        #expect(first.transitions.map(\.to) == first.orientations)
        #expect(first.rotationSizes == [CGSize(width: 500, height: 600), CGSize(width: 500, height: 600)])
        #expect(second.transitions == first.transitions)
        #expect(other.transitions.isEmpty && other.orientations.isEmpty)
        #expect(first.events.count == resizeCount)
        monitor.removeDelegate(second)
        monitor.updateInterfaceOrientation(.portraitUpsideDown)
        #expect(first.transitions.last == .init(from: .landscapeRight, to: .portraitUpsideDown))
        #expect(second.transitions.count == 2)
    }

    @Test @MainActor func rotationSuspensionAndRestartDoNotEmitBaselineEvents() {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        setActive(false)
        monitor.updateInterfaceOrientation(.landscapeRight)
        setActive(true)
        monitor.updateInterfaceOrientation(.landscapeRight)
        #expect(recorder.orientations == [.landscapeLeft])
        monitor.updateInterfaceOrientation(.portrait)
        monitor.stop()
        monitor.updateInterfaceOrientation(.portraitUpsideDown)
        #expect(recorder.orientations == [.landscapeLeft, .portrait])
        monitor.start()
        monitor.updateInterfaceOrientation(.landscapeRight)
        #expect(recorder.transitions.count == 2)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        #expect(recorder.transitions.map(\.from) == [.portrait, .landscapeRight, .landscapeRight])
        #expect(recorder.transitions.map(\.to) == [.landscapeLeft, .portrait, .landscapeLeft])
    }

    @Test @MainActor func rotationSelfRemovalKeepsCurrentSnapshotButStopsFutureEvents() {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        recorder.onRotate = { [weak monitor, weak recorder] in
            if let recorder { monitor?.removeDelegate(recorder) }
        }
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        monitor.updateInterfaceOrientation(.landscapeRight)
        #expect(recorder.rotationSizes == [window.bounds.size])
        #expect(recorder.transitions == [.init(from: .portrait, to: .landscapeLeft)])
        #expect(!monitor.isMonitoring)
    }

    @Test @MainActor func currentDirectionWithoutSceneIsUnknown() {
        #expect(MMTToolForDevice.currentInterfaceOrientation(window: makeWindow()) == .unknown)
    }

    @Test @MainActor func rotationReadsLatestWindowSizeWithoutResizeSample() {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTransitionOnlyRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        monitor.updateInterfaceOrientation(.portrait)
        #expect(recorder.transitions.isEmpty)
        window.bounds.size = CGSize(width: 700, height: 300)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        #expect(recorder.transitions == [.init(from: .portrait, to: .landscapeLeft)])
        #expect(recorder.sizes == [CGSize(width: 700, height: 300)])
    }

    @Test @MainActor func rotationWaitsForTransitionCompletionAndCoalescesUpdates() {
        let window = makeWindow()
        let controller = MMTToolForDeviceTransitionController()
        let coordinator = MMTToolForDeviceTestTransitionCoordinator()
        window.rootViewController = controller
        controller.coordinator = coordinator
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        monitor.updateHingeStatus(.closed)
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        monitor.updateInterfaceOrientation(.landscapeRight)
        #expect(recorder.transitions.isEmpty)
        #expect(coordinator.completions.count == 2)
        window.bounds.size = CGSize(width: 720, height: 360)
        monitor.updateHingeStatus(.partiallyOpen)
        coordinator.complete()
        #expect(recorder.transitions == [.init(from: .portrait, to: .landscapeRight)])
        #expect(recorder.rotationSizes == [CGSize(width: 720, height: 360)])
        #expect(recorder.rotationScreenSizes == [.zero])
        #expect(recorder.rotationHingeStatuses == [.partiallyOpen])
    }

    @Test(arguments: ["stop", "suspend", "cancel"])
    @MainActor func interruptedRotationDoesNotDeliverCompletion(interruption: String) {
        let window = makeWindow()
        let controller = MMTToolForDeviceTransitionController()
        let coordinator = MMTToolForDeviceTestTransitionCoordinator()
        window.rootViewController = controller
        controller.coordinator = coordinator
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        switch interruption {
            case "stop":
                monitor.stop()
                monitor.start()
            case "suspend":
                setActive(false)
                setActive(true)
            default:
                coordinator.isCancelled = true
        }
        coordinator.complete()
        #expect(recorder.transitions.isEmpty)
    }

    @Test @MainActor func screenConfigurationCachesAndClearsPortraitNormalizedValues() {
        let screen = UIScreen.main
        MMTToolForDeviceScreen.configScreen(screen: screen)
        let size = screen.bounds.size
        #expect(MMTToolForDeviceScreen.share.screen === screen)
        #expect(MMTToolForDeviceScreen.share.bounds == CGRect(
            x: 0, y: 0, width: min(size.width, size.height), height: max(size.width, size.height)
        ))
        #expect(MMTToolForDeviceScreen.share.scale == screen.scale)
        #expect(MMTToolForDeviceScreen.share.brightness == screen.brightness)
        #expect(MMTToolForDeviceScreen.share.isCaptured == screen.isCaptured)
        if #available(iOS 16.0, *) {
            #expect(MMTToolForDeviceScreen.share.referenceDisplayModeStatus ==
                MMTToolForDeviceReferenceDisplayModeStatus(screen.referenceDisplayModeStatus))
        } else {
            #expect(MMTToolForDeviceScreen.share.referenceDisplayModeStatus == nil)
        }

        MMTToolForDeviceScreen.configScreen(screen: nil)
        #expect(MMTToolForDeviceScreen.share.screen == nil)
        #expect(MMTToolForDeviceScreen.share.bounds == nil)
        #expect(MMTToolForDeviceScreen.share.scale == nil)
        #expect(MMTToolForDeviceScreen.share.brightness == nil)
        #expect(MMTToolForDeviceScreen.share.isCaptured == nil)
        #expect(MMTToolForDeviceScreen.share.referenceDisplayModeStatus == nil)
    }

    @Test @MainActor func screenNotificationsUpdateCacheModelAndDelegates() {
        let model = MMTToolForDevice.configDevice()
        let screen = UIScreen.main
        MMTToolForDeviceScreen.configScreen(screen: screen)
        defer { MMTToolForDeviceScreen.configScreen(screen: nil) }
        let recorder = MMTToolForDeviceTestRecorder()
        MMTToolForDeviceScreen.share.addDelegate(recorder)
        defer { MMTToolForDeviceScreen.share.removeDelegate(recorder) }
        let center = NotificationCenter.default

        center.post(name: UIScreen.brightnessDidChangeNotification, object: screen)
        #expect(MMTToolForDeviceScreen.share.brightness == screen.brightness)
        #expect(model.brightness == screen.brightness)
        #expect(recorder.brightnesses == [screen.brightness])

        center.post(name: UIScreen.modeDidChangeNotification, object: screen)
        let size = screen.bounds.size
        let expectedBounds = CGRect(x: 0, y: 0, width: min(size.width, size.height), height: max(size.width, size.height))
        #expect(MMTToolForDeviceScreen.share.bounds == expectedBounds)
        #expect(MMTToolForDeviceScreen.share.scale == screen.scale)
        #expect(model.screenSize == expectedBounds.size)
        #expect(model.screenScale == screen.scale)
        #expect(recorder.modes == [.init(bounds: expectedBounds, scale: screen.scale)])

        center.post(name: UIScreen.capturedDidChangeNotification, object: screen)
        #expect(MMTToolForDeviceScreen.share.isCaptured == screen.isCaptured)
        #expect(model.isCaptured == screen.isCaptured)
        #expect(recorder.capturedStates == [screen.isCaptured])

        if #available(iOS 16.0, *) {
            center.post(name: UIScreen.referenceDisplayModeStatusDidChangeNotification, object: screen)
            let expected = MMTToolForDeviceReferenceDisplayModeStatus(screen.referenceDisplayModeStatus)
            #expect(MMTToolForDeviceScreen.share.referenceDisplayModeStatus == expected)
            #expect(model.referenceDisplayModeStatus == expected)
            #expect(recorder.referenceStatuses == [expected])
        }
    }

    @Test @MainActor func registryDeliversGlobalScreenEventsAndUnregisters() {
        MMTToolForDevice.configDevice()
        let screen = UIScreen.main
        MMTToolForDeviceScreen.configScreen(screen: screen)
        defer { MMTToolForDeviceScreen.configScreen(screen: nil) }
        let window = makeWindow()
        let otherWindow = makeWindow()
        let first = MMTToolForDeviceTestRecorder()
        let second = MMTToolForDeviceTestRecorder()
        let defaultsOnly = MMTToolForDeviceTransitionOnlyRecorder()
        MMTToolForDevice.addDelegate(first, window: window)
        MMTToolForDevice.addDelegate(second, window: otherWindow)
        MMTToolForDevice.addDelegate(defaultsOnly, window: window)
        defer {
            MMTToolForDevice.removeDelegate(first, window: window)
            MMTToolForDevice.removeDelegate(second, window: otherWindow)
            MMTToolForDevice.removeDelegate(defaultsOnly, window: window)
        }

        // Screen events are global: every registered delegate receives them,
        // including delegates that rely on the default no-op implementations.
        NotificationCenter.default.post(name: UIScreen.capturedDidChangeNotification, object: screen)
        #expect(first.capturedStates == [screen.isCaptured])
        #expect(second.capturedStates == [screen.isCaptured])
        #expect(first.events.isEmpty && second.events.isEmpty)

        MMTToolForDevice.removeDelegate(first, window: window)
        NotificationCenter.default.post(name: UIScreen.capturedDidChangeNotification, object: screen)
        #expect(first.capturedStates.count == 1)
        #expect(second.capturedStates.count == 2)
    }

    @Test @MainActor func resizeAndRotationWriteBackIntoSharedModel() async throws {
        let model = MMTToolForDevice.configDevice()
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }

        // windowSize keeps the raw window bounds, without portrait normalization.
        resize(window, to: CGSize(width: 700, height: 300))
        #expect(model.windowSize == CGSize(width: 700, height: 300))
        #expect(MMTToolForDeviceTool.share.deviceModel === model)

        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        #expect(model.interfaceOrientation == .landscapeLeft)
        try await waitUntil { recorder.phases.last == "end" }
    }

    @Test @MainActor func modelReadsAreSafeWhileTheMainThreadWrites() async throws {
        let model = MMTToolForDevice.configDevice()
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                while !Task.isCancelled {
                    _ = model.windowSize
                    _ = model.screenSize
                    _ = model.interfaceOrientation
                    _ = model.brightness
                    _ = model.isCaptured
                }
            }
            for index in 1 ... 30 {
                resize(window, to: CGSize(width: 400 + CGFloat(index), height: 600 + CGFloat(index)))
                try await Task.sleep(nanoseconds: 2_000_000)
            }
            group.cancelAll()
            try await group.waitForAll()
        }
        #expect(model.windowSize == CGSize(width: 430, height: 630))
    }

    @Test func referenceDisplayModeStatusMirrorsUIKit() {
        #expect(MMTToolForDeviceReferenceDisplayModeStatus.notSupported.rawValue == 0)
        #expect(MMTToolForDeviceReferenceDisplayModeStatus.notEnabled.rawValue == 1)
        #expect(MMTToolForDeviceReferenceDisplayModeStatus.limited.rawValue == 2)
        #expect(MMTToolForDeviceReferenceDisplayModeStatus.enabled.rawValue == 3)
        if #available(iOS 16.0, *) {
            let pairs: [(UIScreen.ReferenceDisplayModeStatus, MMTToolForDeviceReferenceDisplayModeStatus)] = [
                (.notSupported, .notSupported), (.notEnabled, .notEnabled),
                (.limited, .limited), (.enabled, .enabled),
            ]
            for (status, mirror) in pairs {
                #expect(MMTToolForDeviceReferenceDisplayModeStatus(status) == mirror)
                #expect(status.rawValue == mirror.rawValue)
            }
        }
    }

    #if !SWIFT_PACKAGE
    @Test @MainActor func hingeReportsCurrentSceneOrientationRatherThanCachedRotation() throws {
        let scene = try currentScene()
        let window = UIWindow(windowScene: scene)
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        let orientation = try expectedOrientation(scene)
        let fullScreenSize = scene.screen.fixedCoordinateSpace.bounds.size
        let expectedScreenSize = CGSize(
            width: min(fullScreenSize.width, fullScreenSize.height),
            height: max(fullScreenSize.width, fullScreenSize.height)
        )
        monitor.updateInterfaceOrientation(orientation == .portrait ? .landscapeLeft : .portrait)
        let rotationCount = recorder.transitions.count
        monitor.updateHingeStatus(.closed)
        monitor.updateHingeStatus(.partiallyOpen)
        #expect(recorder.hingeTransitions == [
            .init(from: .closed, to: .partiallyOpen, size: window.bounds.size, screenSize: expectedScreenSize, rotate: orientation),
        ])
        #expect(recorder.transitions.count == rotationCount)
    }

    @MainActor
    private func currentScene() throws -> UIWindowScene {
        try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    }

    @MainActor
    private func expectedOrientation(_ scene: UIWindowScene) throws -> MMTToolForDeviceWindowInterfaceOrientation {
        let orientation: UIInterfaceOrientation
        if #available(iOS 16.0, *) {
            orientation = scene.effectiveGeometry.interfaceOrientation
        } else {
            orientation = scene.interfaceOrientation
        }
        let mapping: [UIInterfaceOrientation: MMTToolForDeviceWindowInterfaceOrientation] = [
            .portrait: .portrait, .portraitUpsideDown: .portraitUpsideDown,
            .landscapeLeft: .landscapeLeft, .landscapeRight: .landscapeRight,
        ]
        return try #require(mapping[orientation])
    }

    @Test @MainActor func resizeCallbacksReadSceneDeviceAndCurrentOrientation() async throws {
        let scene = try currentScene()
        let configured = MMTToolForDevice.configDevice(windowScene: scene)
        let expectedDevice = try #require(configured.version)
        let orientation = try expectedOrientation(scene)
        let fullScreenSize = scene.screen.fixedCoordinateSpace.bounds.size
        let expectedScreenSize = CGSize(
            width: min(fullScreenSize.width, fullScreenSize.height),
            height: max(fullScreenSize.width, fullScreenSize.height)
        )
        let window = UIWindow(windowScene: scene)
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }

        // A resize may arrive before the queued orientation observation.
        monitor.updateInterfaceOrientation(orientation == .portrait ? .landscapeLeft : .portrait)
        resize(window, to: CGSize(width: 310, height: 510))
        resize(window, to: CGSize(width: 330, height: 530))
        try await waitUntil { recorder.phases.last == "end" }
        resize(window, to: CGSize(width: 350, height: 550))
        monitor.stop()

        #expect(recorder.phases == ["begin", "resize", "end", "begin", "cancel"])
        #expect(recorder.events.allSatisfy {
            $0.deviceType == expectedDevice && $0.rotate == orientation && $0.screenSize == expectedScreenSize
        })
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] == "iPhone19,4" {
            #expect(recorder.events.allSatisfy { $0.deviceType == .simulatorIphoneDuo })
        }
        #endif
        #expect(MMTToolForDeviceTool.share.deviceModel === configured)
    }

    @Test @MainActor func deviceDashboardDisplaysScreenDimensionsAndDeviceIdentity() throws {
        func descendants(of view: UIView) -> [UIView] {
            view.subviews.flatMap { [$0] + descendants(of: $0) }
        }

        let scene = try currentScene()
        let window = try #require(scene.windows.first { $0.rootViewController != nil })
        let card = try #require(descendants(of: window).first { $0.accessibilityIdentifier == "deviceInfo" })
        let summary = try #require(card.accessibilityLabel).components(separatedBy: "\n")
        let visibleLabels = descendants(of: card).compactMap { view -> String? in
            guard let label = view as? UILabel, !label.isHidden else { return nil }
            return label.text
        }
        let model = MMTToolForDevice.configDevice(windowScene: scene)
        let pointsFormat = FloatingPointFormatStyle<Double>.number.grouping(.never).precision(.fractionLength(0 ... 3))
        let screenWidth = try Double(#require(model.screenSize?.width)).formatted(pointsFormat)
        let screenHeight = try Double(#require(model.screenSize?.height)).formatted(pointsFormat)
        let isPhone = try #require(model.isPhone as Bool?)
        let isPhoneDuo = try #require(model.isPhoneDuo as Bool?)
        let isPod = try #require(model.isPod as Bool?)
        let isPad = try #require(model.isPad as Bool?)
        let isMac = try #require(model.isMac as Bool?)
        var expected = [
            "screenWidth: \(screenWidth) pt",
            "screenHeight: \(screenHeight) pt",
            "Fold status: Fully open",
            "Version: \(MMTToolForDeviceDevice.version().rawValue)",
            "Type: \(MMTToolForDeviceDevice.type().rawValue)",
            "isPhone: \(isPhone ? "Yes" : "No")",
            "isPhoneDuo: \(isPhoneDuo ? "Yes" : "No")",
            "isPod: \(isPod ? "Yes" : "No")",
            "isPad: \(isPad ? "Yes" : "No")",
            "isMac: \(isMac ? "Yes" : "No")",
        ]
        #if targetEnvironment(simulator)
        let version = try #require(model.version)
        expected.append("Simulator version: \(version.rawValue)")
        #else
        #expect(!visibleLabels.contains { $0.hasPrefix("Simulator version:") })
        #expect(!summary.contains { $0.hasPrefix("Simulator version:") })
        #endif
        for text in expected {
            #expect(visibleLabels.contains(text))
            #expect(summary.contains(text))
        }
    }

    @Test @MainActor func sceneConfigurationAndLiveQueryDoNotChangeSnapshotOrEmitEvents() throws {
        let scene = try currentScene()
        let expected = try expectedOrientation(scene)
        let window = UIWindow(windowScene: scene)
        let configured = MMTToolForDevice.configDevice(windowScene: scene)
        #expect(configured.interfaceOrientation == expected)
        #expect(configured.screenSize == scene.screen.fixedCoordinateSpace.bounds.size)
        #if targetEnvironment(simulator)
        #expect(configured.isSimulator == true)
        let identifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
        if identifier?.hasPrefix("iPad") == true {
            #expect(configured.simulatorFamily == .iPad)
            #expect(try #require(configured.version).rawValue.hasPrefix("simulatorIpad"))
        } else if identifier?.hasPrefix("iPhone") == true {
            #expect(configured.simulatorFamily == .iPhone)
            if identifier == "iPhone19,4" {
                #expect(configured.version == .simulatorIphoneDuo)
            } else {
                #expect(try #require(configured.version).rawValue.hasPrefix("simulatorIphone"))
            }
        }
        #endif
        let modelWithoutScene = MMTToolForDevice.configDevice()
        #expect(MMTToolForDevice.currentInterfaceOrientation(window: window) == expected)
        #expect(MMTToolForDeviceTool.share.deviceModel === modelWithoutScene)
        #expect(modelWithoutScene.interfaceOrientation == .unknown)
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        #expect(MMTToolForDevice.currentInterfaceOrientation(window: window) == expected)
        #expect(recorder.transitions.isEmpty && recorder.events.isEmpty)
    }

    @Test @MainActor func sceneNotificationsSuspendResumeAndDisconnect() throws {
        let scene = try currentScene()
        let window = UIWindow(windowScene: scene)
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        resize(window, to: CGSize(width: 420, height: 620))
        NotificationCenter.default.post(name: UIScene.willDeactivateNotification, object: scene)
        resize(window, to: CGSize(width: 440, height: 640))
        #expect(recorder.phases == ["begin", "cancel"])
        NotificationCenter.default.post(name: UIScene.didActivateNotification, object: scene)
        #expect(monitor.currentSize == CGSize(width: 440, height: 640))
        resize(window, to: CGSize(width: 460, height: 660))
        NotificationCenter.default.post(name: UIScene.didDisconnectNotification, object: scene)
        #expect(recorder.phases == ["begin", "cancel", "begin", "cancel"])
        #expect(!monitor.isMonitoring)
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["MMT_TEST_SCENE_ROTATION"] == "1",
                   "Opt-in: requires a foreground, full-screen scene allowing geometry requests"))
    @available(iOS 16.0, *)
    @MainActor
    func realSceneRotationIntegration() async throws {
        let scene = try currentScene()
        let window = try #require(scene.windows.first { $0.rootViewController != nil })
        let original = scene.effectiveGeometry.interfaceOrientation
        try #require(original != .unknown)
        let target: UIInterfaceOrientation = original == .portrait ? .landscapeLeft : .portrait
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer {
            monitor.stop()
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .init(rawValue: 1 << original.rawValue))) {
                Issue.record("Could not restore original orientation: \($0)")
            }
        }
        for orientation in [target, original] {
            let count = recorder.transitions.count
            var requestError: Error?
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .init(rawValue: 1 << orientation.rawValue))) {
                requestError = $0
            }
            try await waitUntil { recorder.transitions.count > count || requestError != nil }
            try #require(requestError == nil, "Geometry request failed: \(String(describing: requestError))")
            #expect(scene.effectiveGeometry.interfaceOrientation == orientation)
            #expect(try MMTToolForDevice.currentInterfaceOrientation(window: window) == expectedOrientation(scene))
            #expect(recorder.rotationSizes.last == window.bounds.size)
        }
        #expect(recorder.transitions.count == 2)
    }
    #endif
    #elseif os(macOS)
    @Test(arguments: [
        ("MacBook8,1", MMTToolForDeviceType.macBook, MMTToolForDeviceVersion.macBook12Inch2015),
        ("Mac14,2", .macBookAir, .macBookAir13InchM2),
        ("MacBookPro18,3", .macBookPro, .macBookPro14InchM1ProOrMax),
        ("MacBookPro18,4", .macBookPro, .macBookPro14InchM1ProOrMax),
        ("iMac21,1", .iMac, .iMac24InchM1), ("Macmini9,1", .macMini, .macMiniM1),
        ("Mac13,2", .macStudio, .macStudioM1Ultra), ("Mac14,8", .macPro, .macPro2023),
    ])
    func macModelAliases(identifier: String, family: MMTToolForDeviceType, version: MMTToolForDeviceVersion) {
        let result = MMTToolForDeviceMacDeviceIdentity.resolve(identifier)
        #expect(result.type == family)
        #expect(result.version == version)
    }

    @Test(arguments: [
        (Optional("MacBookAir1,1"), MMTToolForDeviceType.macBookAir),
        ("MacBookPro1,1", .macBookPro), ("MacBook1,1", .macBook),
        ("iMacPro1,1", .iMac), ("Macmini1,1", .macMini),
        ("MacPro1,1", .macPro), ("Xserve1,1", .xserve),
        ("Mac99,99", .unknown), ("invalid", .unknown), ("", .unknown), (nil, .unknown)
    ])
    func macUnknownModelsPreserveRecognizedFamily(identifier: String?, family: MMTToolForDeviceType) {
        let result = MMTToolForDeviceMacDeviceIdentity.resolve(identifier)
        #expect(result.type == family)
        #expect(result.version == .unknown)
    }

    @Test @MainActor func macConfigurationWithAndWithoutScreen() throws {
        _ = NSApplication.shared
        let identity = MMTToolForDeviceMacDeviceIdentity.current()
        let withoutScreen = MMTToolForDevice.configDevice()
        #expect(withoutScreen.screenSize == nil)
        #expect(withoutScreen.type == identity.type && withoutScreen.version == identity.version)
        #expect(withoutScreen.isSimulator == false && withoutScreen.simulatorFamily == nil)
        #expect(withoutScreen.isMac == true)
        #expect(withoutScreen.isPhone == false && withoutScreen.isPhoneDuo == false)
        #expect(withoutScreen.isPod == false && withoutScreen.isPad == false)
        #expect(withoutScreen.iphoneDuoFoldStatus == .full)
        #expect(withoutScreen.hingeStatus == .fullyOpen)
        let screen = try #require(NSScreen.main, "Screen configuration tests require a logged-in desktop session")
        let withScreen = MMTToolForDevice.configDevice(screen: screen)
        #expect(withScreen.screenSize == screen.frame.size)
        #expect(withScreen !== withoutScreen)
        #expect(MMTToolForDeviceTool.share.deviceModel === withScreen)
    }

    @Test @MainActor func windowCloseCancelsAndStopsObservation() {
        let window = makeWindow()
        let recorder = MMTToolForDeviceTestRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [recorder])
        defer { monitor.stop() }
        resize(window, to: CGSize(width: 420, height: 620))
        window.close()
        #expect(!monitor.isMonitoring)
        #expect(recorder.phases == ["begin", "cancel"])
    }
    #endif
}

@MainActor
private final class MMTToolForDeviceTestRecorder: MMTToolForDeviceWindowSizeMonitorDelegate {
    struct Event: Equatable {
        let phase: String
        let size: CGSize
        let screenSize: CGSize
        let deviceType: MMTToolForDeviceVersion
        let rotate: MMTToolForDeviceWindowInterfaceOrientation
    }

    var events: [Event] = []
    var phases: [String] {
        events.map(\.phase)
    }

    weak var lastMonitor: MMTToolForDeviceWindowSizeMonitor?
    var onBegin: (() -> Void)?

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        lastMonitor = monitor
        events.append(.init(phase: "begin", size: size, screenSize: screenSize, deviceType: deviceType, rotate: rotate))
        onBegin?()
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        events.append(.init(phase: "resize", size: size, screenSize: screenSize, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        events.append(.init(phase: "end", size: size, screenSize: screenSize, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        events.append(.init(phase: "cancel", size: size, screenSize: screenSize, deviceType: deviceType, rotate: rotate))
    }

    #if os(iOS)
    struct Transition: Equatable {
        let from: MMTToolForDeviceWindowInterfaceOrientation
        let to: MMTToolForDeviceWindowInterfaceOrientation
    }

    struct HingeTransition: Equatable {
        let from: MMTToolForDeviceHingeStatus
        let to: MMTToolForDeviceHingeStatus
        let size: CGSize
        let screenSize: CGSize
        let rotate: MMTToolForDeviceWindowInterfaceOrientation
    }

    var hingeTransitions: [HingeTransition] = []
    var transitions: [Transition] = []
    var orientations: [MMTToolForDeviceWindowInterfaceOrientation] = []
    var rotationSizes: [CGSize] = []
    var rotationScreenSizes: [CGSize] = []
    var rotationHingeStatuses: [MMTToolForDeviceHingeStatus] = []
    var initialHingeStatuses: [MMTToolForDeviceHingeStatus] = []
    var onRotate: (() -> Void)?

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, screenSize: CGSize, hingeStatus: MMTToolForDeviceHingeStatus) {
        orientations.append(to)
        transitions.append(.init(from: from, to: to))
        rotationSizes.append(size)
        rotationScreenSizes.append(screenSize)
        rotationHingeStatuses.append(hingeStatus)
        onRotate?()
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didChangeHingeFrom from: MMTToolForDeviceHingeStatus, to: MMTToolForDeviceHingeStatus, size: CGSize, screenSize: CGSize, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        hingeTransitions.append(.init(from: from, to: to, size: size, screenSize: screenSize, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didObserveInitialHingeStatus status: MMTToolForDeviceHingeStatus) {
        initialHingeStatuses.append(status)
    }

    struct Mode: Equatable {
        let bounds: CGRect
        let scale: CGFloat
    }

    var brightnesses: [CGFloat] = []
    var modes: [Mode] = []
    var capturedStates: [Bool] = []
    var referenceStatuses: [MMTToolForDeviceReferenceDisplayModeStatus] = []

    func screenDidChangeBrightness(_ brightness: CGFloat) {
        brightnesses.append(brightness)
    }

    func screenDidChangeMode(bounds: CGRect, scale: CGFloat) {
        modes.append(.init(bounds: bounds, scale: scale))
    }

    func screenDidChangeCaptured(_ isCaptured: Bool) {
        capturedStates.append(isCaptured)
    }

    func screenDidChangeReferenceDisplayModeStatus(_ status: MMTToolForDeviceReferenceDisplayModeStatus) {
        referenceStatuses.append(status)
    }
    #endif
}

#if os(iOS)
@MainActor
private final class MMTToolForDeviceTransitionOnlyRecorder: MMTToolForDeviceWindowSizeMonitorDelegate {
    var transitions: [MMTToolForDeviceTestRecorder.Transition] = []
    var sizes: [CGSize] = []

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, screenSize: CGSize, hingeStatus: MMTToolForDeviceHingeStatus) {
        transitions.append(.init(from: from, to: to))
        sizes.append(size)
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
}

@MainActor
private final class MMTToolForDeviceTransitionController: UIViewController {
    var coordinator: UIViewControllerTransitionCoordinator?
    override var transitionCoordinator: UIViewControllerTransitionCoordinator? {
        coordinator
    }
}

@MainActor
private final class MMTToolForDeviceTestTransitionCoordinator: NSObject, UIViewControllerTransitionCoordinator {
    var completions: [(UIViewControllerTransitionCoordinatorContext) -> Void] = []
    let isAnimated = true
    let presentationStyle = UIModalPresentationStyle.none
    let initiallyInteractive = false
    let isInterruptible = false
    let isInteractive = false
    var isCancelled = false
    let transitionDuration: TimeInterval = 0.3
    let percentComplete: CGFloat = 0
    let completionVelocity: CGFloat = 0
    let completionCurve = UIView.AnimationCurve.easeInOut
    let containerView = UIView()
    let targetTransform = CGAffineTransform(rotationAngle: .pi / 2)

    func complete() {
        let callbacks = completions
        completions = []
        callbacks.forEach { $0(self) }
    }

    func animate(alongsideTransition animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
                 completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?) -> Bool
    {
        animation?(self)
        if let completion { completions.append(completion) }
        return true
    }

    func animateAlongsideTransition(in view: UIView?, animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
                                    completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?) -> Bool
    {
        animate(alongsideTransition: animation, completion: completion)
    }

    func notifyWhenInteractionEnds(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func notifyWhenInteractionChanges(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func viewController(forKey key: UITransitionContextViewControllerKey) -> UIViewController? {
        nil
    }

    func view(forKey key: UITransitionContextViewKey) -> UIView? {
        nil
    }
}
#endif
