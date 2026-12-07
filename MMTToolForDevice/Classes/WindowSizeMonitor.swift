#if os(iOS) || os(macOS)
import Foundation

#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Inferred resize sessions, not native drag gestures. All sizes are in points.
@MainActor
public protocol WindowSizeMonitorDelegate: AnyObject {
    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didBeginResizing size: CGSize)
    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didResize size: CGSize)
    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didEndResizing size: CGSize)
    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didCancelResizing size: CGSize)
}

/// Retain one monitor per window. A 250 ms quiet period ends an inferred resize.
@MainActor
public final class WindowSizeMonitor: NSObject {
    private let delegates = NSHashTable<AnyObject>(options: [.weakMemory, .objectPointerPersonality])
    public private(set) var currentSize: CGSize
    public private(set) var isMonitoring = false

    private var isResizing = false
    private var isSuspended = false
    private var pendingEnd: DispatchWorkItem?

    /// Registers by object identity without retaining the delegate or adding duplicates.
    public func addDelegate(_ delegate: WindowSizeMonitorDelegate) {
        delegates.add(delegate)
    }

    public func removeDelegate(_ delegate: WindowSizeMonitorDelegate) {
        delegates.remove(delegate)
        if delegates.allObjects.isEmpty { stop() }
    }

    private func notifyDelegates(_ action: (WindowSizeMonitorDelegate) -> Void) {
        let snapshot = delegates.allObjects.compactMap { $0 as? WindowSizeMonitorDelegate }
        snapshot.forEach(action)
    }

    #if os(iOS)
    fileprivate weak var window: UIWindow?
    private var observationView: WindowSizeObservationView?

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
        let view = observationView
        Task { @MainActor in view?.removeFromSuperview() }
        #endif
    }

    /// Captures the initial size without emitting a resize event. Safe to call repeatedly.
    @discardableResult
    public func start(delegates: [WindowSizeMonitorDelegate] = []) -> WindowSizeMonitor {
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
        let view = WindowSizeObservationView(frame: window.bounds)
        view.monitor = self
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        window.addSubview(view)
        observationView = view
        if let scene = window.windowScene {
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
            WindowSizeMonitorRegistry.removeMonitor(self)
        }
        guard isMonitoring else { return }
        isMonitoring = false
        NotificationCenter.default.removeObserver(self)
        #if os(iOS)
        observationView?.monitor = nil
        observationView?.removeFromSuperview()
        observationView = nil
        #endif
        cancelResize()
    }

    @objc private func suspend() {
        guard observedWindow() != nil else { return }
        isSuspended = true
        cancelResize()
    }

    @objc private func resume() {
        // Refresh the baseline without treating background changes as a new resize.
        isSuspended = true
        sampleSize()
        isSuspended = false
    }

    private func observedWindow() -> WindowSizeMonitorRegistry.Window? {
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
enum WindowSizeMonitorRegistry {
    #if os(iOS)
    typealias Window = UIWindow
    #else
    typealias Window = NSWindow
    #endif

    private static var monitors: [ObjectIdentifier: WindowSizeMonitor] = [:]

    static func addDelegate(_ delegate: WindowSizeMonitorDelegate, window: Window) {
        removeReleasedWindows()
        let id = ObjectIdentifier(window)
        let monitor: WindowSizeMonitor
        if let existing = monitors[id] {
            monitor = existing
        } else {
            monitor = WindowSizeMonitor(window: window)
            monitors[id] = monitor
        }
        monitor.start(delegates: [delegate])
    }

    static func removeDelegate(_ delegate: WindowSizeMonitorDelegate, window: Window) {
        removeReleasedWindows()
        let monitor = monitors[ObjectIdentifier(window)]
        monitor?.removeDelegate(delegate)
    }

    fileprivate static func removeMonitor(_ monitor: WindowSizeMonitor) {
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
private final class WindowSizeObservationView: UIView {
    weak var monitor: WindowSizeMonitor?

    override func layoutSubviews() {
        super.layoutSubviews()
        monitor?.sampleSize()
    }
}
#endif
#endif
