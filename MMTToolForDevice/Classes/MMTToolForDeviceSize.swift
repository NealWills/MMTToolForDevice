//
//  MMTToolForDeviceSize.swift
//  Device
//
//  Created by Lucas Ortis on 30/10/2015.
//  Copyright © 2015 Ekhoo. All rights reserved.
//

public enum MMTToolForDeviceSize: Int, Comparable {
    case unknownSize = 0
    #if os(iOS)
    /// iPhone 2G, 3G, 3GS, 4, 4S, iPod Touch 4th gen.
    case screen3_5Inch
    /// iPhone 5, 5S, 5C, SE (1st gen), iPod Touch 5th-7th gen.
    case screen4Inch
    /// iPhone 6, 6S, 7, 8, SE (2nd/3rd gen).
    case screen4_7Inch
    /// iPhone 12 mini, iPhone Duo (5.4-inch outer display).
    case screen5_4Inch
    /// iPhone 6 Plus, 6S Plus, 7 Plus, 8 Plus.
    case screen5_5Inch
    /// iPhone X, XS, 11 Pro.
    case screen5_8Inch
    /// iPhone XR, 11, 12, 12 Pro, 13, 13 Pro, 14, 16e, 17e.
    case screen6_1Inch
    /// iPhone 14 Pro, 15, 15 Pro, 16.
    case screen6_1Inch_2
    /// iPhone 16 Pro, 17, 17 Pro, 18 Pro.
    case screen6_3Inch
    /// iPhone XS Max, 11 Pro Max.
    case screen6_5Inch
    /// iPhone 12 Pro Max, 13 Pro Max, 14 Plus, 15 Plus.
    case screen6_7Inch
    /// iPhone 14 Pro Max, 15 Pro Max, 16 Plus.
    case screen6_7Inch_2
    /// iPhone 16 Pro Max, 17 Pro Max, 18 Pro Max.
    case screen6_9Inch
    /// iPhone Duo (7.6-inch inner display).
    case screen7_6Inch
    /// iPad mini (6th gen), iPad mini (A17 Pro).
    case screen8_3Inch
    /// iPad mini (1st-5th gen).
    case screen7_9Inch
    /// iPad (1st-6th gen), iPad Air (1st-2nd gen), iPad Pro (9.7-inch).
    case screen9_7Inch
    /// iPad (7th-9th gen).
    case screen10_2Inch
    /// iPad Pro (10.5-inch).
    case screen10_5Inch
    /// iPad Air (4th-5th gen), iPad (10th gen), iPad Air 11-inch (M2/M3/M4), iPad (A16).
    case screen10_9Inch
    /// iPad Pro (11-inch, all generations).
    case screen11Inch
    /// iPad Pro (12.9-inch, all generations).
    case screen12_9Inch
    /// iPad Pro (13-inch, M4/M5).
    case screen13Inch
    #elseif os(OSX)
    case screen11Inch
    case screen12Inch
    case screen13Inch
    case screen15Inch
    case screen16Inch
    case screen17Inch
    case screen20Inch
    case screen21_5Inch
    case screen24Inch
    case screen27Inch
    #endif
}

public func <(lhs: MMTToolForDeviceSize, rhs: MMTToolForDeviceSize) -> Bool {
    return lhs.rawValue < rhs.rawValue
}

public func ==(lhs: MMTToolForDeviceSize, rhs: MMTToolForDeviceSize) -> Bool {
    return lhs.rawValue == rhs.rawValue
}
