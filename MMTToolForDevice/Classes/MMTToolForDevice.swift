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

/**
 Device information collected by `MMTToolForDevice`.
 The shared model stays up to date: screen, window size, orientation and hinge
 changes are written back as they happen, not only at configuration time.
 */
public class MMTToolForDeviceModel {
    // Properties are written on the main actor and read from any thread,
    // so all access goes through one serial queue per model instance.
    private let stateQueue = DispatchQueue(label: "MMTToolForDeviceModel.state")

    private var screenSizeStorage: CGSize?
    private var windowSizeStorage: CGSize?
    private var isSimulatorStorage: Bool?
    private var isPhoneStorage: Bool?
    private var isPhoneDuoStorage: Bool?
    private var isPodStorage: Bool?
    private var isPadStorage: Bool?
    private var isMacStorage: Bool?
    private var simulatorFamilyStorage: MMTToolForDeviceSimulatorFamily?
    private var typeStorage: MMTToolForDeviceType?
    private var versionStorage: MMTToolForDeviceVersion?
    private var iphoneDuoFoldStatusStorage: MMTToolForDeviceHingeStatus = .fullyOpen

    #if os(iOS)
    private var screenScaleStorage: CGFloat?
    private var brightnessStorage: CGFloat?
    private var isCapturedStorage: Bool?
    private var referenceDisplayModeStatusStorage: MMTToolForDeviceReferenceDisplayModeStatus?
    private var interfaceOrientationStorage: MMTToolForDeviceWindowInterfaceOrientation = .unknown
    #endif

    /// Full-screen size in points, portrait-normalized, when a screen or window scene is provided.
    public internal(set) var screenSize: CGSize? {
        get { stateQueue.sync { screenSizeStorage } }
        set { stateQueue.sync { screenSizeStorage = newValue } }
    }

    /// Window size in points as reported by the window, when a window is provided.
    public internal(set) var windowSize: CGSize? {
        get { stateQueue.sync { windowSizeStorage } }
        set { stateQueue.sync { windowSizeStorage = newValue } }
    }

    #if os(iOS)
    /// The screen's rendering scale, when a window scene is provided.
    public internal(set) var screenScale: CGFloat? {
        get { stateQueue.sync { screenScaleStorage } }
        set { stateQueue.sync { screenScaleStorage = newValue } }
    }

    /// The screen brightness, kept up to date by screen notifications; nil without a window scene.
    public internal(set) var brightness: CGFloat? {
        get { stateQueue.sync { brightnessStorage } }
        set { stateQueue.sync { brightnessStorage = newValue } }
    }

    /// Whether the screen is being captured, kept up to date by screen notifications; nil without a window scene.
    public internal(set) var isCaptured: Bool? {
        get { stateQueue.sync { isCapturedStorage } }
        set { stateQueue.sync { isCapturedStorage = newValue } }
    }

    /// The reference display mode status, kept up to date on iOS 16.0+; nil below iOS 16.0 or without a window scene.
    public internal(set) var referenceDisplayModeStatus: MMTToolForDeviceReferenceDisplayModeStatus? {
        get { stateQueue.sync { referenceDisplayModeStatusStorage } }
        set { stateQueue.sync { referenceDisplayModeStatusStorage = newValue } }
    }

    /// The scene's interface orientation, kept up to date while monitored; `.unknown` if unavailable.
    public internal(set) var interfaceOrientation: MMTToolForDeviceWindowInterfaceOrientation {
        get { stateQueue.sync { interfaceOrientationStorage } }
        set { stateQueue.sync { interfaceOrientationStorage = newValue } }
    }
    #endif

    /// Whether the current device is running in the iOS Simulator.
    public internal(set) var isSimulator: Bool? {
        get { stateQueue.sync { isSimulatorStorage } }
        set { stateQueue.sync { isSimulatorStorage = newValue } }
    }

    public internal(set) var isPhone: Bool? {
        get { stateQueue.sync { isPhoneStorage } }
        set { stateQueue.sync { isPhoneStorage = newValue } }
    }

    public internal(set) var isPhoneDuo: Bool? {
        get { stateQueue.sync { isPhoneDuoStorage } }
        set { stateQueue.sync { isPhoneDuoStorage = newValue } }
    }

    public internal(set) var isPod: Bool? {
        get { stateQueue.sync { isPodStorage } }
        set { stateQueue.sync { isPodStorage = newValue } }
    }

    public internal(set) var isPad: Bool? {
        get { stateQueue.sync { isPadStorage } }
        set { stateQueue.sync { isPadStorage = newValue } }
    }

    public internal(set) var isMac: Bool? {
        get { stateQueue.sync { isMacStorage } }
        set { stateQueue.sync { isMacStorage = newValue } }
    }

    /// The simulated device family, or `nil` outside the iOS Simulator.
    public internal(set) var simulatorFamily: MMTToolForDeviceSimulatorFamily? {
        get { stateQueue.sync { simulatorFamilyStorage } }
        set { stateQueue.sync { simulatorFamilyStorage = newValue } }
    }

    /// The device family, such as iPhone, iPad, or MacBook Pro.
    public internal(set) var type: MMTToolForDeviceType? {
        get { stateQueue.sync { typeStorage } }
        set { stateQueue.sync { typeStorage = newValue } }
    }

    /// The specific device model, or `.unknown` when it is not recognized.
    public internal(set) var version: MMTToolForDeviceVersion? {
        get { stateQueue.sync { versionStorage } }
        set { stateQueue.sync { versionStorage = newValue } }
    }

    /// The iPhone Duo fold state. It defaults to `.fullyOpen` for the initial snapshot,
    /// including all non-Duo devices.
    public internal(set) var iphoneDuoFoldStatus: MMTToolForDeviceHingeStatus {
        get { stateQueue.sync { iphoneDuoFoldStatusStorage } }
        set { stateQueue.sync { iphoneDuoFoldStatusStorage = newValue } }
    }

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
    /// The SDK release version, not the device model or OS version.
    public class func sdkVersion() -> String {
        // Keep in sync with the podspec version when preparing a release.
        return "1.0.10"
    }

    /// A short description of what the SDK does.
    public class func describe() -> String {
        return "MMTToolForDevice identifies iOS devices and monitors window size and interface orientation."
    }

    #if os(iOS)

    /// Reads device details and, when provided, the scene's screen values, window size and interface orientation.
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
        MMTToolForDeviceScreen.configScreen(screen: windowScene?.screen)
        model.screenSize = MMTToolForDeviceScreen.share.bounds?.size
        model.screenScale = MMTToolForDeviceScreen.share.scale
        model.brightness = MMTToolForDeviceScreen.share.brightness
        model.isCaptured = MMTToolForDeviceScreen.share.isCaptured
        model.referenceDisplayModeStatus = MMTToolForDeviceScreen.share.referenceDisplayModeStatus
        model.windowSize = window?.bounds.size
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
        model.screenSize = frame?.size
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
