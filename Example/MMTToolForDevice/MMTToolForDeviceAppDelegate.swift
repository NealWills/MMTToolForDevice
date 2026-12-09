//
//  MMTToolForDeviceAppDelegate.swift
//  MMTToolForDevice
//
//  Created by Donghn on 03/14/2025.
//  Copyright (c) 2025 Donghn. All rights reserved.
//

import UIKit
import MMTToolForDevice

@UIApplicationMain
class MMTToolForDeviceAppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and throttle down OpenGL ES frame rates. Games should use this method to pause the game.
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        // Called as part of the transition from the background to the inactive state; here you can undo many of the changes made on entering the background.
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Restart any tasks that were paused (or not yet started) while the application was inactive. If the application was previously in the background, optionally refresh the user interface.
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
    }


}

class MMTToolForDeviceSceneDelegate: UIResponder, UIWindowSceneDelegate, MMTToolForDeviceWindowSizeMonitorDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene,
              let window = window,
              let controller = window.rootViewController as? MMTToolForDeviceViewController else {
            NSLog("MMTToolForDevice_Example: Could not find the Main storyboard's view controller.")
            return
        }

        let model = MMTToolForDevice.configDevice(windowScene: windowScene, window: window)
        controller.displayDeviceInfo(model)
        MMTToolForDevice.addDelegate(self, window: window)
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

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Began", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Resizing", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Ended", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.resize(phase: "Cancelled", size: size, deviceType: deviceType, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation, to: MMTToolForDeviceWindowInterfaceOrientation, size: CGSize, hingeStatus: MMTToolForDeviceHingeStatus) {
        display(.rotation(from: from, to: to, size: size, hingeStatus: hingeStatus))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didChangeHingeFrom from: MMTToolForDeviceHingeStatus, to: MMTToolForDeviceHingeStatus, size: CGSize, rotate: MMTToolForDeviceWindowInterfaceOrientation) {
        display(.hinge(from: from, to: to, size: size, rotate: rotate))
    }

    func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didObserveInitialHingeStatus status: MMTToolForDeviceHingeStatus) {
        (window?.rootViewController as? MMTToolForDeviceViewController)?.displayInitialHingeStatus(status)
    }

    private func display(_ event: MMTToolForDeviceViewController.WindowEvent) {
        (window?.rootViewController as? MMTToolForDeviceViewController)?.displayWindowEvent(event, from: .sceneDelegate)
    }
}
