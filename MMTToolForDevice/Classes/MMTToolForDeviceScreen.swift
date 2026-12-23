#if os(iOS)
import UIKit

/**
 Mirrors UIScreen.ReferenceDisplayModeStatus, which is only available on iOS 16.0+,
 so the cached status can be read on any supported iOS version.
 */
public enum MMTToolForDeviceReferenceDisplayModeStatus: Int {
    case notSupported = 0
    case notEnabled = 1
    case limited = 2
    case enabled = 3

    @available(iOS 16.0, *)
    init(_ status: UIScreen.ReferenceDisplayModeStatus) {
        switch status {
            case .notSupported: self = .notSupported
            case .notEnabled: self = .notEnabled
            case .limited: self = .limited
            case .enabled: self = .enabled
            @unknown default: self = .notSupported
        }
    }
}

class MMTToolForDeviceScreen: NSObject {
    static let share = MMTToolForDeviceScreen()

    weak var screen: UIScreen?

    // Cached values are written on the main actor and read from any thread,
    // so all access goes through one serial queue.
    private let stateQueue = DispatchQueue(label: "MMTToolForDeviceScreen.state")

    private let delegates = NSHashTable<AnyObject>(options: [.weakMemory, .objectPointerPersonality])

    private var boundsStorage: CGRect?

    private var scaleStorage: CGFloat?

    private var brightnessStorage: CGFloat?

    private var isCapturedStorage: Bool?

    private var referenceDisplayModeStatusStorage: MMTToolForDeviceReferenceDisplayModeStatus?

    var bounds: CGRect? {
        get { stateQueue.sync { boundsStorage } }
        set { stateQueue.sync { boundsStorage = newValue } }
    }

    var scale: CGFloat? {
        get { stateQueue.sync { scaleStorage } }
        set { stateQueue.sync { scaleStorage = newValue } }
    }

    var brightness: CGFloat? {
        get { stateQueue.sync { brightnessStorage } }
        set { stateQueue.sync { brightnessStorage = newValue } }
    }

    var isCaptured: Bool? {
        get { stateQueue.sync { isCapturedStorage } }
        set { stateQueue.sync { isCapturedStorage = newValue } }
    }

    /// The reference display mode status. Always nil below iOS 16.0.
    var referenceDisplayModeStatus: MMTToolForDeviceReferenceDisplayModeStatus? {
        get { stateQueue.sync { referenceDisplayModeStatusStorage } }
        set { stateQueue.sync { referenceDisplayModeStatusStorage = newValue } }
    }

    @MainActor
    func addDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate) {
        delegates.add(delegate)
    }

    @MainActor
    func removeDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate) {
        delegates.remove(delegate)
    }

    @MainActor
    private func notifyDelegates(_ action: (MMTToolForDeviceWindowSizeMonitorDelegate) -> Void) {
        let snapshot = delegates.allObjects.compactMap { $0 as? MMTToolForDeviceWindowSizeMonitorDelegate }
        snapshot.forEach(action)
    }
}

extension MMTToolForDeviceScreen {
    @MainActor
    class func configScreen(screen: UIScreen?) {
        MMTToolForDeviceScreen.share.screen = screen

        MMTToolForDeviceScreen.share.bounds = screen.map {
            CGRect(x: 0, y: 0, width: min($0.bounds.width, $0.bounds.height), height: max($0.bounds.width, $0.bounds.height))
        }
        MMTToolForDeviceScreen.share.scale = screen?.scale
        MMTToolForDeviceScreen.share.brightness = screen?.brightness
        MMTToolForDeviceScreen.share.isCaptured = screen?.isCaptured
        if #available(iOS 16.0, *) {
            MMTToolForDeviceScreen.share.referenceDisplayModeStatus = screen.map { MMTToolForDeviceReferenceDisplayModeStatus($0.referenceDisplayModeStatus) }
        }
        MMTToolForDeviceScreen.share.addNotify()
    }
}

extension MMTToolForDeviceScreen {
    @MainActor
    func addNotify() {
        // Remove self first, then add.
        NotificationCenter.default.removeObserver(self)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(brightnessDidChange),
            name: UIScreen.brightnessDidChangeNotification,
            object: screen
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(modeDidChange),
            name: UIScreen.modeDidChangeNotification,
            object: screen
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(capturedDidChange),
            name: UIScreen.capturedDidChangeNotification,
            object: screen
        )
        if #available(iOS 16.0, *) {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(referenceDisplayModeStatusDidChange),
                name: UIScreen.referenceDisplayModeStatusDidChangeNotification,
                object: screen
            )
        }
    }

    @MainActor
    @objc private func brightnessDidChange() {
        guard let screen = screen else { return }
        let value = screen.brightness
        brightness = value
        MMTToolForDeviceTool.share.deviceModel?.brightness = value
        notifyDelegates { $0.screenDidChangeBrightness(value) }
    }

    @MainActor
    @objc private func modeDidChange() {
        guard let screen = screen else { return }
        let size = screen.bounds.size
        let newBounds = CGRect(x: 0, y: 0, width: min(size.width, size.height), height: max(size.width, size.height))
        let newScale = screen.scale
        bounds = newBounds
        scale = newScale
        if let model = MMTToolForDeviceTool.share.deviceModel {
            model.screenSize = newBounds.size
            model.screenScale = newScale
        }
        notifyDelegates { $0.screenDidChangeMode(bounds: newBounds, scale: newScale) }
    }

    @MainActor
    @objc private func capturedDidChange() {
        guard let screen = screen else { return }
        let value = screen.isCaptured
        isCaptured = value
        MMTToolForDeviceTool.share.deviceModel?.isCaptured = value
        notifyDelegates { $0.screenDidChangeCaptured(value) }
    }

    @MainActor
    @objc private func referenceDisplayModeStatusDidChange() {
        guard let screen = screen else { return }
        if #available(iOS 16.0, *) {
            let value = MMTToolForDeviceReferenceDisplayModeStatus(screen.referenceDisplayModeStatus)
            referenceDisplayModeStatus = value
            MMTToolForDeviceTool.share.deviceModel?.referenceDisplayModeStatus = value
            notifyDelegates { $0.screenDidChangeReferenceDisplayModeStatus(value) }
        }
    }
}
#endif
