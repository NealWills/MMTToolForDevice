//
//  MMTToolForDeviceViewController.swift
//  MMTToolForDevice
//
//  Created by Donghn on 03/14/2025.
//  Copyright (c) 2025 Donghn. All rights reserved.
//

import MMTToolForDevice
import UIKit

class MMTToolForDeviceViewController: UIViewController {
    enum WindowEvent {
        case resize(phase: String, size: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation)
        case rotation(from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, hingeStatus: MMTToolForDeviceHingeStatus)
        case hinge(from: MMTToolForDeviceHingeStatus, to: MMTToolForDeviceHingeStatus, size: CGSize, rotate: MMTToolForDeviceWindowInterfaceOrientation)
    }

    enum Listener: String {
        case sceneDelegate = "Scene delegate"
        case secondaryObserver = "Secondary observer"
    }

    private let dashboard = UIStackView()
    private let overview = UIStackView()
    private let listenerSummaries = UIStackView()
    private let actions = UIStackView()
    private let deviceSummary = UIView()
    private let rotationSummary = UIView()
    private let primarySummary = UIView()
    private let observerSummary = UIView()
    private let deviceNameLabel = UILabel()
    private let versionLabel = UILabel()
    private let typeLabel = UILabel()
    private let simulatorVersionLabel: UILabel = {
        let label = UILabel()
        label.isHidden = true
        return label
    }()

    private let screenWidthLabel = UILabel()
    private let screenHeightLabel = UILabel()
    private let screenScaleLabel = UILabel()
    private let modelWindowSizeLabel = UILabel()
    private let brightnessLabel = UILabel()
    private let isCapturedLabel = UILabel()
    private let referenceDisplayModeLabel = UILabel()
    private let iphoneDuoFoldStatusLabel = UILabel()
    private let isPhoneLabel = UILabel()
    private let isPhoneDuoLabel = UILabel()
    private let isPodLabel = UILabel()
    private let isPadLabel = UILabel()
    private let isMacLabel = UILabel()
    private let rotationLabel = UILabel()
    private let rotationCountLabel = UILabel()
    private let rotationHingeLabel: UILabel = {
        let label = UILabel()
        label.isHidden = true
        return label
    }()

    private let hingeLabel: UILabel = {
        let label = UILabel()
        label.isHidden = true
        return label
    }()

    private let windowSizeLabel = UILabel()
    private let resizePhaseLabel = UILabel()
    private let primaryResizeLabel = UILabel()
    private let primaryCountsLabel = UILabel()
    private let observerStatusLabel = UILabel()
    private let observerRotationLabel = UILabel()
    private let observerHingeLabel = UILabel()
    private let observerCountsLabel = UILabel()
    private let toggleObserverButton = UIButton(type: .system)
    private let releaseObserverButton = UIButton(type: .system)
    private weak var monitoredWindow: UIWindow?
    private var deviceModel: MMTToolForDeviceModel?
    private var windowObserver: MMTToolForDeviceExampleWindowObserver?
    private var observerIsRegistered = false
    private var primaryEvents: [String: Int] = [:]
    private var observerEvents: [String: Int] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemGroupedBackground
        view.tintColor = .systemIndigo

        let brand = label("MMTToolForDevice", style: .footnote, color: .white.withAlphaComponent(0.88))
        let heading = label("Device Dashboard", style: .title1, color: .white)
        heading.accessibilityTraits.insert(.header)
        let intro = label("Inspect this device and watch its window change.", style: .footnote, color: .white.withAlphaComponent(0.88))
        let header = stack([brand, heading, intro], spacing: 2, in: UIView(),
                           background: UIColor(red: 0.22, green: 0.20, blue: 0.53, alpha: 1))

        configure(deviceNameLabel, style: .headline)
        configure(screenWidthLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        configure(screenHeightLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        configure(iphoneDuoFoldStatusLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        for detailLabel in [
            screenWidthLabel, screenHeightLabel,
            screenScaleLabel, modelWindowSizeLabel, brightnessLabel, isCapturedLabel, referenceDisplayModeLabel,
            versionLabel, typeLabel, simulatorVersionLabel,
            isPhoneLabel, isPhoneDuoLabel, isPodLabel, isPadLabel, isMacLabel,
        ] {
            configure(detailLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
            detailLabel.lineBreakMode = .byCharWrapping
        }
        stack([
            sectionTitle("Device", symbol: "iphone"),
            deviceNameLabel,
            divider(),
            row([screenWidthLabel, screenHeightLabel]),
            row([screenScaleLabel, modelWindowSizeLabel]),
            row([brightnessLabel, isCapturedLabel]),
            referenceDisplayModeLabel,
            iphoneDuoFoldStatusLabel,
            versionLabel,
            typeLabel,
            simulatorVersionLabel,
            row([isPhoneLabel, isPhoneDuoLabel, isPodLabel]),
            row([isPadLabel, isMacLabel]),
        ], spacing: 4, in: deviceSummary, background: .secondarySystemGroupedBackground)
        makeAccessible(deviceSummary, identifier: "deviceInfo")

        configure(windowSizeLabel, style: .headline, monospaced: true)
        configure(resizePhaseLabel, style: .subheadline, color: .secondaryLabel)
        configure(rotationLabel, style: .headline)
        configure(rotationCountLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        configure(rotationHingeLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        rotationHingeLabel.accessibilityIdentifier = "rotationHingeInfo"
        configure(hingeLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        hingeLabel.accessibilityIdentifier = "hingeInfo"
        stack([label("Interface orientation", style: .footnote, color: .secondaryLabel),
               rotationLabel, rotationCountLabel], spacing: 4, in: rotationSummary)
        makeAccessible(rotationSummary, identifier: "interfaceRotationInfo")

        let windowCard = stack([
            sectionTitle("Live Window", symbol: "rectangle.dashed"),
            windowSizeLabel,
            resizePhaseLabel,
            divider(),
            rotationSummary,
            rotationHingeLabel,
            hingeLabel,
        ], spacing: 4, in: UIView(), background: .secondarySystemGroupedBackground)
        stack([deviceSummary, windowCard], spacing: 8, in: overview)
        overview.distribution = .fillEqually

        configure(primaryCountsLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        configure(observerStatusLabel, style: .subheadline, color: .secondaryLabel)
        configure(observerCountsLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        for detailsLabel in [primaryResizeLabel, observerRotationLabel, observerHingeLabel] {
            configure(detailsLabel, style: .footnote, color: .secondaryLabel, monospaced: true)
        }
        stack([label(Listener.sceneDelegate.rawValue, style: .headline), primaryResizeLabel, primaryCountsLabel],
              spacing: 4, in: primarySummary)
        stack([label(Listener.secondaryObserver.rawValue, style: .headline), observerStatusLabel,
               observerRotationLabel, observerHingeLabel, observerCountsLabel], spacing: 4, in: observerSummary)
        makeAccessible(primarySummary, identifier: "primaryResizeInfo")
        makeAccessible(observerSummary, identifier: "secondaryResizeInfo")
        configureControl(toggleObserverButton, identifier: "toggleResizeObserver", action: #selector(toggleObserver))
        configureControl(releaseObserverButton, identifier: "releaseResizeObserver", action: #selector(releaseOrCreateObserver))
        stack([toggleObserverButton, releaseObserverButton], spacing: 8, in: actions)
        actions.distribution = .fillEqually
        stack([primarySummary, observerSummary], spacing: 8, in: listenerSummaries)
        listenerSummaries.distribution = .fillEqually
        let diagnostics = stack([
            sectionTitle("Listener Debugger", symbol: "waveform.path"),
            listenerSummaries, actions,
        ], spacing: 8, in: UIView(), background: .secondarySystemGroupedBackground)
        stack([header, overview, diagnostics], spacing: 8, in: dashboard)

        let scrollView = UIScrollView()
        // The scroll view is pinned to the safe area manually; automatic inset
        // conversion feeds a layout feedback loop during live window resize.
        scrollView.contentInsetAdjustmentBehavior = .never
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
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            dashboard.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            dashboard.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: 0),
            dashboard.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            dashboard.widthAnchor.constraint(lessThanOrEqualTo: content.widthAnchor, constant: -32),
            dashboard.widthAnchor.constraint(lessThanOrEqualToConstant: 760),
            preferredWidth,
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        let accessibilitySize = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        // Derive from the view bounds: the dashboard width may not be resolved on the first layout pass.
        let dashboardWidth = min(view.bounds.width - 32, 760)
        let overviewAxis: NSLayoutConstraint.Axis = dashboardWidth >= 620 && !accessibilitySize ? .horizontal : .vertical
        let actionsAxis: NSLayoutConstraint.Axis = dashboardWidth - 24 >= 350 && !accessibilitySize ? .horizontal : .vertical
        if overview.axis != overviewAxis { overview.axis = overviewAxis }
        if listenerSummaries.axis != overviewAxis { listenerSummaries.axis = overviewAxis }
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
            container.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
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
                stack.bottomAnchor.constraint(lessThanOrEqualTo: margins.bottomAnchor),
            ])
        }
        return container
    }

    private func row(_ views: [UIView], spacing: CGFloat = 8) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .horizontal
        stack.spacing = spacing
        stack.distribution = .fillEqually
        stack.alignment = .top
        return stack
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
        deviceModel = model
        let screenTexts = updateScreenLabels(model)
        let type = model.type?.rawValue ?? "Unknown device"
        let versionText = "Version: \(MMTToolForDeviceDevice.version().rawValue)"
        let typeText = "Type: \(type)"
        let simulator = model.isSimulator.map { $0 ? "Yes" : "No" } ?? "Unknown"
        let simulatorVersion: String?
        if model.isSimulator == true {
            simulatorVersion = "Simulator version: \(model.version?.rawValue ?? "Unknown")"
            if let simulatorFamily = model.simulatorFamily, simulatorFamily != .unknown {
                deviceNameLabel.text = "\(simulatorFamily.rawValue) Simulator"
            } else {
                deviceNameLabel.text = "iOS Simulator"
            }
        } else {
            simulatorVersion = nil
            deviceNameLabel.text = type
        }
        iphoneDuoFoldStatusLabel.text = "Fold status: \(title(for: model.iphoneDuoFoldStatus))"
        versionLabel.text = versionText
        typeLabel.text = typeText
        simulatorVersionLabel.text = simulatorVersion
        simulatorVersionLabel.isHidden = simulatorVersion == nil
        let classifications: [(UILabel, String, Bool?)] = [
            (isPhoneLabel, "isPhone", model.isPhone),
            (isPhoneDuoLabel, "isPhoneDuo", model.isPhoneDuo),
            (isPodLabel, "isPod", model.isPod),
            (isPadLabel, "isPad", model.isPad),
            (isMacLabel, "isMac", model.isMac),
        ]
        let classificationTexts = classifications.map { label, name, value in
            let text = "\(name): \(value.map { $0 ? "Yes" : "No" } ?? "Unknown")"
            label.text = text
            return text
        }
        let summaryLines = ([deviceNameLabel.text] + screenTexts + [
            versionText, typeText, simulatorVersion,
            "Fold status: \(title(for: model.iphoneDuoFoldStatus))",
            "Simulator: \(simulator)",
        ]).compactMap { $0 }
        deviceSummary.accessibilityLabel = (summaryLines + classificationTexts).joined(separator: "\n")
        displayInterfaceOrientation(model.interfaceOrientation)
    }

    private func updateScreenLabels(_ model: MMTToolForDeviceModel) -> [String] {
        func dimensionText(_ value: CGFloat?) -> String {
            value.map { "\(formatPoints($0)) pt" } ?? "Unavailable"
        }
        let texts = [
            "screenWidth: \(dimensionText(model.screenSize?.width))",
            "screenHeight: \(dimensionText(model.screenSize?.height))",
            "screenScale: \(model.screenScale.map { formatPoints($0) } ?? "Unavailable")",
            "windowSize: \(model.windowSize.map { dimensions($0) } ?? "Unavailable")",
            "brightness: \(model.brightness.map { formatPoints($0) } ?? "Unavailable")",
            "isCaptured: \(model.isCaptured.map { $0 ? "Yes" : "No" } ?? "Unknown")",
            "referenceDisplayModeStatus: \(model.referenceDisplayModeStatus.map { title(for: $0) } ?? "Unavailable")",
        ]
        let labels = [
            screenWidthLabel, screenHeightLabel, screenScaleLabel, modelWindowSizeLabel,
            brightnessLabel, isCapturedLabel, referenceDisplayModeLabel,
        ]
        for (label, text) in zip(labels, texts) {
            label.text = text
        }
        return texts
    }

    func refreshScreenValues() {
        guard let model = deviceModel else { return }
        let texts = updateScreenLabels(model)
        guard let summary = deviceSummary.accessibilityLabel else { return }
        let prefixes = [
            "screenWidth:", "screenHeight:", "screenScale:", "windowSize:",
            "brightness:", "isCaptured:", "referenceDisplayModeStatus:",
        ]
        let lines = summary.components(separatedBy: "\n").map { line -> String in
            if let index = prefixes.firstIndex(where: { line.hasPrefix($0) }) {
                return texts[index]
            }
            return line
        }
        deviceSummary.accessibilityLabel = lines.joined(separator: "\n")
    }

    private func title(for status: MMTToolForDeviceReferenceDisplayModeStatus) -> String {
        switch status {
            case .notSupported: return "Not supported"
            case .notEnabled: return "Not enabled"
            case .limited: return "Limited"
            case .enabled: return "Enabled"
        }
    }

    func displayInitialHingeStatus(_ status: MMTToolForDeviceHingeStatus) {
        iphoneDuoFoldStatusLabel.text = "Fold status: \(title(for: status))"
        let foldText = "Fold status: \(title(for: status))"
        if let summary = deviceSummary.accessibilityLabel {
            let lines = summary.components(separatedBy: "\n").map { line in
                line.hasPrefix("Fold status:") ? foldText : line
            }
            deviceSummary.accessibilityLabel = lines.joined(separator: "\n")
        }
    }

    private func dimensions(_ size: CGSize) -> String {
        "\(formatPoints(size.width)) x \(formatPoints(size.height)) pt"
    }

    func displayWindowEvent(_ event: WindowEvent, from listener: Listener) {
        let isPrimary = listener == .sceneDelegate
        let details: String
        let countKey: String
        switch event {
            case let .resize(phase, size, deviceType, rotate):
                let sizeText = dimensions(size)
                details = "Window: \(sizeText)\nResize: \(phase)\nDevice type: \(deviceType.rawValue)\nOrientation: \(title(for: rotate))"
                countKey = phase
                if isPrimary {
                    windowSizeLabel.text = sizeText
                    resizePhaseLabel.text = "Resize: \(phase)"
                    primaryResizeLabel.text = details
                } else {
                    observerStatusLabel.text = details
                }
            case let .rotation(from, to, size, hingeStatus):
                details = "Rotation: \(title(for: from)) \u{2192} \(title(for: to))\nWindow at rotation: \(dimensions(size))\nHinge at rotation: \(title(for: hingeStatus))"
                countKey = "Rotations"
                let label = isPrimary ? rotationHingeLabel : observerRotationLabel
                label.text = details
                label.isHidden = false
                if isPrimary {
                    windowSizeLabel.text = dimensions(size)
                    iphoneDuoFoldStatusLabel.text = "Fold status: \(title(for: hingeStatus))"
                }
            case let .hinge(from, to, size, rotate):
                details = "Hinge: \(title(for: from)) \u{2192} \(title(for: to))\nWindow at update: \(dimensions(size))\nRotation at update: \(title(for: rotate))"
                countKey = "Hinge changes"
                let label = isPrimary ? hingeLabel : observerHingeLabel
                label.text = details
                label.isHidden = false
                if isPrimary {
                    iphoneDuoFoldStatusLabel.text = "Fold status: \(title(for: to))"
                }
        }

        NSLog("MMTToolForDevice_Example [%@] %@", listener.rawValue, details.replacingOccurrences(of: "\n", with: " | "))
        if isPrimary {
            primaryEvents[countKey, default: 0] += 1
            if case let .rotation(_, to, _, _) = event {
                displayInterfaceOrientation(to)
            }
            refreshScreenValues()
            updatePrimarySummary()
        } else {
            observerEvents[countKey, default: 0] += 1
            updateObserverSummary()
        }
    }

    private func title(for status: MMTToolForDeviceHingeStatus) -> String {
        switch status {
            case .closed: return "Closed"
            case .partiallyOpen: return "Partially open"
            case .fullyOpen: return "Fully open"
        }
    }

    private func title(for orientation: MMTToolForDeviceWindowInterfaceOrientation) -> String {
        switch orientation {
            case .portrait: return "Portrait"
            case .portraitUpsideDown: return "Upside-down portrait"
            case .landscapeLeft: return "Landscape left"
            case .landscapeRight: return "Landscape right"
            case .unknown: return "Unknown"
        }
    }

    private func displayInterfaceOrientation(_ orientation: MMTToolForDeviceWindowInterfaceOrientation) {
        let direction = title(for: orientation)
        let rotationCount = primaryEvents["Rotations", default: 0]
        rotationLabel.text = direction
        rotationCountLabel.text = rotationCount == 1 ? "1 rotation" : "\(rotationCount) rotations"
        rotationSummary.accessibilityLabel = "Rotation: \(direction)\nRotations: \(rotationCount)"
    }

    func observeWindowSize(window: UIWindow) {
        monitoredWindow = window
        let sizeText = dimensions(window.bounds.size)
        windowSizeLabel.text = sizeText
        resizePhaseLabel.text = "Monitoring window size"
        primaryResizeLabel.text = "Window: \(sizeText)\nResize: Ready"
        updatePrimarySummary()
        createObserver()
    }

    private func createObserver() {
        guard let window = monitoredWindow else { return }
        observerEvents = [:]
        observerStatusLabel.text = "Ready"
        for label in [observerRotationLabel, observerHingeLabel] {
            label.text = nil
            label.isHidden = true
        }
        let observer = MMTToolForDeviceExampleWindowObserver { [weak self] event in
            self?.displayWindowEvent(event, from: .secondaryObserver)
        }
        windowObserver = observer
        MMTToolForDevice.addDelegate(observer, window: window)
        observerIsRegistered = true
        updateObserverSummary()
        toggleObserverButton.isEnabled = true
        toggleObserverButton.setTitle("Remove observer", for: .normal)
        releaseObserverButton.setTitle("Release observer", for: .normal)
    }

    @objc private func toggleObserver() {
        guard let window = monitoredWindow, let observer = windowObserver else { return }
        if observerIsRegistered {
            MMTToolForDevice.removeDelegate(observer, window: window)
        } else {
            MMTToolForDevice.addDelegate(observer, window: window)
        }
        observerIsRegistered.toggle()
        toggleObserverButton.setTitle(observerIsRegistered ? "Remove observer" : "Add observer", for: .normal)
    }

    @objc private func releaseOrCreateObserver() {
        guard windowObserver != nil else {
            createObserver()
            return
        }
        weak var releasedObserver = windowObserver
        // Deliberately omit removeDelegate: the monitor must not retain this object.
        windowObserver = nil
        observerIsRegistered = false
        let didRelease = releasedObserver == nil
        observerStatusLabel.text = didRelease ? "Released" : "Still retained"
        updateObserverSummary(heading: "Delegate 2 released: \(didRelease ? "Yes" : "No")")
        toggleObserverButton.isEnabled = false
        releaseObserverButton.setTitle("Create observer", for: .normal)
    }

    private func updatePrimarySummary() {
        primaryCountsLabel.text = eventCounts(primaryEvents, separator: " \u{00B7} ")
        primarySummary.accessibilityLabel = ["Delegate 1: Scene delegate", primaryResizeLabel.text, eventCounts(primaryEvents)]
            .compactMap { $0 }.joined(separator: "\n")
    }

    private func updateObserverSummary(heading: String = "Delegate 2: Secondary observer") {
        observerCountsLabel.text = eventCounts(observerEvents, separator: " \u{00B7} ")
        observerSummary.accessibilityLabel = [
            heading, observerStatusLabel.text, observerRotationLabel.text, observerHingeLabel.text, eventCounts(observerEvents),
        ].compactMap { $0 }.joined(separator: "\n")
    }

    private func eventCounts(_ counts: [String: Int], separator: String = ", ") -> String {
        let resizeCounts = ["Began", "Resizing", "Ended", "Cancelled"]
            .map { "\($0): \(counts[$0, default: 0])" }
            .joined(separator: separator)
        return "\(resizeCounts)\nRotations: \(counts["Rotations", default: 0])\(separator)Hinge changes: \(counts["Hinge changes", default: 0])"
    }
}

@MainActor
private final class MMTToolForDeviceExampleWindowObserver: MMTToolForDeviceWindowSizeMonitorDelegate {
    private let onEvent: (MMTToolForDeviceViewController.WindowEvent) -> Void

    init(onEvent: @escaping (MMTToolForDeviceViewController.WindowEvent) -> Void) {
        self.onEvent = onEvent
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        onEvent(.resize(phase: "Began", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        onEvent(.resize(phase: "Resizing", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        onEvent(.resize(phase: "Ended", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        onEvent(.resize(phase: "Cancelled", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, screenSize: CGSize, hingeStatus: MMTToolForDeviceHingeStatus) {
        onEvent(.rotation(from: from, to: to, size: size, hingeStatus: hingeStatus))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didChangeHingeFrom from: MMTToolForDeviceHingeStatus, to: MMTToolForDeviceHingeStatus, size: CGSize, screenSize: CGSize, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        onEvent(.hinge(from: from, to: to, size: size, rotate: rotate))
    }
}
