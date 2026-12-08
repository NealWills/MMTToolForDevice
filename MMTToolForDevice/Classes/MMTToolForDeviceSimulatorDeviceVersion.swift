#if os(iOS)
import UIKit

enum MMTToolForDeviceSimulatorDeviceVersion {
    @MainActor
    static func current(screenSize: CGSize?) -> MMTToolForDeviceVersion {
        resolve(
            screenSize: screenSize,
            idiom: UIDevice.current.userInterfaceIdiom,
            modelIdentifier: ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
        )
    }

    static func resolve(
        screenSize: CGSize?,
        idiom: UIUserInterfaceIdiom,
        modelIdentifier: String? = nil
    ) -> MMTToolForDeviceVersion {
        guard let screenSize = screenSize else { return .simulator }
        let width = min(screenSize.width, screenSize.height)
        let height = max(screenSize.width, screenSize.height)
        var deviceIdiom = idiom
        // An iPhone-only app can report .phone while running on an iPad simulator.
        if let modelIdentifier = modelIdentifier {
            if modelIdentifier.hasPrefix("iPad") {
                deviceIdiom = .pad
            } else if modelIdentifier.hasPrefix("iPhone") {
                deviceIdiom = .phone
            } else if modelIdentifier.hasPrefix("iPod") {
                return .simulator
            }
        }

        switch deviceIdiom {
        case .phone:
            switch (width, height) {
            case (320, 568): return .simulatorIphone4_0Inch
            case (375, 667): return .simulatorIphone4_7Inch
            case (414, 736): return .simulatorIphone5_5Inch
            case (375, 812): return .simulatorIphone5_8Inch
            case (390, 844), (393, 852), (414, 896): return .simulatorIphone6_1Inch
            case (402, 874): return .simulatorIphone6_3Inch
            case (420, 912): return .simulatorIphone6_5Inch
            case (428, 926), (430, 932): return .simulatorIphone6_7Inch
            case (440, 956): return .simulatorIphone6_9Inch
            default: return .simulator
            }
        case .pad:
            switch (width, height) {
            case (768, 1024):
                // Older iPad mini models share point dimensions with 9.7-inch iPads.
                switch modelIdentifier {
                case "iPad2,5", "iPad2,6", "iPad2,7",
                    "iPad4,4", "iPad4,5", "iPad4,6", "iPad4,7", "iPad4,8", "iPad4,9",
                    "iPad5,1", "iPad5,2", "iPad11,1", "iPad11,2":
                    return .simulatorIpad7_9Inch
                default: return .simulatorIpad9_7Inch
                }
            case (744, 1133): return .simulatorIpad8_3Inch
            case (810, 1080): return .simulatorIpad10_2Inch
            case (834, 1112): return .simulatorIpad10_5Inch
            case (820, 1180):
                switch modelIdentifier {
                case "iPad14,8", "iPad14,9", "iPad15,3", "iPad15,4", "iPad16,8", "iPad16,9":
                    return .simulatorIpad11Inch
                default: return .simulatorIpad10_9Inch
                }
            case (834, 1194), (834, 1210): return .simulatorIpad11Inch
            case (1024, 1366):
                switch modelIdentifier {
                case "iPad14,10", "iPad14,11", "iPad15,5", "iPad15,6", "iPad16,10", "iPad16,11":
                    return .simulatorIpad13Inch
                default: return .simulatorIpad12_9Inch
                }
            case (1032, 1376): return .simulatorIpad13Inch
            default: return .simulator
            }
        default:
            return .simulator
        }
    }
}
#endif
