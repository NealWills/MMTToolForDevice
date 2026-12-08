//
//  MMTToolForDeviceVersion.swift
//  Device
//
//  Created by Lucas Ortis on 30/10/2015.
//  Copyright © 2015 Ekhoo. All rights reserved.
//

public enum MMTToolForDeviceVersion: String {
    /*** iPhone ***/
    case iPhone2G
    case iPhone3G
    case iPhone3GS
    case iPhone4
    case iPhone4S
    case iPhone5
    case iPhone5C
    case iPhone5S
    case iPhone6
    case iPhone6Plus
    case iPhone6S
    case iPhone6SPlus
    case iPhoneSE
    case iPhone7
    case iPhone7Plus
    case iPhone8
    case iPhone8Plus
    case iPhoneX
    case iPhoneXS
    case iPhoneXS_Max
    case iPhoneXR
    case iPhone11
    case iPhone11Pro
    case iPhone11Pro_Max
    case iPhoneSE2
    case iPhone12Mini
    case iPhone12
    case iPhone12Pro
    case iPhone12Pro_Max
    case iPhone13Mini
    case iPhone13
    case iPhone13Pro
    case iPhone13Pro_Max
    case iPhoneSE3
    case iPhone14
    case iPhone14Plus
    case iPhone14Pro
    case iPhone14Pro_Max
    case iPhone15
    case iPhone15Plus
    case iPhone15Pro
    case iPhone15Pro_Max
    case iPhone16
    case iPhone16Plus
    case iPhone16Pro
    case iPhone16Pro_Max
    case iPhone16E
    case iPhone17Pro
    case iPhone17Pro_Max
    case iPhone17
    case iPhoneAir
    case iPhone17E
    case iPhone18Pro
    case iPhone18Pro_Max
    case iPhoneDuo

    /*** iPad ***/
    case iPad1
    case iPad2
    case iPad3
    case iPad4
    case iPad5
    case iPad6
    case iPad7
    case iPad8
    case iPad9
    case iPad10
    case iPad_A16
    case iPadAir
    case iPadAir2
    case iPadAir3
    case iPadAir4
    case iPadAir5
    case iPadMini
    case iPadMini2
    case iPadMini3
    case iPadMini4
    case iPadMini5
    case iPadMini6
    case iPadMiniA17Pro
    case iPadAirM2_11Inch
    case iPadAirM2_13Inch
    case iPadAirM3_11Inch
    case iPadAirM3_13Inch
    case iPadAirM4_11Inch
    case iPadAirM4_13Inch

    /*** iPadPro ***/
    case iPadPro9_7Inch
    case iPadPro12_9Inch
    case iPadPro10_5Inch
    case iPadPro12_9Inch2
    case iPadPro11_0Inch
    case iPadPro12_9Inch3
    case iPadPro11_0Inch2
    case iPadPro11_0Inch3
    case iPadPro11_0Inch4
    case iPadPro12_9Inch4
    case iPadPro12_9Inch5
    case iPadPro12_9Inch6
    case iPadProM4_11Inch
    case iPadProM4_13Inch
    case iPadProM5_11Inch
    case iPadProM5_13Inch

    /*** iPod ***/
    case iPodTouch1Gen
    case iPodTouch2Gen
    case iPodTouch3Gen
    case iPodTouch4Gen
    case iPodTouch5Gen
    case iPodTouch6Gen
    case iPodTouch7Gen

    // MARK: Simulator
    case simulator

    // MARK: Simulator - iPhone
    case simulatorIphone4_0Inch
    case simulatorIphone4_7Inch
    case simulatorIphone5_5Inch
    case simulatorIphone5_8Inch
    case simulatorIphone6_1Inch
    case simulatorIphone6_3Inch
    case simulatorIphone6_5Inch
    case simulatorIphone6_7Inch
    case simulatorIphone6_9Inch
    case simulatorIphoneDuo

    // MARK: Simulator - iPad
    case simulatorIpad7_9Inch
    case simulatorIpad8_3Inch
    case simulatorIpad9_7Inch
    case simulatorIpad10_2Inch
    case simulatorIpad10_5Inch
    case simulatorIpad10_9Inch
    case simulatorIpad11Inch
    case simulatorIpad12_9Inch
    case simulatorIpad13Inch

    #if os(macOS)
    /*** Mac ***/
    case macBook12Inch2015
    case macBook12Inch2016
    case macBook12Inch2017
    case macBookAirIntel2020
    case macBookAirM1
    case macBookAir13InchM2
    case macBookAir15InchM2
    case macBookAir13InchM3
    case macBookAir15InchM3
    case macBookAir13InchM4
    case macBookAir15InchM4
    case macBookAir13InchM5
    case macBookAir15InchM5
    case macBookPro13InchM1
    case macBookPro14InchM1ProOrMax
    case macBookPro16InchM1ProOrMax
    case macBookPro13InchM2
    case macBookPro14InchM2ProOrMax
    case macBookPro16InchM2ProOrMax
    case macBookPro14InchM3
    case macBookPro14InchM3ProOrMax
    case macBookPro16InchM3ProOrMax
    case macBookPro14InchM4
    case macBookPro14InchM4ProOrMax
    case macBookPro16InchM4ProOrMax
    case macBookPro14InchM5
    case macBookPro14InchM5ProOrMax
    case macBookPro16InchM5ProOrMax
    case macBookPro14InchProLEDM5ProOrMax
    case macBookPro16InchProLEDM5ProOrMax
    case macBookPro14InchM6
    case iMac24InchM1
    case iMac24InchM3
    case iMac24InchM4
    case iMac24InchM6
    case macMini2018
    case macMiniM1
    case macMiniM2
    case macMiniM2Pro
    case macMiniM4OrM4Pro
    case macMiniM5Pro
    case macMiniM6
    case macStudioM1Max
    case macStudioM1Ultra
    case macStudioM2Max
    case macStudioM2Ultra
    case macStudioM3Ultra
    case macStudioM4Max
    case macStudioM5Max
    case macStudioM5Ultra
    case macPro2019
    case macPro2023
    #endif

    /*** unknown ***/
    case unknown
}
