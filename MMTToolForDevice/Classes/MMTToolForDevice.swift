import Foundation

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Device information collected by `MMTToolForDevice`.
public class MMTToolForDeviceModel {

    /// Full-screen width in points, when a screen or window scene is provided.
    public internal(set) var screenWidth: CGFloat?

    /// Full-screen height in points, when a screen or window scene is provided.
    public internal(set) var screenHeight: CGFloat?

    /// Whether the current device is running in the iOS Simulator.
    public internal(set) var isSimulator: Bool?

    /// The device family, such as iPhone, iPad, or MacBook Pro.
    public internal(set) var type: MMTToolForDeviceType?

    /// The specific device model, or `.unknown` when it is not recognized.
    public internal(set) var version: MMTToolForDeviceVersion?
}

// MARK: - Shared device model
class MMTToolForDeviceTool: NSObject {
    static let share = MMTToolForDeviceTool()
    var deviceModel: MMTToolForDeviceModel?
}

/// Configures device information for the current platform.
public class MMTToolForDevice {
    #if os(iOS)

    /// Reads device details and, optionally, the screen attached to a scene.
    @MainActor
    @discardableResult
    public class func configDevice(windowScene: UIWindowScene? = nil) -> MMTToolForDeviceModel {
        let model = MMTToolForDeviceModel()
        let screenSize = windowScene?.screen.fixedCoordinateSpace.bounds.size
        let type = MMTToolForDeviceDevice.type()
        model.screenWidth = screenSize?.width
        model.screenHeight = screenSize?.height
        model.isSimulator = type == .simulator
        model.type = type
        model.version = type == .simulator
            ? MMTToolForDeviceSimulatorDeviceVersion.current(screenSize: screenSize)
            : MMTToolForDeviceDevice.version()
        MMTToolForDeviceTool.share.deviceModel = model
        return model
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
        model.type = identity.type
        model.version = identity.version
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
