#if os(iOS) || os(macOS)
import Foundation

#if os(iOS)
import UIKit
#else
import AppKit
#endif

/**
 The interface orientation of a window scene, not the physical device orientation.
 macOS resize callbacks report `.unknown`.
 */
public enum MMTToolForDeviceWindowInterfaceOrientation: Equatable {
    case unknown
    case portrait
    case portraitUpsideDown
    case landscapeLeft
    case landscapeRight

    #if os(iOS)
    @MainActor
    init(windowScene: UIWindowScene?) {
        guard let windowScene = windowScene else {
            self = .unknown
            return
        }
        if #available(iOS 16.0, *) {
            self.init(windowScene.effectiveGeometry.interfaceOrientation)
        } else {
            self.init(windowScene.interfaceOrientation)
        }
    }

    private init(_ orientation: UIInterfaceOrientation) {
        switch orientation {
            case .unknown: self = .unknown
            case .portrait: self = .portrait
            case .portraitUpsideDown: self = .portraitUpsideDown
            case .landscapeLeft: self = .landscapeLeft
            case .landscapeRight: self = .landscapeRight
            @unknown default: self = .unknown
        }
    }
    #endif
}

/// A known iPhone Duo hinge position reported by UIKit.
public enum MMTToolForDeviceHingeStatus: Equatable {
    case closed
    case partiallyOpen
    case fullyOpen

    /// A convenience name for `.fullyOpen`.
    public static var full: MMTToolForDeviceHingeStatus {
        .fullyOpen
    }
}

/**
 Inferred resize sessions, not native drag gestures. All sizes are in points.
 `screenSize` is the full screen size, portrait-normalized on iOS; `.zero` when the screen is unavailable.
 `deviceType` is the device version (including simulator categories), not its family.
 `rotate` is sampled from the monitored window's scene for each resize event.
 Screen change callbacks are global, not tied to the monitored window.
 */
@MainActor
public protocol MMTToolForDeviceWindowSizeMonitorDelegate: AnyObject {
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation)
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation)
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation)
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation)
    #if os(iOS)
    /// Reports the completed rotation, latest window size, full screen size, and hinge status.
    /// `hingeStatus` is `.fullyOpen` on non-Duo devices or before the first known hinge update.
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, screenSize: CGSize, hingeStatus: MMTToolForDeviceHingeStatus)
    /// Reports a hinge change with the window size, full screen size and scene orientation sampled at dispatch.
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didChangeHingeFrom from: MMTToolForDeviceHingeStatus, to: MMTToolForDeviceHingeStatus, size: CGSize, screenSize: CGSize, rotate: MMTToolForDeviceWindowInterfaceOrientation)
    /// Reports UIKit's first known hinge status without treating it as a transition.
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didObserveInitialHingeStatus status: MMTToolForDeviceHingeStatus)
    /// Reports a main-screen brightness change. Screen events are global, not tied to a specific window.
    func screenDidChangeBrightness(_ brightness: CGFloat)
    /// Reports a display mode change with the portrait-normalized screen bounds and scale.
    func screenDidChangeMode(bounds: CGRect, scale: CGFloat)
    /// Reports a screen capture state change (recording, AirPlay mirroring).
    func screenDidChangeCaptured(_ isCaptured: Bool)
    /// Reports a reference display mode status change. Only delivered on iOS 16.0+.
    func screenDidChangeReferenceDisplayModeStatus(_ status: MMTToolForDeviceReferenceDisplayModeStatus)
    #endif
}

#if os(iOS)
public extension MMTToolForDeviceWindowSizeMonitorDelegate {
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, screenSize: CGSize, hingeStatus: MMTToolForDeviceHingeStatus) {}
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didChangeHingeFrom from: MMTToolForDeviceHingeStatus, to: MMTToolForDeviceHingeStatus, size: CGSize, screenSize: CGSize, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didObserveInitialHingeStatus status: MMTToolForDeviceHingeStatus) {}
    func screenDidChangeBrightness(_ brightness: CGFloat) {}
    func screenDidChangeMode(bounds: CGRect, scale: CGFloat) {}
    func screenDidChangeCaptured(_ isCaptured: Bool) {}
    func screenDidChangeReferenceDisplayModeStatus(_ status: MMTToolForDeviceReferenceDisplayModeStatus) {}
}
#endif

/// Retain one monitor per window. A 250 ms quiet period ends an inferred resize.
@MainActor
public final class MMTToolForDeviceWindowSizeMonitor: NSObject {
    private let delegates = NSHashTable<AnyObject>(options: [.weakMemory, .objectPointerPersonality])
    public private(set) var currentSize: CGSize
    public private(set) var isMonitoring = false

    private var isResizing = false
    private var isSuspended = false
    private var pendingEnd: DispatchWorkItem?

    /// Registers by object identity without retaining the delegate or adding duplicates.
    public func addDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate) {
        delegates.add(delegate)
    }

    public func removeDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate) {
        delegates.remove(delegate)
        if delegates.allObjects.isEmpty { stop() }
    }

    private func notifyDelegates(_ action: (MMTToolForDeviceWindowSizeMonitorDelegate) -> Void) {
        let snapshot = delegates.allObjects.compactMap { $0 as? MMTToolForDeviceWindowSizeMonitorDelegate }
        snapshot.forEach(action)
    }

    private func notifyResizeDelegates(
        _ action: (MMTToolForDeviceWindowSizeMonitorDelegate, CGSize, MMTToolForDeviceVersion, MMTToolForDeviceWindowInterfaceOrientation) -> Void
    ) {
        #if os(iOS)
        let scene = window?.windowScene
        let screenSize = currentScreenSize
        let deviceType: MMTToolForDeviceVersion
        if MMTToolForDeviceDevice.isSimulator() {
            deviceType = MMTToolForDeviceSimulatorDeviceVersion.current(
                screenSize: scene?.screen.fixedCoordinateSpace.bounds.size
            ).version
        } else {
            deviceType = MMTToolForDeviceDevice.version()
        }
        let rotate = MMTToolForDeviceWindowInterfaceOrientation(windowScene: scene)
        #else
        let screenSize = window?.screen?.frame.size ?? .zero
        let deviceType = MMTToolForDeviceMacDeviceIdentity.current().version
        let rotate = MMTToolForDeviceWindowInterfaceOrientation.unknown
        #endif
        notifyDelegates { action($0, screenSize, deviceType, rotate) }
    }

    #if os(iOS)
    fileprivate weak var window: UIWindow?
    private var observationView: MMTToolForDeviceWindowSizeObservationView?
    private var interfaceOrientation: MMTToolForDeviceWindowInterfaceOrientation = .unknown
    private var geometryObservation: NSKeyValueObservation?
    private var orientationDisplayLink: CADisplayLink?
    private var pendingRotation: (id: UUID, from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation)?
    private var hingeStatus: MMTToolForDeviceHingeStatus?
    var currentHingeStatus: MMTToolForDeviceHingeStatus? {
        hingeStatus
    }

    private var currentScreenSize: CGSize {
        guard let fullScreenSize = window?.windowScene?.screen.fixedCoordinateSpace.bounds.size else { return .zero }
        return CGSize(
            width: min(fullScreenSize.width, fullScreenSize.height),
            height: max(fullScreenSize.width, fullScreenSize.height)
        )
    }

    public init(window: UIWindow) {
        self.window = window
        currentSize = window.bounds.size
        super.init()
    }
    #else
    fileprivate weak var window: NSWindow?

    public init(window: NSWindow) {
        self.window = window
        currentSize = window.contentRect(forFrameRect: window.frame).size
        super.init()
    }
    #endif

    deinit {
        pendingEnd?.cancel()
        NotificationCenter.default.removeObserver(self)
        #if os(iOS)
        geometryObservation?.invalidate()
        orientationDisplayLink?.invalidate()
        let view = observationView
        Task { @MainActor in view?.removeFromSuperview() }
        #endif
    }

    /// Captures the initial size without emitting a resize event. Safe to call repeatedly.
    @discardableResult
    public func start(delegates: [MMTToolForDeviceWindowSizeMonitorDelegate] = []) -> MMTToolForDeviceWindowSizeMonitor {
        delegates.forEach(addDelegate)
        #if os(iOS)
        if isMonitoring, let hingeStatus {
            delegates.forEach { $0.windowSizeMonitor(self, didObserveInitialHingeStatus: hingeStatus) }
        }
        #endif
        guard !isMonitoring else { return self }
        guard let window = window else {
            NSLog("MMTToolForDevice: Cannot monitor a window that has been released.")
            return self
        }
        isMonitoring = true
        isSuspended = false
        let center = NotificationCenter.default
        #if os(iOS)
        currentSize = window.bounds.size
        interfaceOrientation = MMTToolForDeviceWindowInterfaceOrientation(windowScene: window.windowScene)
        let view = MMTToolForDeviceWindowSizeObservationView(frame: window.bounds)
        view.monitor = self
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        window.addSubview(view)
        observationView = view
        view.observeHinge()
        if let scene = window.windowScene {
            if #available(iOS 16.0, *) {
                geometryObservation = scene.observe(\.effectiveGeometry) { [weak self] _, _ in
                    DispatchQueue.main.async { [weak self] in
                        self?.sampleInterfaceOrientation()
                    }
                }
            } else {
                // Earlier scene APIs do not guarantee KVO; sample independently of window size.
                let link = CADisplayLink(target: view, selector: #selector(MMTToolForDeviceWindowSizeObservationView.sampleInterfaceOrientation))
                link.preferredFramesPerSecond = 10
                link.add(to: .main, forMode: .common)
                orientationDisplayLink = link
            }
            center.addObserver(self, selector: #selector(suspend), name: UIScene.willDeactivateNotification, object: scene)
            center.addObserver(self, selector: #selector(resume), name: UIScene.didActivateNotification, object: scene)
            center.addObserver(self, selector: #selector(stop), name: UIScene.didDisconnectNotification, object: scene)
        } else {
            center.addObserver(self, selector: #selector(suspend), name: UIApplication.willResignActiveNotification, object: nil)
            center.addObserver(self, selector: #selector(resume), name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        #else
        currentSize = window.contentRect(forFrameRect: window.frame).size
        center.addObserver(self, selector: #selector(sampleSize), name: NSWindow.didResizeNotification, object: window)
        center.addObserver(self, selector: #selector(stop), name: NSWindow.willCloseNotification, object: window)
        center.addObserver(self, selector: #selector(suspend), name: NSApplication.didResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(resume), name: NSApplication.didBecomeActiveNotification, object: nil)
        #endif
        return self
    }

    /// Stops observation and cancels an active resize, reporting its last observed size.
    @objc public func stop() {
        if window == nil || delegates.allObjects.isEmpty {
            MMTToolForDeviceWindowSizeMonitorRegistry.removeMonitor(self)
        }
        guard isMonitoring else { return }
        isMonitoring = false
        NotificationCenter.default.removeObserver(self)
        #if os(iOS)
        pendingRotation = nil
        hingeStatus = nil
        geometryObservation?.invalidate()
        geometryObservation = nil
        orientationDisplayLink?.invalidate()
        orientationDisplayLink = nil
        observationView?.monitor = nil
        observationView?.removeFromSuperview()
        observationView = nil
        #endif
        cancelResize()
    }

    @objc private func suspend() {
        guard observedWindow() != nil else { return }
        isSuspended = true
        #if os(iOS)
        pendingRotation = nil
        orientationDisplayLink?.isPaused = true
        #endif
        cancelResize()
    }

    @objc private func resume() {
        // Refresh the baseline without treating background changes as a new resize.
        isSuspended = true
        sampleSize()
        #if os(iOS)
        sampleInterfaceOrientation()
        orientationDisplayLink?.isPaused = false
        #endif
        isSuspended = false
    }

    #if os(iOS)
    func updateHingeStatus(_ status: MMTToolForDeviceHingeStatus) {
        guard let window = window, isMonitoring, status != hingeStatus else { return }
        let previous = hingeStatus
        hingeStatus = status
        if let model = MMTToolForDeviceTool.share.deviceModel,
           model.version == .iPhoneDuo || model.version == .simulatorIphoneDuo
        {
            model.iphoneDuoFoldStatus = status
            MMTToolForDeviceTool.share.iphoneDuoFoldStatus = status
            MMTToolForDeviceTool.share.hasKnownIphoneDuoFoldStatus = true
        }
        guard let previous = previous else {
            notifyDelegates { $0.windowSizeMonitor(self, didObserveInitialHingeStatus: status) }
            return
        }
        let size = window.bounds.size
        let screenSize = currentScreenSize
        let rotate = MMTToolForDeviceWindowInterfaceOrientation(windowScene: window.windowScene)
        notifyDelegates { $0.windowSizeMonitor(self, didChangeHingeFrom: previous, to: status, size: size, screenSize: screenSize, rotate: rotate) }
    }

    fileprivate func sampleInterfaceOrientation() {
        guard let window = observedWindow() else { return }
        updateInterfaceOrientation(MMTToolForDeviceWindowInterfaceOrientation(windowScene: window.windowScene))
    }

    func updateInterfaceOrientation(_ orientation: MMTToolForDeviceWindowInterfaceOrientation) {
        guard let window = observedWindow(), orientation != .unknown, orientation != interfaceOrientation else { return }
        let previous = pendingRotation?.from ?? interfaceOrientation
        interfaceOrientation = orientation
        MMTToolForDeviceTool.share.deviceModel?.interfaceOrientation = orientation
        guard !isSuspended, previous != .unknown else { return }
        let id = UUID()
        pendingRotation = (id, previous, orientation)
        if let coordinator = window.rootViewController?.transitionCoordinator {
            coordinator.animate(alongsideTransition: nil) { [weak self] context in
                guard let self = self, self.pendingRotation?.id == id else { return }
                if context.isCancelled {
                    self.pendingRotation = nil
                    self.interfaceOrientation = MMTToolForDeviceWindowInterfaceOrientation(windowScene: self.window?.windowScene)
                } else {
                    self.completeRotation(id: id)
                }
            }
        } else {
            completeRotation(id: id)
        }
    }

    private func completeRotation(id: UUID) {
        guard let rotation = pendingRotation, rotation.id == id,
              let window = observedWindow(), !isSuspended else { return }
        pendingRotation = nil
        guard rotation.from != rotation.to else { return }
        window.layoutIfNeeded()
        let size = window.bounds.size
        let screenSize = currentScreenSize
        let hingeStatus = self.hingeStatus ?? .fullyOpen
        notifyDelegates {
            $0.windowSizeMonitor(self, didRotateFrom: rotation.from, to: rotation.to, size: size, screenSize: screenSize, hingeStatus: hingeStatus)
        }
    }
    #endif

    private func observedWindow() -> MMTToolForDeviceWindowSizeMonitorRegistry.MMTToolForDeviceWindow? {
        guard isMonitoring else { return nil }
        guard let window = window, !delegates.allObjects.isEmpty else {
            stop()
            return nil
        }
        return window
    }

    @objc fileprivate func sampleSize() {
        guard let window = observedWindow() else { return }
        #if os(iOS)
        let size = window.bounds.size
        #else
        let size = window.contentRect(forFrameRect: window.frame).size
        #endif
        guard size != currentSize else { return }
        currentSize = size
        MMTToolForDeviceTool.share.deviceModel?.windowSize = size
        guard !isSuspended else { return }

        pendingEnd?.cancel()
        let end = DispatchWorkItem { [weak self] in self?.endResize() }
        pendingEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: end)

        if !isResizing {
            isResizing = true
            notifyResizeDelegates { $0.windowSizeMonitor(self, didBeginResizing: size, screenSize: $1, deviceType: $2, rotate: $3) }
        } else {
            notifyResizeDelegates { $0.windowSizeMonitor(self, didResize: size, screenSize: $1, deviceType: $2, rotate: $3) }
        }
    }

    private func endResize() {
        guard isResizing, observedWindow() != nil else { return }
        pendingEnd = nil
        isResizing = false
        let size = currentSize
        notifyResizeDelegates { $0.windowSizeMonitor(self, didEndResizing: size, screenSize: $1, deviceType: $2, rotate: $3) }
    }

    private func cancelResize() {
        pendingEnd?.cancel()
        pendingEnd = nil
        guard isResizing else { return }
        isResizing = false
        guard window != nil else { return }
        let size = currentSize
        notifyResizeDelegates { $0.windowSizeMonitor(self, didCancelResizing: size, screenSize: $1, deviceType: $2, rotate: $3) }
    }
}

@MainActor
enum MMTToolForDeviceWindowSizeMonitorRegistry {
    #if os(iOS)
    typealias MMTToolForDeviceWindow = UIWindow
    #else
    typealias MMTToolForDeviceWindow = NSWindow
    #endif

    private static var monitors: [ObjectIdentifier: MMTToolForDeviceWindowSizeMonitor] = [:]

    static func addDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate, window: MMTToolForDeviceWindow) {
        removeReleasedWindows()
        let id = ObjectIdentifier(window)
        let monitor: MMTToolForDeviceWindowSizeMonitor
        if let existing = monitors[id] {
            monitor = existing
        } else {
            monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
            monitors[id] = monitor
        }
        monitor.start(delegates: [delegate])
        #if os(iOS)
        MMTToolForDeviceScreen.share.addDelegate(delegate)
        #endif
    }

    static func removeDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate, window: MMTToolForDeviceWindow) {
        removeReleasedWindows()
        let monitor = monitors[ObjectIdentifier(window)]
        monitor?.removeDelegate(delegate)
        #if os(iOS)
        MMTToolForDeviceScreen.share.removeDelegate(delegate)
        #endif
    }

    static func ensureMonitor(for window: MMTToolForDeviceWindow) -> MMTToolForDeviceWindowSizeMonitor {
        removeReleasedWindows()
        let id = ObjectIdentifier(window)
        if let monitor = monitors[id] {
            if !monitor.isMonitoring {
                monitor.start()
            }
            return monitor
        }
        let monitor = MMTToolForDeviceWindowSizeMonitor(window: window)
        monitors[id] = monitor
        monitor.start()
        return monitor
    }

    fileprivate static func removeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor) {
        guard let window = monitor.window else {
            removeReleasedWindows()
            return
        }
        let id = ObjectIdentifier(window)
        if monitors[id] === monitor {
            monitors.removeValue(forKey: id)
        }
    }

    private static func removeReleasedWindows() {
        monitors = monitors.filter { $0.value.window != nil }
    }
}

#if os(iOS)
@MainActor
private final class MMTToolForDeviceWindowSizeObservationView: UIView {
    weak var monitor: MMTToolForDeviceWindowSizeMonitor?

    func observeHinge() {
        // Xcode 27.0 and 27.1 both ship Swift 6.4; only the newer UIKit SDK has the hinge API.
        #if !targetEnvironment(macCatalyst) && canImport(UIKit, _version: 9127.0.85)
        if #available(iOS 27.1, *) {
            addInteraction(UIHingeInteraction { [weak self] _, update in
                guard let status = update.hinge?.status else { return }
                switch status {
                    case .closed: self?.monitor?.updateHingeStatus(.closed)
                    case .partiallyOpen: self?.monitor?.updateHingeStatus(.partiallyOpen)
                    case .fullyOpen: self?.monitor?.updateHingeStatus(.fullyOpen)
                    case .unknown: break
                    @unknown default: break
                }
            })
        }
        #endif
    }

    @objc func sampleInterfaceOrientation() {
        monitor?.sampleInterfaceOrientation()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        monitor?.sampleSize()
    }
}
#endif
#endif
