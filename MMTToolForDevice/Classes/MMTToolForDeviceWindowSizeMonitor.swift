#if os(iOS) || os(macOS)
import Foundation

#if os(iOS)
import UIKit
#else
import AppKit
#endif

#if os(iOS)
/// The interface orientation of a window scene, not the physical device orientation.
public enum MMTToolForDeviceWindowInterfaceOrientation: Equatable {
    case unknown
    case portrait
    case portraitUpsideDown
    case landscapeLeft
    case landscapeRight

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
}
#endif

/// Inferred resize sessions, not native drag gestures. All sizes are in points.
@MainActor
public protocol MMTToolForDeviceWindowSizeMonitorDelegate: AnyObject {
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize)
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize)
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize)
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize)
    #if os(iOS)
    /// Reports a change in the window scene's interface orientation, not physical device rotation.
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateTo orientation: MMTToolForDeviceWindowInterfaceOrientation)
    /// Reports the previous and new interface orientations after a change is observed.
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation)
    #endif
}

#if os(iOS)
public extension MMTToolForDeviceWindowSizeMonitorDelegate {
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateTo orientation: MMTToolForDeviceWindowInterfaceOrientation) {}
    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation) {}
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

    #if os(iOS)
    fileprivate weak var window: UIWindow?
    private var observationView: MMTToolForDeviceWindowSizeObservationView?
    private var interfaceOrientation: MMTToolForDeviceWindowInterfaceOrientation = .unknown
    private var geometryObservation: NSKeyValueObservation?
    private var orientationDisplayLink: CADisplayLink?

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
    fileprivate func sampleInterfaceOrientation() {
        guard let window = observedWindow() else { return }
        updateInterfaceOrientation(MMTToolForDeviceWindowInterfaceOrientation(windowScene: window.windowScene))
    }

    func updateInterfaceOrientation(_ orientation: MMTToolForDeviceWindowInterfaceOrientation) {
        guard observedWindow() != nil, orientation != .unknown, orientation != interfaceOrientation else { return }
        let previous = interfaceOrientation
        interfaceOrientation = orientation
        guard !isSuspended, previous != .unknown else { return }
        notifyDelegates {
            $0.windowSizeMonitor(self, didRotateTo: orientation)
            $0.windowSizeMonitor(self, didRotateFrom: previous, to: orientation)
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
        guard !isSuspended else { return }

        pendingEnd?.cancel()
        let end = DispatchWorkItem { [weak self] in self?.endResize() }
        pendingEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: end)

        if !isResizing {
            isResizing = true
            notifyDelegates { $0.windowSizeMonitor(self, didBeginResizing: size) }
        } else {
            notifyDelegates { $0.windowSizeMonitor(self, didResize: size) }
        }
    }

    private func endResize() {
        guard isResizing, observedWindow() != nil else { return }
        pendingEnd = nil
        isResizing = false
        let size = currentSize
        notifyDelegates { $0.windowSizeMonitor(self, didEndResizing: size) }
    }

    private func cancelResize() {
        pendingEnd?.cancel()
        pendingEnd = nil
        guard isResizing else { return }
        isResizing = false
        guard window != nil else { return }
        let size = currentSize
        notifyDelegates { $0.windowSizeMonitor(self, didCancelResizing: size) }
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
    }

    static func removeDelegate(_ delegate: MMTToolForDeviceWindowSizeMonitorDelegate, window: MMTToolForDeviceWindow) {
        removeReleasedWindows()
        let monitor = monitors[ObjectIdentifier(window)]
        monitor?.removeDelegate(delegate)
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
