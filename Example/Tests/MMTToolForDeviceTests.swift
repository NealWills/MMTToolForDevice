import XCTest
import UIKit
@testable import MMTToolForDevice

class MMTToolForDeviceTests: XCTestCase {
    private let expectedInterfaceOrientations: [UIInterfaceOrientation: MMTToolForDeviceWindowInterfaceOrientation] = [
        .portrait: .portrait,
        .portraitUpsideDown: .portraitUpsideDown,
        .landscapeLeft: .landscapeLeft,
        .landscapeRight: .landscapeRight
    ]

    
    override func setUp() {
        super.setUp()
        // Put setup code here. This method is called before the invocation of each test method in the class.
    }
    
    override func tearDown() {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
        super.tearDown()
    }
    
    func testExample() {
        // This is an example of a functional test case.
        XCTAssert(true, "Pass")
    }

    @MainActor
    func testDeviceConfigurationWithoutWindowScene() async {
        let model = MMTToolForDevice.configDevice(windowScene: nil)

        XCTAssertNil(model.screenWidth)
        XCTAssertNil(model.screenHeight)
        XCTAssertEqual(model.interfaceOrientation, .unknown)
        XCTAssertEqual(model.type, MMTToolForDeviceDevice.type())
        XCTAssertEqual(model.version, MMTToolForDeviceDevice.version())
        XCTAssertEqual(model.isSimulator, MMTToolForDeviceDevice.isSimulator())
        #if targetEnvironment(simulator)
        let identifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
        if identifier?.hasPrefix("iPad") == true {
            XCTAssertEqual(model.simulatorFamily, .iPad)
        } else if identifier?.hasPrefix("iPhone") == true {
            XCTAssertEqual(model.simulatorFamily, .iPhone)
        } else {
            XCTAssertNotNil(model.simulatorFamily)
        }
        #else
        XCTAssertNil(model.simulatorFamily)
        #endif
    }

    @MainActor
    func testDeviceConfigurationCapturesCurrentInterfaceOrientation() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let orientation: UIInterfaceOrientation
        if #available(iOS 16.0, *) {
            orientation = scene.effectiveGeometry.interfaceOrientation
        } else {
            orientation = scene.interfaceOrientation
        }

        let expected = try XCTUnwrap(expectedInterfaceOrientations[orientation])
        XCTAssertEqual(MMTToolForDevice.configDevice(windowScene: scene).interfaceOrientation, expected)
    }

    func testSimulatorFamilyPrefersModelIdentifierAndFallsBackToIdiom() {
        let cases: [(UIUserInterfaceIdiom, String?, MMTToolForDeviceSimulatorFamily)] = [
            (.phone, "iPad15,7", .iPad),
            (.pad, "iPhone18,3", .iPhone),
            (.phone, "iPod9,1", .iPod),
            (.pad, nil, .iPad),
            (.phone, "Unrecognized", .iPhone),
            (.unspecified, nil, .unknown)
        ]
        for (idiom, identifier, expected) in cases {
            XCTAssertEqual(
                MMTToolForDeviceSimulatorDeviceVersion.resolveFamily(idiom: idiom, modelIdentifier: identifier),
                expected
            )
        }
    }

    @MainActor
    func testCurrentInterfaceOrientationReadsSceneWithoutChangingConfigurationOrEmittingEvents() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let systemOrientation: UIInterfaceOrientation
        if #available(iOS 16.0, *) {
            systemOrientation = scene.effectiveGeometry.interfaceOrientation
        } else {
            systemOrientation = scene.interfaceOrientation
        }
        let expected = try XCTUnwrap(expectedInterfaceOrientations[systemOrientation])
        let window = UIWindow(windowScene: scene)
        let unconnectedWindow = UIWindow(frame: .zero)
        let model = MMTToolForDevice.configDevice()

        XCTAssertEqual(MMTToolForDevice.currentInterfaceOrientation(window: window), expected)
        XCTAssertEqual(MMTToolForDevice.currentInterfaceOrientation(window: unconnectedWindow), .unknown)
        XCTAssertTrue(MMTToolForDeviceTool.share.deviceModel === model)
        XCTAssertEqual(model.interfaceOrientation, .unknown)

        let delegate = MMTToolForDeviceWindowResizeRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [delegate])
        defer { monitor.stop() }
        XCTAssertEqual(MMTToolForDevice.currentInterfaceOrientation(window: window), expected)
        XCTAssertTrue(delegate.orientations.isEmpty)
        XCTAssertTrue(delegate.transitions.isEmpty)
        XCTAssertTrue(delegate.events.isEmpty)
    }

    func testSimulatorScreenSizesInBothOrientations() {
        let cases: [(UIUserInterfaceIdiom, CGFloat, CGFloat, MMTToolForDeviceVersion)] = [
            (.phone, 320, 568, .simulatorIphone4_0Inch),
            (.phone, 375, 667, .simulatorIphone4_7Inch),
            (.phone, 414, 736, .simulatorIphone5_5Inch),
            (.phone, 375, 812, .simulatorIphone5_8Inch),
            (.phone, 390, 844, .simulatorIphone6_1Inch),
            (.phone, 393, 852, .simulatorIphone6_1Inch),
            (.phone, 414, 896, .simulatorIphone6_1Inch),
            (.phone, 402, 874, .simulatorIphone6_3Inch),
            (.phone, 420, 912, .simulatorIphone6_5Inch),
            (.phone, 428, 926, .simulatorIphone6_7Inch),
            (.phone, 430, 932, .simulatorIphone6_7Inch),
            (.phone, 440, 956, .simulatorIphone6_9Inch),
            (.pad, 768, 1024, .simulatorIpad9_7Inch),
            (.pad, 744, 1133, .simulatorIpad8_3Inch),
            (.pad, 810, 1080, .simulatorIpad10_2Inch),
            (.pad, 834, 1112, .simulatorIpad10_5Inch),
            (.pad, 820, 1180, .simulatorIpad10_9Inch),
            (.pad, 834, 1194, .simulatorIpad11Inch),
            (.pad, 834, 1210, .simulatorIpad11Inch),
            (.pad, 1024, 1366, .simulatorIpad12_9Inch),
            (.pad, 1032, 1376, .simulatorIpad13Inch)
        ]
        for (idiom, width, height, expected) in cases {
            for size in [CGSize(width: width, height: height), CGSize(width: height, height: width)] {
                XCTAssertEqual(
                    MMTToolForDeviceSimulatorDeviceVersion.resolve(screenSize: size, idiom: idiom),
                    expected,
                    "\(idiom): \(size)"
                )
            }
        }
    }

    func testSimulatorIpadSharedDimensions() {
        let cases: [(CGFloat, CGFloat, String, MMTToolForDeviceVersion)] = [
            (768, 1024, "iPad11,1", .simulatorIpad7_9Inch),
            (768, 1024, "iPad6,11", .simulatorIpad9_7Inch),
            (820, 1180, "iPad14,8", .simulatorIpad11Inch),
            (820, 1180, "iPad13,18", .simulatorIpad10_9Inch),
            (1024, 1366, "iPad16,10", .simulatorIpad13Inch),
            (1024, 1366, "iPad14,5", .simulatorIpad12_9Inch)
        ]
        for (width, height, identifier, expected) in cases {
            XCTAssertEqual(
                MMTToolForDeviceSimulatorDeviceVersion.resolve(
                    screenSize: CGSize(width: width, height: height),
                    idiom: .pad,
                    modelIdentifier: identifier
                ),
                expected,
                identifier
            )
        }
    }

    func testSimulatorFallbacks() {
        XCTAssertEqual(
            MMTToolForDeviceSimulatorDeviceVersion.resolve(screenSize: nil, idiom: .pad, modelIdentifier: "iPad11,1"),
            .simulator
        )
        for (size, idiom) in [
            (CGSize(width: 400, height: 844), UIUserInterfaceIdiom.phone),
            (CGSize(width: 390, height: 844), .pad),
            (CGSize(width: 820, height: 1180), .phone),
            (CGSize(width: 390, height: 844), .unspecified)
        ] {
            XCTAssertEqual(MMTToolForDeviceSimulatorDeviceVersion.resolve(screenSize: size, idiom: idiom), .simulator)
        }
    }

    func testSimulatorFamilyOverridesCompatibilityModeIdiom() {
        XCTAssertEqual(
            MMTToolForDeviceSimulatorDeviceVersion.resolve(
                screenSize: CGSize(width: 820, height: 1180),
                idiom: .phone,
                modelIdentifier: "iPad15,7"
            ),
            .simulatorIpad10_9Inch
        )
        XCTAssertEqual(
            MMTToolForDeviceSimulatorDeviceVersion.resolve(
                screenSize: CGSize(width: 320, height: 568),
                idiom: .phone,
                modelIdentifier: "iPod9,1"
            ),
            .simulator
        )
    }

    @MainActor
    func testSimulatorConfigurationWithWindowScene() async throws {
        #if targetEnvironment(simulator)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let model = MMTToolForDevice.configDevice(windowScene: scene)
        let identifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
        let isPad = identifier?.hasPrefix("iPad") ?? (UIDevice.current.userInterfaceIdiom == .pad)
        let prefix = isPad ? "simulatorIpad" : "simulatorIphone"

        XCTAssertEqual(model.isSimulator, true)
        XCTAssertEqual(model.type, .simulator)
        XCTAssertTrue(
            try XCTUnwrap(model.version).rawValue.hasPrefix(prefix),
            "Version: \(String(describing: model.version)), screen: \(scene.screen.fixedCoordinateSpace.bounds), "
                + "idiom: \(UIDevice.current.userInterfaceIdiom.rawValue), "
                + "identifier: \(ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? "nil")"
        )
        XCTAssertEqual(model.screenWidth, scene.screen.fixedCoordinateSpace.bounds.width)
        XCTAssertEqual(model.screenHeight, scene.screen.fixedCoordinateSpace.bounds.height)
        XCTAssertEqual(MMTToolForDeviceDevice.version(), .simulator)
        #endif
    }
    
    @MainActor
    func testWindowResizeLifecycleAndDebounce() async throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        let delegate = MMTToolForDeviceWindowResizeRecorder()
        monitor.addDelegate(delegate)
        monitor.start()
        monitor.start()
        window.layoutIfNeeded()
        XCTAssertTrue(delegate.events.isEmpty)

        resize(window, to: CGSize(width: 420, height: 620))
        resize(window, to: CGSize(width: 420, height: 620))
        try await Task.sleep(nanoseconds: 150_000_000)
        resize(window, to: CGSize(width: 460, height: 640))
        XCTAssertEqual(delegate.events.map(\.phase), ["begin", "resize"])
        XCTAssertEqual(delegate.events.map(\.size), [
            CGSize(width: 420, height: 620), CGSize(width: 460, height: 640)
        ])

        let ended = expectation(description: "Resize settles")
        delegate.onEnd = { ended.fulfill() }
        try await Task.sleep(nanoseconds: 150_000_000)
        XCTAssertEqual(delegate.events.map(\.phase), ["begin", "resize"])
        await fulfillment(of: [ended], timeout: 2)
        XCTAssertEqual(delegate.events.map(\.phase), ["begin", "resize", "end"])
        XCTAssertEqual(delegate.events.last?.size, CGSize(width: 460, height: 640))
        XCTAssertEqual(monitor.currentSize, CGSize(width: 460, height: 640))
        monitor.stop()
        XCTAssertEqual(delegate.events.count, 3)
    }

    @MainActor
    func testWindowMonitorsAreIndependentAndStopCancels() async {
        let first = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let second = UIWindow(frame: CGRect(x: 0, y: 0, width: 500, height: 700))
        let firstMonitor = MMTToolForDeviceWindowSizeMonitor(window: first)
        let secondMonitor = MMTToolForDeviceWindowSizeMonitor(window: second)
        let firstDelegate = MMTToolForDeviceWindowResizeRecorder()
        let secondDelegate = MMTToolForDeviceWindowResizeRecorder()
        firstMonitor.addDelegate(firstDelegate)
        secondMonitor.addDelegate(secondDelegate)
        firstMonitor.start()
        secondMonitor.start()
        resize(first, to: CGSize(width: 420, height: 620))
        XCTAssertTrue(secondDelegate.events.isEmpty)
        resize(second, to: CGSize(width: 540, height: 740))
        firstMonitor.stop()
        firstMonitor.stop()
        resize(first, to: CGSize(width: 440, height: 640))

        let ended = expectation(description: "Other window still ends")
        secondDelegate.onEnd = { ended.fulfill() }
        await fulfillment(of: [ended], timeout: 2)
        XCTAssertEqual(firstDelegate.events.map(\.phase), ["begin", "cancel"])
        XCTAssertEqual(firstDelegate.events.last?.size, CGSize(width: 420, height: 620))
        XCTAssertEqual(secondDelegate.events.map(\.phase), ["begin", "end"])

        firstMonitor.start()
        XCTAssertEqual(firstMonitor.currentSize, CGSize(width: 440, height: 640))
        resize(first, to: CGSize(width: 450, height: 650))
        XCTAssertEqual(firstDelegate.events.map(\.phase), ["begin", "cancel", "begin"])
        firstMonitor.stop()
        secondMonitor.stop()
    }

    @MainActor
    func testWindowResizeSuspendsAndResumes() async {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        let delegate = MMTToolForDeviceWindowResizeRecorder()
        monitor.addDelegate(delegate)
        monitor.start()
        resize(window, to: CGSize(width: 420, height: 620))
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        resize(window, to: CGSize(width: 440, height: 640))
        XCTAssertEqual(delegate.events.map(\.phase), ["begin", "cancel"])
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertEqual(monitor.currentSize, CGSize(width: 440, height: 640))
        resize(window, to: CGSize(width: 460, height: 660))
        let ended = expectation(description: "Resumed resize ends")
        delegate.onEnd = { ended.fulfill() }
        await fulfillment(of: [ended], timeout: 2)
        XCTAssertEqual(delegate.events.map(\.phase), ["begin", "cancel", "begin", "end"])
        XCTAssertEqual(delegate.events.last?.size, CGSize(width: 460, height: 660))
        monitor.stop()
    }

    @MainActor
    func testMultipleWindowDelegatesAndRemoval() async {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        let first = MMTToolForDeviceWindowResizeRecorder()
        let second = MMTToolForDeviceWindowResizeRecorder()
        XCTAssertTrue(monitor.start(delegates: [first, second, first]) === monitor)
        XCTAssertTrue(monitor.isMonitoring)
        resize(window, to: CGSize(width: 420, height: 620))
        resize(window, to: CGSize(width: 440, height: 640))
        let ended = expectation(description: "Both delegates receive end")
        ended.expectedFulfillmentCount = 2
        first.onEnd = { ended.fulfill() }
        second.onEnd = { ended.fulfill() }
        await fulfillment(of: [ended], timeout: 2)
        XCTAssertEqual(first.events.map(\.phase), ["begin", "resize", "end"])
        XCTAssertEqual(first.events.map(\.phase), second.events.map(\.phase))
        XCTAssertEqual(first.events.map(\.size), second.events.map(\.size))

        monitor.removeDelegate(second)
        resize(window, to: CGSize(width: 460, height: 660))
        monitor.stop()
        XCTAssertEqual(first.events.map(\.phase), ["begin", "resize", "end", "begin", "cancel"])
        XCTAssertEqual(second.events.map(\.phase), ["begin", "resize", "end"])
    }

    @MainActor
    func testWindowDelegatesAreWeakAndCanRemoveThemselves() async {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        let remaining = MMTToolForDeviceWindowResizeRecorder()
        var released: MMTToolForDeviceWindowResizeRecorder? = MMTToolForDeviceWindowResizeRecorder()
        weak var weakDelegate = released
        if let released = released { monitor.addDelegate(released) }
        monitor.addDelegate(remaining)
        released = nil
        XCTAssertNil(weakDelegate)

        let oneShot = MMTToolForDeviceWindowResizeRecorder()
        oneShot.onBegin = { [weak oneShot, weak monitor] in
            if let oneShot = oneShot { monitor?.removeDelegate(oneShot) }
        }
        monitor.addDelegate(oneShot)
        monitor.start()
        resize(window, to: CGSize(width: 420, height: 620))
        resize(window, to: CGSize(width: 440, height: 640))
        monitor.stop()
        XCTAssertEqual(oneShot.events.map(\.phase), ["begin"])
        XCTAssertEqual(remaining.events.map(\.phase), ["begin", "resize", "cancel"])
    }

    @MainActor
    func testPublicDelegateRegistrationManagesWindowMonitors() async {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let otherWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 500, height: 700))
        let first = MMTToolForDeviceWindowResizeRecorder()
        let second = MMTToolForDeviceWindowResizeRecorder()
        let other = MMTToolForDeviceWindowResizeRecorder()
        MMTToolForDevice.addDelegate(first, window: window)
        MMTToolForDevice.addDelegate(first, window: window)
        MMTToolForDevice.addDelegate(second, window: window)
        MMTToolForDevice.addDelegate(other, window: otherWindow)
        resize(window, to: CGSize(width: 420, height: 620))
        XCTAssertEqual(first.events.map(\.phase), ["begin"])
        XCTAssertEqual(second.events.map(\.phase), ["begin"])
        XCTAssertTrue(first.lastMonitor === second.lastMonitor)
        XCTAssertTrue(other.events.isEmpty)
        resize(otherWindow, to: CGSize(width: 520, height: 720))
        XCTAssertFalse(first.lastMonitor === other.lastMonitor)

        MMTToolForDevice.removeDelegate(second, window: window)
        resize(window, to: CGSize(width: 440, height: 640))
        XCTAssertEqual(first.events.map(\.phase), ["begin", "resize"])
        XCTAssertEqual(second.events.map(\.phase), ["begin"])
        MMTToolForDevice.removeDelegate(first, window: window)
        XCTAssertNil(first.lastMonitor)
        XCTAssertEqual(other.lastMonitor?.isMonitoring, true)
        MMTToolForDevice.addDelegate(first, window: window)
        resize(window, to: CGSize(width: 460, height: 660))
        XCTAssertEqual(first.events.map(\.phase), ["begin", "resize", "begin"])
        MMTToolForDevice.removeDelegate(first, window: window)
        MMTToolForDevice.removeDelegate(other, window: otherWindow)
    }

    @MainActor
    func testRegistrationPrunesMonitorForReleasedWindow() async {
        let listener = MMTToolForDeviceWindowResizeRecorder()
        weak var releasedWindow: UIWindow?
        autoreleasepool {
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
            releasedWindow = window
            MMTToolForDevice.addDelegate(listener, window: window)
            resize(window, to: CGSize(width: 420, height: 620))
            XCTAssertNotNil(listener.lastMonitor)
        }
        XCTAssertNil(releasedWindow)

        let nextWindow = UIWindow(frame: CGRect(x: 0, y: 0, width: 500, height: 700))
        MMTToolForDevice.addDelegate(listener, window: nextWindow)
        XCTAssertNil(listener.lastMonitor)
        resize(nextWindow, to: CGSize(width: 520, height: 720))
        XCTAssertEqual(listener.events.map(\.phase), ["begin", "begin"])
        MMTToolForDevice.removeDelegate(listener, window: nextWindow)
    }

    @MainActor
    private func resize(_ window: UIWindow, to size: CGSize) {
        window.bounds.size = size
        window.layoutIfNeeded()
    }

    @MainActor
    func testInterfaceRotationIsIndependentOfWindowSizeAndOtherMonitors() async {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let otherWindow = UIWindow(frame: window.frame)
        let first = MMTToolForDeviceWindowResizeRecorder()
        let second = MMTToolForDeviceWindowResizeRecorder()
        let other = MMTToolForDeviceWindowResizeRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [first, second, first])
        let otherMonitor = MMTToolForDeviceWindowSizeMonitor(window: otherWindow).start(delegates: [other])
        defer {
            monitor.stop()
            otherMonitor.stop()
        }

        monitor.updateInterfaceOrientation(.portrait)
        otherMonitor.updateInterfaceOrientation(.portrait)
        XCTAssertTrue(first.orientations.isEmpty)
        XCTAssertTrue(first.transitions.isEmpty)
        resize(window, to: CGSize(width: 500, height: 600))
        monitor.updateInterfaceOrientation(.portrait)
        XCTAssertTrue(first.orientations.isEmpty)
        let resizeCount = first.events.count

        monitor.updateInterfaceOrientation(.landscapeLeft)
        monitor.updateInterfaceOrientation(.landscapeLeft)
        monitor.updateInterfaceOrientation(.landscapeRight)
        monitor.updateInterfaceOrientation(.unknown)
        monitor.updateInterfaceOrientation(.landscapeRight)
        XCTAssertEqual(first.orientations, [.landscapeLeft, .landscapeRight])
        XCTAssertEqual(first.orientations, second.orientations)
        XCTAssertTrue(other.orientations.isEmpty)
        XCTAssertEqual(first.transitions.map { $0.from }, [.portrait, .landscapeLeft])
        XCTAssertEqual(first.transitions.map { $0.to }, first.orientations)
        XCTAssertEqual(second.transitions.map { $0.from }, [.portrait, .landscapeLeft])
        XCTAssertEqual(second.transitions.map { $0.to }, second.orientations)
        XCTAssertTrue(other.transitions.isEmpty)
        XCTAssertEqual(first.events.count, resizeCount)
        XCTAssertEqual(window.bounds.size, CGSize(width: 500, height: 600))

        monitor.removeDelegate(second)
        monitor.updateInterfaceOrientation(.portraitUpsideDown)
        XCTAssertEqual(first.orientations, [.landscapeLeft, .landscapeRight, .portraitUpsideDown])
        XCTAssertEqual(second.orientations, [.landscapeLeft, .landscapeRight])
        XCTAssertEqual(first.transitions.map { $0.from }, [.portrait, .landscapeLeft, .landscapeRight])
        XCTAssertEqual(first.transitions.map { $0.to }, first.orientations)
        XCTAssertEqual(second.transitions.count, 2)
    }

    @MainActor
    func testInterfaceRotationSuspensionStopAndRestart() async {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let delegate = MMTToolForDeviceWindowResizeRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [delegate])
        defer { monitor.stop() }
        monitor.updateInterfaceOrientation(.portrait)
        monitor.updateInterfaceOrientation(.landscapeLeft)

        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        monitor.updateInterfaceOrientation(.landscapeRight)
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        monitor.updateInterfaceOrientation(.landscapeRight)
        XCTAssertEqual(delegate.orientations, [.landscapeLeft])
        monitor.updateInterfaceOrientation(.portrait)
        XCTAssertEqual(delegate.orientations, [.landscapeLeft, .portrait])

        monitor.stop()
        monitor.updateInterfaceOrientation(.portraitUpsideDown)
        XCTAssertEqual(delegate.orientations, [.landscapeLeft, .portrait])
        monitor.start()
        monitor.updateInterfaceOrientation(.landscapeRight)
        XCTAssertEqual(delegate.orientations, [.landscapeLeft, .portrait])
        monitor.updateInterfaceOrientation(.landscapeLeft)
        XCTAssertEqual(delegate.orientations, [.landscapeLeft, .portrait, .landscapeLeft])
        XCTAssertEqual(delegate.transitions.map { $0.from }, [.portrait, .landscapeRight, .landscapeRight])
        XCTAssertEqual(delegate.transitions.map { $0.to }, delegate.orientations)
    }

    @MainActor
    func testSceneGeometryChangesDeliverInterfaceRotation() async throws {
        guard #available(iOS 16.0, *) else {
            throw XCTSkip("Programmatic scene geometry requests require iOS 16.")
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = try XCTUnwrap(scene.windows.first { $0.rootViewController != nil })
        let original = scene.effectiveGeometry.interfaceOrientation
        XCTAssertNotEqual(original, .unknown)
        let target: UIInterfaceOrientation = original == .portrait ? .landscapeLeft : .portrait
        let delegate = MMTToolForDeviceWindowResizeRecorder()
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window).start(delegates: [delegate])
        defer { monitor.stop() }
        XCTAssertTrue(delegate.orientations.isEmpty)

        for orientation in [target, original] {
            let expectedOrientation = try XCTUnwrap(expectedInterfaceOrientations[orientation])
            let rotated = expectation(description: "Scene rotates to \(orientation.rawValue)")
            delegate.onRotate = { rotated.fulfill() }
            let mask = UIInterfaceOrientationMask(rawValue: 1 << orientation.rawValue)
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { error in
                XCTFail("Scene rotation failed: \(error)")
                rotated.fulfill()
            }
            await fulfillment(of: [rotated], timeout: 5)
            XCTAssertEqual(scene.effectiveGeometry.interfaceOrientation, orientation)
            XCTAssertEqual(delegate.orientations.last, expectedOrientation)
        }
        XCTAssertEqual(delegate.orientations.count, 2)
    }

    func testPerformanceExample() {
        // This is an example of a performance test case.
        self.measure() {
            // Put the code you want to measure the time of here.
        }

    }
    
}

@MainActor
private final class MMTToolForDeviceWindowResizeRecorder: MMTToolForDeviceWindowSizeMonitorDelegate {
    var events: [(phase: String, size: CGSize)] = []
    var orientations: [MMTToolForDeviceWindowInterfaceOrientation] = []
    var transitions: [(from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation)] = []
    weak var lastMonitor: MMTToolForDeviceWindowSizeMonitor?
    var onEnd: (() -> Void)?
    var onBegin: (() -> Void)?
    var onRotate: (() -> Void)?

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation) {
        transitions.append((from, to))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateTo orientation: MMTToolForDeviceWindowInterfaceOrientation) {
        lastMonitor = monitor
        orientations.append(orientation)
        onRotate?()
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize) {
        lastMonitor = monitor
        events.append(("begin", size))
        onBegin?()
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize) {
        events.append(("resize", size))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize) {
        events.append(("end", size))
        onEnd?()
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize) {
        events.append(("cancel", size))
    }
}
