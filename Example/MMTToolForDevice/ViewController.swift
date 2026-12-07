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

        let stack = UIStackView(arrangedSubviews: [titleLabel, detailsLabel])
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

    func displayDeviceInfo(_ model: MMTToolForDeviceModel) {
        let screenSize: String
        if let width = model.screenWidth, let height = model.screenHeight {
            let number = FloatingPointFormatStyle<Double>.number.grouping(.never)
            screenSize = "\(number.format(Double(width))) x \(number.format(Double(height))) pt"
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
}

