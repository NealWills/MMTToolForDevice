//
//  MMTToolForDeviceAppDelegate.swift
//  MMTToolForDevice
//
//  Created by Donghn on 03/14/2025.
//  Copyright (c) 2025 Donghn. All rights reserved.
//

import MMTToolForDevice
import UIKit

@UIApplicationMain
class MMTToolForDeviceAppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {}

    func applicationDidEnterBackground(_ application: UIApplication) {}

    func applicationWillEnterForeground(_ application: UIApplication) {}

    func applicationDidBecomeActive(_ application: UIApplication) {}

    func applicationWillTerminate(_ application: UIApplication) {}
}

class MMTToolForDeviceSceneDelegate: UIResponder, UIWindowSceneDelegate, MMTToolForDeviceWindowSizeMonitorDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene,
              let window = window,
              let controller = window.rootViewController as? MMTToolForDeviceViewController
        else {
            NSLog("MMTToolForDevice_Example: Could not find the Main storyboard's view controller.")
            return
        }

        MMTToolForDevice.addDelegate(self, window: window)
        let model = MMTToolForDevice.configDevice(windowScene: windowScene, window: window)
        controller.displayDeviceInfo(model)
        controller.observeWindowSize(window: window)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        guard let window = window else { return }
        MMTToolForDevice.removeDelegate(self, window: window)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        guard let window = window else { return }
        MMTToolForDevice.addDelegate(self, window: window)
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Began", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Resizing", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Ended", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Cancelled", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, screenSize: CGSize, hingeStatus: MMTToolForDeviceHingeStatus) {
        display(.rotation(from: from, to: to, size: size, hingeStatus: hingeStatus))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didChangeHingeFrom from: MMTToolForDeviceHingeStatus, to: MMTToolForDeviceHingeStatus, size: CGSize, screenSize: CGSize, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.hinge(from: from, to: to, size: size, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didObserveInitialHingeStatus status: MMTToolForDeviceHingeStatus) {
        (window?.rootViewController as? MMTToolForDeviceViewController)?.displayInitialHingeStatus(status)
    }

    func screenDidChangeBrightness(_ brightness: CGFloat) {
        refreshScreenInfo()
    }

    func screenDidChangeMode(bounds: CGRect, scale: CGFloat) {
        refreshScreenInfo()
    }

    func screenDidChangeCaptured(_ isCaptured: Bool) {
        refreshScreenInfo()
    }

    func screenDidChangeReferenceDisplayModeStatus(_ status: MMTToolForDeviceReferenceDisplayModeStatus) {
        refreshScreenInfo()
    }

    private func refreshScreenInfo() {
        (window?.rootViewController as? MMTToolForDeviceViewController)?.refreshScreenValues()
    }

    private func display(_ event: MMTToolForDeviceViewController.WindowEvent) {
        (window?.rootViewController as? MMTToolForDeviceViewController)?.displayWindowEvent(event, from: .sceneDelegate)
    }
}
