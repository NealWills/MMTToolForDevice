//
//  ViewController.swift
//  MMTToolForDevice
//
//  Created by Donghn on 03/14/2025.
//  Copyright (c) 2025 Donghn. All rights reserved.
//

import UIKit
import MMTToolForDevice

class ViewController: UIViewController {
    private let detailsLabel = UILabel()
    private let windowSizeLabel = UILabel()
    private let observerLabel = UILabel()
    private let toggleObserverButton = UIButton(type: .system)
    private let releaseObserverButton = UIButton(type: .system)
    private weak var monitoredWindow: UIWindow?
    private var resizeObserver: ExampleResizeObserver?
    private var observerIsRegistered = false
    private var primaryEvents: [String: Int] = [:]
    private var observerEvents: [String: Int] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground

        let titleLabel = UILabel()
        titleLabel.text = "Device Information"
        titleLabel.font = .preferredFont(forTextStyle: .title1)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityTraits.insert(.header)

        detailsLabel.font = .preferredFont(forTextStyle: .body)
        detailsLabel.adjustsFontForContentSizeCategory = true
        detailsLabel.numberOfLines = 0
        detailsLabel.accessibilityIdentifier = "deviceInfo"

        windowSizeLabel.font = .preferredFont(forTextStyle: .body)
        windowSizeLabel.adjustsFontForContentSizeCategory = true
        windowSizeLabel.numberOfLines = 0
        windowSizeLabel.accessibilityIdentifier = "primaryResizeInfo"

        observerLabel.font = .preferredFont(forTextStyle: .body)
        observerLabel.adjustsFontForContentSizeCategory = true
        observerLabel.numberOfLines = 0
        observerLabel.accessibilityIdentifier = "secondaryResizeInfo"

        toggleObserverButton.setTitle("Remove observer", for: .normal)
        toggleObserverButton.accessibilityIdentifier = "toggleResizeObserver"
        toggleObserverButton.addTarget(self, action: #selector(toggleObserver), for: .touchUpInside)
        releaseObserverButton.setTitle("Release observer", for: .normal)
        releaseObserverButton.accessibilityIdentifier = "releaseResizeObserver"
        releaseObserverButton.addTarget(self, action: #selector(releaseOrCreateObserver), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [
            titleLabel, detailsLabel, windowSizeLabel, observerLabel,
            toggleObserverButton, releaseObserverButton
        ])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        let scrollView = UIScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(stack)

        let safeArea = view.safeAreaLayoutGuide
        let content = scrollView.contentLayoutGuide
        let margin: CGFloat = 24
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safeArea.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 32),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: margin),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -margin),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -margin),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -2 * margin)
        ])
    }

    private static let pointsFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 3
        return formatter
    }()

    private func formatPoints(_ value: CGFloat) -> String {
        Self.pointsFormatter.string(from: NSNumber(value: Double(value))) ?? "\(Double(value))"
    }

    func displayDeviceInfo(_ model: MMTToolForDeviceModel) {
        let screenSize: String
        if let width = model.screenWidth, let height = model.screenHeight {
            screenSize = "\(formatPoints(width)) x \(formatPoints(height)) pt"
        } else {
            screenSize = "Unavailable"
        }

        let simulator = model.isSimulator.map { $0 ? "Yes" : "No" } ?? "Unknown"
        detailsLabel.text = """
            Type: \(model.type?.rawValue ?? "Unknown")
            Model: \(model.version?.rawValue ?? "Unknown")
            Simulator: \(simulator)
            Screen: \(screenSize)
            """
    }

    func displayWindowSize(_ size: CGSize, phase: String) {
        if phase != "Ready" { primaryEvents[phase, default: 0] += 1 }
        windowSizeLabel.text = """
            Delegate 1: SceneDelegate
            Window: \(formatPoints(size.width)) x \(formatPoints(size.height)) pt
            Resize: \(phase)
            \(eventCounts(primaryEvents))
            """
    }

    func observeWindowSize(window: UIWindow) {
        monitoredWindow = window
        displayWindowSize(window.bounds.size, phase: "Ready")
        createObserver()
    }

    private func createObserver() {
        guard let window = monitoredWindow else { return }
        observerEvents = [:]
        let observer = ExampleResizeObserver { [weak self] size, phase in
            guard let self = self else { return }
            self.observerEvents[phase, default: 0] += 1
            self.observerLabel.text = """
                Delegate 2: ExampleResizeObserver
                Window: \(self.formatPoints(size.width)) x \(self.formatPoints(size.height)) pt
                Resize: \(phase)
                \(self.eventCounts(self.observerEvents))
                """
        }
        resizeObserver = observer
        MMTToolForDevice.addDelegate(observer, window: window)
        observerIsRegistered = true
        observerLabel.text = "Delegate 2: Ready\n\(eventCounts(observerEvents))"
        toggleObserverButton.isEnabled = true
        toggleObserverButton.setTitle("Remove observer", for: .normal)
        releaseObserverButton.setTitle("Release observer", for: .normal)
    }

    @objc private func toggleObserver() {
        guard let window = monitoredWindow, let observer = resizeObserver else { return }
        if observerIsRegistered {
            MMTToolForDevice.removeDelegate(observer, window: window)
        } else {
            MMTToolForDevice.addDelegate(observer, window: window)
        }
        observerIsRegistered.toggle()
        toggleObserverButton.setTitle(observerIsRegistered ? "Remove observer" : "Add observer", for: .normal)
    }

    @objc private func releaseOrCreateObserver() {
        guard resizeObserver != nil else {
            createObserver()
            return
        }
        weak var releasedObserver = resizeObserver
        // Deliberately omit removeDelegate: the monitor must not retain this object.
        resizeObserver = nil
        observerIsRegistered = false
        observerLabel.text = "Delegate 2 released: \(releasedObserver == nil ? "Yes" : "No")\n\(eventCounts(observerEvents))"
        toggleObserverButton.isEnabled = false
        releaseObserverButton.setTitle("Create observer", for: .normal)
    }

    private func eventCounts(_ counts: [String: Int]) -> String {
        "Began: \(counts["Began", default: 0]), Resizing: \(counts["Resizing", default: 0]), "
            + "Ended: \(counts["Ended", default: 0]), Cancelled: \(counts["Cancelled", default: 0])"
    }
}

@MainActor
private final class ExampleResizeObserver: WindowSizeMonitorDelegate {
    private let onEvent: (CGSize, String) -> Void

    init(onEvent: @escaping (CGSize, String) -> Void) {
        self.onEvent = onEvent
    }

    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didBeginResizing size: CGSize) {
        onEvent(size, "Began")
    }

    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didResize size: CGSize) {
        onEvent(size, "Resizing")
    }

    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didEndResizing size: CGSize) {
        onEvent(size, "Ended")
    }

    func windowSizeMonitor(_ monitor: WindowSizeMonitor, didCancelResizing size: CGSize) {
        onEvent(size, "Cancelled")
    }
}

