//
//  MMTToolForDeviceViewController.swift
//  MMTToolForDevice
//
//  Created by Donghn on 03/14/2025.
//  Copyright (c) 2025 Donghn. All rights reserved.
//

import UIKit
import MMTToolForDevice

class MMTToolForDeviceViewController: UIViewController {
    private let dashboard = UIStackView()
    private let overview = UIStackView()
    private let actions = UIStackView()
    private let deviceSummary = UIView()
    private let rotationSummary = UIView()
    private let primarySummary = UIView()
    private let observerSummary = UIView()
    private let deviceNameLabel = UILabel()
    private let modelLabel = UILabel()
    private let screenLabel = UILabel()
    private let rotationLabel = UILabel()
    private let rotationCountLabel = UILabel()
    private let windowSizeLabel = UILabel()
    private let resizePhaseLabel = UILabel()
    private let primaryCountsLabel = UILabel()
    private let observerStatusLabel = UILabel()
    private let observerCountsLabel = UILabel()
    private let toggleObserverButton = UIButton(type: .system)
    private let releaseObserverButton = UIButton(type: .system)
    private weak var monitoredWindow: UIWindow?
    private var resizeObserver: MMTToolForDeviceExampleResizeObserver?
    private var observerIsRegistered = false
    private var rotationCount = 0
    private var primaryEvents: [String: Int] = [:]
    private var observerEvents: [String: Int] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemGroupedBackground
        view.tintColor = .systemIndigo

        let brand = label("MMTToolForDevice", style: .subheadline, color: .white.withAlphaComponent(0.88))
        let heading = label("Device Dashboard", style: .largeTitle, color: .white)
        heading.accessibilityTraits.insert(.header)
        let intro = label("Inspect this device and watch its window change.", style: .subheadline, color: .white.withAlphaComponent(0.88))
        let header = stack([brand, heading, intro], spacing: 6, in: UIView(),
                           background: UIColor(red: 0.22, green: 0.20, blue: 0.53, alpha: 1))

        configure(deviceNameLabel, style: .title2)
        configure(screenLabel, style: .headline, monospaced: true)
        configure(modelLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        modelLabel.lineBreakMode = .byCharWrapping
        stack([
            sectionTitle("Device", symbol: "iphone"),
            deviceNameLabel,
            divider(),
            label("Fixed display size", style: .footnote, color: .secondaryLabel),
            screenLabel,
            label("SDK model", style: .footnote, color: .secondaryLabel),
            modelLabel
        ], spacing: 8, in: deviceSummary, background: .secondarySystemGroupedBackground)
        makeAccessible(deviceSummary, identifier: "deviceInfo")

        configure(windowSizeLabel, style: .title2, monospaced: true)
        configure(resizePhaseLabel, style: .subheadline, color: .secondaryLabel)
        configure(rotationLabel, style: .headline)
        configure(rotationCountLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        stack([label("Interface orientation", style: .footnote, color: .secondaryLabel),
               rotationLabel, rotationCountLabel], spacing: 4, in: rotationSummary)
        makeAccessible(rotationSummary, identifier: "interfaceRotationInfo")

        let windowCard = stack([
            sectionTitle("Live Window", symbol: "rectangle.dashed"),
            windowSizeLabel,
            resizePhaseLabel,
            divider(),
            rotationSummary
        ], spacing: 8, in: UIView(), background: .secondarySystemGroupedBackground)
        stack([deviceSummary, windowCard], spacing: 12, in: overview)
        overview.distribution = .fillEqually

        configure(primaryCountsLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        configure(observerStatusLabel, style: .subheadline, color: .secondaryLabel)
        configure(observerCountsLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        stack([label("Scene delegate", style: .headline), primaryCountsLabel], spacing: 4, in: primarySummary)
        stack([label("Secondary observer", style: .headline), observerStatusLabel, observerCountsLabel],
              spacing: 4, in: observerSummary)
        makeAccessible(primarySummary, identifier: "primaryResizeInfo")
        makeAccessible(observerSummary, identifier: "secondaryResizeInfo")
        configureControl(toggleObserverButton, identifier: "toggleResizeObserver", action: #selector(toggleObserver))
        configureControl(releaseObserverButton, identifier: "releaseResizeObserver", action: #selector(releaseOrCreateObserver))
        stack([toggleObserverButton, releaseObserverButton], spacing: 8, in: actions)
        actions.distribution = .fillEqually
        let diagnostics = stack([
            sectionTitle("Listener Debugger", symbol: "waveform.path"),
            primarySummary, divider(), observerSummary, actions
        ], spacing: 12, in: UIView(), background: .secondarySystemGroupedBackground)
        stack([header, overview, diagnostics], spacing: 12, in: dashboard)

        let scrollView = UIScrollView()
        scrollView.accessibilityIdentifier = "deviceDashboard"
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(dashboard)
        dashboard.translatesAutoresizingMaskIntoConstraints = false

        let safeArea = view.safeAreaLayoutGuide
        let content = scrollView.contentLayoutGuide
        let preferredWidth = dashboard.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -32)
        preferredWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safeArea.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            dashboard.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            dashboard.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            dashboard.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            dashboard.widthAnchor.constraint(lessThanOrEqualTo: content.widthAnchor, constant: -32),
            dashboard.widthAnchor.constraint(lessThanOrEqualToConstant: 760),
            preferredWidth
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        let accessibilitySize = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        let overviewAxis: NSLayoutConstraint.Axis = dashboard.bounds.width >= 620 && !accessibilitySize ? .horizontal : .vertical
        let actionsAxis: NSLayoutConstraint.Axis = dashboard.bounds.width >= 350 && !accessibilitySize ? .horizontal : .vertical
        if overview.axis != overviewAxis { overview.axis = overviewAxis }
        if actions.axis != actionsAxis { actions.axis = actionsAxis }
    }

    private func label(_ text: String, style: UIFont.TextStyle, color: UIColor = .label) -> UILabel {
        let label = UILabel()
        configure(label, style: style, color: color)
        label.text = text
        return label
    }

    private func configure(_ label: UILabel, style: UIFont.TextStyle, color: UIColor = .label, monospaced: Bool = false) {
        let font = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        let base = monospaced ? UIFont.monospacedDigitSystemFont(ofSize: font.pointSize, weight: style == .title2 ? .semibold : .regular) : font
        label.font = UIFontMetrics(forTextStyle: style).scaledFont(for: base)
        label.textColor = color
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
    }

    private func sectionTitle(_ text: String, symbol: String) -> UIView {
        let title = label(text, style: .headline)
        title.accessibilityTraits.insert(.header)
        let icon = UIImageView(image: UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(textStyle: .headline)))
        icon.adjustsImageSizeForAccessibilityContentSizeCategory = true
        icon.contentMode = .scaleAspectFit
        icon.setContentHuggingPriority(.required, for: .horizontal)
        icon.setContentCompressionResistancePriority(.required, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [icon, title])
        row.alignment = .center
        row.spacing = 8
        return row
    }

    private func divider() -> UIView {
        let line = UIView()
        line.backgroundColor = .separator
        line.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        return line
    }

    @discardableResult
    private func stack(_ views: [UIView], spacing: CGFloat, in container: UIView, background: UIColor? = nil) -> UIView {
        let stack = (container as? UIStackView) ?? UIStackView()
        stack.axis = .vertical
        stack.spacing = spacing
        views.forEach(stack.addArrangedSubview)
        if let background = background {
            container.backgroundColor = background
            container.layer.cornerRadius = 20
            container.layer.cornerCurve = .continuous
            container.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
        } else {
            container.directionalLayoutMargins = .zero
        }
        if stack !== container {
            container.addSubview(stack)
            stack.translatesAutoresizingMaskIntoConstraints = false
            let margins = container.layoutMarginsGuide
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
                stack.topAnchor.constraint(equalTo: margins.topAnchor),
                stack.bottomAnchor.constraint(equalTo: margins.bottomAnchor)
            ])
        }
        return container
    }

    private func makeAccessible(_ view: UIView, identifier: String) {
        view.isAccessibilityElement = true
        view.accessibilityTraits = .staticText
        view.accessibilityIdentifier = identifier
    }

    private func configureControl(_ button: UIButton, identifier: String, action: Selector) {
        var configuration = UIButton.Configuration.tinted()
        configuration.baseForegroundColor = .systemIndigo
        configuration.cornerStyle = .medium
        button.configuration = configuration
        button.titleLabel?.numberOfLines = 0
        button.accessibilityIdentifier = identifier
        button.addTarget(self, action: action, for: .touchUpInside)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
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

        let family = model.type?.rawValue ?? "Unknown device"
        let version = model.version?.rawValue ?? "Unknown"
        let simulator = model.isSimulator.map { $0 ? "Yes" : "No" } ?? "Unknown"
        if model.isSimulator == true {
            if let simulatorFamily = model.simulatorFamily, simulatorFamily != .unknown {
                deviceNameLabel.text = "\(simulatorFamily.rawValue) Simulator"
            } else {
                deviceNameLabel.text = "iOS Simulator"
            }
        } else {
            deviceNameLabel.text = family
        }
        screenLabel.text = screenSize
        modelLabel.text = version
        deviceSummary.accessibilityLabel = """
            \(deviceNameLabel.text ?? family)
            Model: \(version)
            Simulator: \(simulator)
            Fixed display: \(screenSize)
            """
        displayInterfaceOrientation(model.interfaceOrientation)
    }

    func displayWindowSize(_ size: CGSize, phase: String) {
        if phase != "Ready" { primaryEvents[phase, default: 0] += 1 }
        let dimensions = "\(formatPoints(size.width)) x \(formatPoints(size.height)) pt"
        windowSizeLabel.text = dimensions
        resizePhaseLabel.text = phase == "Ready" ? "Monitoring window size" : "Resize: \(phase)"
        primaryCountsLabel.text = eventCounts(primaryEvents, separator: " \u{00B7} ")
        primarySummary.accessibilityLabel = """
            Delegate 1: Scene delegate
            Window: \(dimensions)
            Resize: \(phase)
            \(eventCounts(primaryEvents))
            """
    }

    func displayInterfaceRotation(_ orientation: MMTToolForDeviceWindowInterfaceOrientation) {
        rotationCount += 1
        displayInterfaceOrientation(orientation)
    }

    private func displayInterfaceOrientation(_ orientation: MMTToolForDeviceWindowInterfaceOrientation) {
        let direction: String
        switch orientation {
        case .portrait: direction = "Portrait"
        case .portraitUpsideDown: direction = "Upside-down portrait"
        case .landscapeLeft: direction = "Landscape left"
        case .landscapeRight: direction = "Landscape right"
        case .unknown: direction = "Unknown"
        }
        rotationLabel.text = direction
        rotationCountLabel.text = rotationCount == 1 ? "1 rotation" : "\(rotationCount) rotations"
        rotationSummary.accessibilityLabel = "Rotation: \(direction)\nRotations: \(rotationCount)"
    }

    func observeWindowSize(window: UIWindow) {
        monitoredWindow = window
        displayWindowSize(window.bounds.size, phase: "Ready")
        createObserver()
    }

    private func createObserver() {
        guard let window = monitoredWindow else { return }
        observerEvents = [:]
        let observer = MMTToolForDeviceExampleResizeObserver { [weak self] size, phase in
            guard let self = self else { return }
            self.observerEvents[phase, default: 0] += 1
            let dimensions = "\(self.formatPoints(size.width)) x \(self.formatPoints(size.height)) pt"
            self.observerStatusLabel.text = "\(phase) \u{00B7} \(dimensions)"
            self.observerCountsLabel.text = self.eventCounts(self.observerEvents, separator: " \u{00B7} ")
            self.observerSummary.accessibilityLabel = """
                Delegate 2: Resize observer
                Window: \(dimensions)
                Resize: \(phase)
                \(self.eventCounts(self.observerEvents))
                """
        }
        resizeObserver = observer
        MMTToolForDevice.addDelegate(observer, window: window)
        observerIsRegistered = true
        observerStatusLabel.text = "Ready"
        observerCountsLabel.text = eventCounts(observerEvents, separator: " \u{00B7} ")
        observerSummary.accessibilityLabel = "Delegate 2: Ready\n\(eventCounts(observerEvents))"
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
        let didRelease = releasedObserver == nil
        observerStatusLabel.text = didRelease ? "Released" : "Still retained"
        observerSummary.accessibilityLabel = "Delegate 2 released: \(didRelease ? "Yes" : "No")\n\(eventCounts(observerEvents))"
        toggleObserverButton.isEnabled = false
        releaseObserverButton.setTitle("Create observer", for: .normal)
    }

    private func eventCounts(_ counts: [String: Int], separator: String = ", ") -> String {
        ["Began", "Resizing", "Ended", "Cancelled"]
            .map { "\($0): \(counts[$0, default: 0])" }
            .joined(separator: separator)
    }
}

@MainActor
private final class MMTToolForDeviceExampleResizeObserver: MMTToolForDeviceWindowSizeMonitorDelegate {
    private let onEvent: (CGSize, String) -> Void

    init(onEvent: @escaping (CGSize, String) -> Void) {
        self.onEvent = onEvent
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize) {
        onEvent(size, "Began")
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize) {
        onEvent(size, "Resizing")
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize) {
        onEvent(size, "Ended")
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize) {
        onEvent(size, "Cancelled")
    }
}

