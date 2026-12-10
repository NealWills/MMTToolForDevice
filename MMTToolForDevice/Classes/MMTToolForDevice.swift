import Foundation

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// The device family emulated by the iOS Simulator.
public enum MMTToolForDeviceSimulatorFamily: String {
    case iPhone
    case iPad
    case iPod
    case unknown
}

/// Device information collected by `MMTToolForDevice`.
public class MMTToolForDeviceModel {

    /// Full-screen width in points, when a screen or window scene is provided.
    public internal(set) var screenWidth: CGFloat?

    /// Full-screen height in points, when a screen or window scene is provided.
    public internal(set) var screenHeight: CGFloat?

    #if os(iOS)
    /// The scene's interface orientation at configuration time, or `.unknown` if unavailable.
    public internal(set) var interfaceOrientation: MMTToolForDeviceWindowInterfaceOrientation = .unknown
    #endif

    /// Whether the current device is running in the iOS Simulator.
    public internal(set) var isSimulator: Bool?

    public internal(set) var isPhone: Bool?

    public internal(set) var isPhoneDuo: Bool?

    public internal(set) var isPod: Bool?

    public internal(set) var isPad: Bool?

    public internal(set) var isMac: Bool?

    /// The simulated device family, or `nil` outside the iOS Simulator.
    public internal(set) var simulatorFamily: MMTToolForDeviceSimulatorFamily?

    /// The device family, such as iPhone, iPad, or MacBook Pro.
    public internal(set) var type: MMTToolForDeviceType?

    /// The specific device model, or `.unknown` when it is not recognized.
    public internal(set) var version: MMTToolForDeviceVersion?

    /// The iPhone Duo fold state. It defaults to `.fullyOpen` for the initial snapshot,
    /// including all non-Duo devices.
    public internal(set) var iphoneDuoFoldStatus: MMTToolForDeviceHingeStatus = .fullyOpen

    /// The hinge status used by the window monitor callbacks.
    public var hingeStatus: MMTToolForDeviceHingeStatus {
        iphoneDuoFoldStatus
    }
}

// MARK: - Shared device model
class MMTToolForDeviceTool: NSObject {
    static let share = MMTToolForDeviceTool()
    var deviceModel: MMTToolForDeviceModel?
    var iphoneDuoFoldStatus: MMTToolForDeviceHingeStatus = .fullyOpen
    var hasKnownIphoneDuoFoldStatus = false
}

/// Configures device information for the current platform.
public class MMTToolForDevice {
    #if os(iOS)

    /// Reads device details and, if a scene or window is provided, its screen size and interface orientation.
    @MainActor
    @discardableResult
    public class func configDevice(windowScene: UIWindowScene? = nil, window: UIWindow? = nil) -> MMTToolForDeviceModel {
        let model = MMTToolForDeviceModel()
        let previousModel = MMTToolForDeviceTool.share.deviceModel
        let previousStatus = MMTToolForDeviceTool.share.hasKnownIphoneDuoFoldStatus
            ? MMTToolForDeviceTool.share.iphoneDuoFoldStatus
            : (previousModel?.iphoneDuoFoldStatus ?? .fullyOpen)
        let screenSize = windowScene?.screen.fixedCoordinateSpace.bounds.size
        let type = MMTToolForDeviceDevice.type()
        if let screenSize {
            model.screenWidth = min(screenSize.width, screenSize.height)
            model.screenHeight = max(screenSize.width, screenSize.height)
        } else {
            model.screenWidth = nil
            model.screenHeight = nil
        }
        model.interfaceOrientation = MMTToolForDeviceWindowInterfaceOrientation(windowScene: windowScene)
        model.isSimulator = type == .simulator
        model.type = type
        if type == .simulator {
            let simulator = MMTToolForDeviceSimulatorDeviceVersion.current(screenSize: screenSize)
            model.simulatorFamily = simulator.family
            model.version = simulator.version
        } else {
            model.version = MMTToolForDeviceDevice.version()
        }
        let isDuo =
            model.version == .iPhoneDuo ||
            model.version == .simulatorIphoneDuo
        model.isPhone = type == .iPhone || model.simulatorFamily == .iPhone
        model.isPhoneDuo = isDuo
        model.isPod = type == .iPod || model.simulatorFamily == .iPod
        model.isPad = type == .iPad || model.simulatorFamily == .iPad
        model.isMac = false
        let previousIsDuo =
            previousModel?.version == .iPhoneDuo ||
            previousModel?.version == .simulatorIphoneDuo
        model.iphoneDuoFoldStatus = isDuo || previousIsDuo ? previousStatus : .fullyOpen
        if !isDuo && !previousIsDuo {
            MMTToolForDeviceTool.share.iphoneDuoFoldStatus = .fullyOpen
            MMTToolForDeviceTool.share.hasKnownIphoneDuoFoldStatus = false
        }
        MMTToolForDeviceTool.share.deviceModel = model
        #if os(iOS)
        if isDuo || previousIsDuo {
            let windows = (window.map { [$0] } ?? []) + (windowScene?.windows ?? []).filter { $0 !== window }
            for observedWindow in windows {
                let monitor = MMTToolForDeviceWindowSizeMonitorRegistry.ensureMonitor(for: observedWindow)
                if let monitorStatus = monitor.currentHingeStatus {
                    model.iphoneDuoFoldStatus = monitorStatus
                }
            }
        }
        #endif
        return model
    }

    /// Reads the window scene's current orientation without registering a delegate or emitting events.
    /// Returns `.unknown` if the window has no scene or its orientation is unavailable.
    @MainActor
    public class func currentInterfaceOrientation(window: UIWindow) -> MMTToolForDeviceWindowInterfaceOrientation {
        MMTToolForDeviceWindowInterfaceOrientation(windowScene: window.windowScene)
    }

    /// Starts observing this window, sharing one monitor across weak delegates.
    @MainActor
    public class func addDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate, window: UIWindow) {
        MMTToolForDeviceWindowSizeMonitorRegistry.addDelegate(delegate, window: window)
    }

    @MainActor
    public class func removeDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate, window: UIWindow) {
        MMTToolForDeviceWindowSizeMonitorRegistry.removeDelegate(delegate, window: window)
    }
    #elseif os(macOS)

    /// Reads the Mac model and, optionally, the supplied screen's full dimensions.
    @MainActor
    @discardableResult
    public class func configDevice(screen: NSScreen? = nil) -> MMTToolForDeviceModel {
        let model = MMTToolForDeviceModel()
        let frame = screen?.frame
        let identity = MMTToolForDeviceMacDeviceIdentity.current()
        model.screenWidth = frame?.width
        model.screenHeight = frame?.height
        model.isSimulator = false
        model.isPhone = false
        model.isPhoneDuo = false
        model.isPod = false
        model.isPad = false
        model.isMac = true
        model.type = identity.type
        model.version = identity.version
        model.iphoneDuoFoldStatus = .fullyOpen
        MMTToolForDeviceTool.share.deviceModel = model

        return model
    }

    /// Starts observing this window, sharing one monitor across weak delegates.
    @MainActor
    public class func addDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate, window: NSWindow) {
        MMTToolForDeviceWindowSizeMonitorRegistry.addDelegate(delegate, window: window)
    }

    @MainActor
    public class func removeDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate, window: NSWindow) {
        MMTToolForDeviceWindowSizeMonitorRegistry.removeDelegate(delegate, window: window)
    }
    #endif
}
