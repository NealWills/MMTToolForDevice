import XCTest
import UIKit
@testable import MMTToolForDevice

class Tests: XCTestCase {
    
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
        XCTAssertEqual(model.type, Device.type())
        XCTAssertEqual(model.version, Device.version())
        XCTAssertEqual(model.isSimulator, Device.isSimulator())
    }

    func testSimulatorScreenSizesInBothOrientations() {
        let cases: [(UIUserInterfaceIdiom, CGFloat, CGFloat, Version)] = [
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
                    SimulatorDeviceVersion.resolve(screenSize: size, idiom: idiom),
                    expected,
                    "\(idiom): \(size)"
                )
            }
        }
    }

    func testSimulatorIpadSharedDimensions() {
        let cases: [(CGFloat, CGFloat, String, Version)] = [
            (768, 1024, "iPad11,1", .simulatorIpad7_9Inch),
            (768, 1024, "iPad6,11", .simulatorIpad9_7Inch),
            (820, 1180, "iPad14,8", .simulatorIpad11Inch),
            (820, 1180, "iPad13,18", .simulatorIpad10_9Inch),
            (1024, 1366, "iPad16,10", .simulatorIpad13Inch),
            (1024, 1366, "iPad14,5", .simulatorIpad12_9Inch)
        ]
        for (width, height, identifier, expected) in cases {
            XCTAssertEqual(
                SimulatorDeviceVersion.resolve(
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
            SimulatorDeviceVersion.resolve(screenSize: nil, idiom: .pad, modelIdentifier: "iPad11,1"),
            .simulator
        )
        for (size, idiom) in [
            (CGSize(width: 400, height: 844), UIUserInterfaceIdiom.phone),
            (CGSize(width: 390, height: 844), .pad),
            (CGSize(width: 820, height: 1180), .phone),
            (CGSize(width: 390, height: 844), .unspecified)
        ] {
            XCTAssertEqual(SimulatorDeviceVersion.resolve(screenSize: size, idiom: idiom), .simulator)
        }
    }

    func testSimulatorFamilyOverridesCompatibilityModeIdiom() {
        XCTAssertEqual(
            SimulatorDeviceVersion.resolve(
                screenSize: CGSize(width: 820, height: 1180),
                idiom: .phone,
                modelIdentifier: "iPad15,7"
            ),
            .simulatorIpad10_9Inch
        )
        XCTAssertEqual(
            SimulatorDeviceVersion.resolve(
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
        XCTAssertEqual(Device.version(), .simulator)
        #endif
    }
    
    func testPerformanceExample() {
        // This is an example of a performance test case.
        self.measure() {
            // Put the code you want to measure the time of here.
        }
    }
    
}
