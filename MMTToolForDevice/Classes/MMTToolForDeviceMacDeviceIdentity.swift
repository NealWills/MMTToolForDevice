#if os(macOS)
import Darwin
import Foundation

enum MMTToolForDeviceMacDeviceIdentity {
    static func current() -> (type: MMTToolForDeviceType, version: MMTToolForDeviceVersion) {
        resolve(modelIdentifier())
    }

    private static func modelIdentifier() -> String? {
        var size = 0
        guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 1 else {
            NSLog("MMTToolForDevice: Unable to read hw.model size.")
            return nil
        }

        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &buffer, &size, nil, 0) == 0,
            size > 1, size <= buffer.count, buffer[size - 1] == 0,
            let identifier = String(validatingUTF8: buffer)
        else {
            NSLog("MMTToolForDevice: Unable to read a valid hw.model identifier.")
            return nil
        }
        return identifier
    }

    // Model identifiers: https://support.apple.com/en-us/102767
    private static func resolve(_ identifier: String?) -> (type: MMTToolForDeviceType, version: MMTToolForDeviceVersion) {
        guard let identifier = identifier else { return (.unknown, .unknown) }

        switch identifier {
        case "MacBook8,1": return (.macBook, .macBook12Inch2015)
        case "MacBook9,1": return (.macBook, .macBook12Inch2016)
        case "MacBook10,1": return (.macBook, .macBook12Inch2017)
        case "MacBookAir9,1": return (.macBookAir, .macBookAirIntel2020)
        case "MacBookAir10,1": return (.macBookAir, .macBookAirM1)
        case "Mac14,2": return (.macBookAir, .macBookAir13InchM2)
        case "Mac14,15": return (.macBookAir, .macBookAir15InchM2)
        case "Mac15,12": return (.macBookAir, .macBookAir13InchM3)
        case "Mac15,13": return (.macBookAir, .macBookAir15InchM3)
        case "Mac16,12": return (.macBookAir, .macBookAir13InchM4)
        case "Mac16,13": return (.macBookAir, .macBookAir15InchM4)
        case "Mac17,3": return (.macBookAir, .macBookAir13InchM5)
        case "Mac17,4": return (.macBookAir, .macBookAir15InchM5)
        case "MacBookPro17,1": return (.macBookPro, .macBookPro13InchM1)
        case "MacBookPro18,3", "MacBookPro18,4":
            return (.macBookPro, .macBookPro14InchM1ProOrMax)
        case "MacBookPro18,1", "MacBookPro18,2":
            return (.macBookPro, .macBookPro16InchM1ProOrMax)
        case "Mac14,7": return (.macBookPro, .macBookPro13InchM2)
        case "Mac14,5", "Mac14,9": return (.macBookPro, .macBookPro14InchM2ProOrMax)
        case "Mac14,6", "Mac14,10": return (.macBookPro, .macBookPro16InchM2ProOrMax)
        case "Mac15,3": return (.macBookPro, .macBookPro14InchM3)
        case "Mac15,6", "Mac15,8", "Mac15,10": return (.macBookPro, .macBookPro14InchM3ProOrMax)
        case "Mac15,7", "Mac15,9", "Mac15,11": return (.macBookPro, .macBookPro16InchM3ProOrMax)
        case "Mac16,1": return (.macBookPro, .macBookPro14InchM4)
        case "Mac16,6", "Mac16,8": return (.macBookPro, .macBookPro14InchM4ProOrMax)
        case "Mac16,5", "Mac16,7": return (.macBookPro, .macBookPro16InchM4ProOrMax)
        case "Mac17,2": return (.macBookPro, .macBookPro14InchM5)
        case "Mac17,7", "Mac17,9": return (.macBookPro, .macBookPro14InchM5ProOrMax)
        case "Mac17,6", "Mac17,8": return (.macBookPro, .macBookPro16InchM5ProOrMax)
        case "Mac17,11", "Mac17,13": return (.macBookPro, .macBookPro14InchProLEDM5ProOrMax)
        case "Mac17,10", "Mac17,12": return (.macBookPro, .macBookPro16InchProLEDM5ProOrMax)
        case "Mac18,1": return (.macBookPro, .macBookPro14InchM6)
        case "iMac21,1", "iMac21,2": return (.iMac, .iMac24InchM1)
        case "Mac15,4", "Mac15,5": return (.iMac, .iMac24InchM3)
        case "Mac16,2", "Mac16,3": return (.iMac, .iMac24InchM4)
        case "Mac18,3", "Mac18,4": return (.iMac, .iMac24InchM6)
        case "Macmini8,1": return (.macMini, .macMini2018)
        case "Macmini9,1": return (.macMini, .macMiniM1)
        case "Mac14,3": return (.macMini, .macMiniM2)
        case "Mac14,12": return (.macMini, .macMiniM2Pro)
        case "Mac16,10", "Mac16,11": return (.macMini, .macMiniM4OrM4Pro)
        case "Mac17,16": return (.macMini, .macMiniM5Pro)
        case "Mac18,5": return (.macMini, .macMiniM6)
        case "Mac13,1": return (.macStudio, .macStudioM1Max)
        case "Mac13,2": return (.macStudio, .macStudioM1Ultra)
        case "Mac14,13": return (.macStudio, .macStudioM2Max)
        case "Mac14,14": return (.macStudio, .macStudioM2Ultra)
        case "Mac15,14": return (.macStudio, .macStudioM3Ultra)
        case "Mac16,9": return (.macStudio, .macStudioM4Max)
        case "Mac17,14": return (.macStudio, .macStudioM5Max)
        case "Mac17,15": return (.macStudio, .macStudioM5Ultra)
        case "MacPro7,1": return (.macPro, .macPro2019)
        case "Mac14,8": return (.macPro, .macPro2023)
        default:
            switch identifier.prefix(while: { !$0.isNumber }) {
            case "iMac", "iMacPro": return (.iMac, .unknown)
            case "Macmini": return (.macMini, .unknown)
            case "MacPro": return (.macPro, .unknown)
            case "MacBook": return (.macBook, .unknown)
            case "MacBookAir": return (.macBookAir, .unknown)
            case "MacBookPro": return (.macBookPro, .unknown)
            case "Xserve": return (.xserve, .unknown)
            default: return (.unknown, .unknown)
            }
        }
    }
}
#endif
