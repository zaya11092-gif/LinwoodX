//
//  LinwoodCore.swift
//  LinwoodX
//
//  iOS 27 "Siri AI (Beta)" (Linwood/Campo) eligibility pipeline.
//  Gate model reverse-engineered from iOS 24A437 (Project Linwood) and
//  verified on iOS 27.2.1 (24B156) firmware: eligibilityd domains
//  AMERICIUM(96) / GREYMATTER(122) / SIRI_MODE(155) / FOUNDATION_MODELS(130) /
//  SIRI_WITH_APP_INTENTS(128) / SIRI_MODE_NEEDS_CONSENT(158).
//
//  SPDX-License-Identifier: GPL-3.0-only
//  Built on GestaltX (GPL-3.0, huamidev) + YumEdit (H4CNPE) + project-linwood findings.
//

import Foundation

enum LinwoodDomain {
    static let americium: UInt64 = 96           // SiriModePolicy AND HAS_LINWOOD
    static let greymatter: UInt64 = 122         // Apple Intelligence base
    static let siriMode: UInt64 = 155           // SiriModePolicy
    static let siriWithAppIntents: UInt64 = 128
    static let foundationModels: UInt64 = 130
    static let siriModeNeedsConsent: UInt64 = 158

    static let linwoodAvailabilityContextKey = "OS_ELIGIBILITY_CONTEXT_LINWOOD_AVAILABILITY"
    static let linwoodAvailabilityValue: UInt64 = 2
}

enum LinwoodGestaltKeys {
    static let aiCapability = "A62OafQ85EJAiiqKn4agtg"      // generative-model-systems
    static let siriMode = "a3n5T9sFtlyQ74NEp9ESxg"          // SiriMode (input 26)
    static let siriOnDevice = "K/R1GfGfCkXvEhaPS2Vrng"
    static let regionCode = "h63QSdBCiT/z0WU6rdQv6Q"
    static let regionInfo = "zHeENZu+wbg7PUprwNwBWg"
    static let legacyRegionInfo = "yK+xavymRGZ3xWc1tb8XDg"
    static let productType = "h9jDsbgj7xIVeIQ8S3/X3Q"
    static let supportedDeviceFamilies = "9MZ5AdH43csAUajl/dU+IQ"
}

/// MARK: - Eligibility override archive (eligibility_overrides.data)

@objc(EligibilityOverrideData)
final class EligibilityOverrideData: NSObject, NSSecureCoding {
    static var supportsSecureCoding: Bool { true }
    let answer: NSNumber
    let context: [String: Any]?

    init(answer: Int64, context: [String: Any]? = nil) {
        self.answer = NSNumber(value: answer)
        self.context = context
    }

    required init?(coder: NSCoder) {
        guard let answer = coder.decodeObject(of: NSNumber.self, forKey: "answer") else { return nil }
        self.answer = answer
        self.context = coder.decodeObject(of: [NSDictionary.self, NSString.self, NSNumber.self],
                                         forKey: "context") as? [String: Any]
    }

    func encode(with coder: NSCoder) {
        coder.encode(answer, forKey: "answer")
        if let context = context { coder.encode(context as NSDictionary, forKey: "context") }
    }
}

@objc(EligibilityOverride)
final class EligibilityOverride: NSObject, NSSecureCoding {
    static var supportsSecureCoding: Bool { true }
    let overrideMap: NSDictionary

    init(map: [NSNumber: EligibilityOverrideData]) {
        self.overrideMap = map as NSDictionary
    }

    required init?(coder: NSCoder) {
        guard let map = coder.decodeObject(of: [NSDictionary.self, NSNumber.self, EligibilityOverrideData.self],
                                           forKey: "overrideMap") as? NSDictionary else { return nil }
        self.overrideMap = map
    }

    func encode(with coder: NSCoder) { coder.encode(overrideMap, forKey: "overrideMap") }
}

enum LinwoodOverrideProfile: String, CaseIterable, Identifiable {
    case enable          // {155:4, 96:4+LinwoodCtx} — flips AMERICIUM/SIRI_MODE
    case enableGM        // adds {122:4} — clears "gm: language mismatch" onboarding blocker
    case reset           // empty map = factory reset of overrides (revert)

    var id: String { rawValue }

    func archiveData() throws -> Data {
        let linwoodCtx = [LinwoodDomain.linwoodAvailabilityContextKey: NSNumber(value: LinwoodDomain.linwoodAvailabilityValue)]
        var map: [NSNumber: EligibilityOverrideData] = [:]
        switch self {
        case .enable:
            map[NSNumber(value: LinwoodDomain.siriMode)] = EligibilityOverrideData(answer: 4)
            map[NSNumber(value: LinwoodDomain.americium)] = EligibilityOverrideData(answer: 4, context: linwoodCtx)
        case .enableGM:
            map[NSNumber(value: LinwoodDomain.greymatter)] = EligibilityOverrideData(answer: 4)
            map[NSNumber(value: LinwoodDomain.siriMode)] = EligibilityOverrideData(answer: 4)
            map[NSNumber(value: LinwoodDomain.americium)] = EligibilityOverrideData(answer: 4, context: linwoodCtx)
        case .reset:
            map = [:]
        }
        let root = EligibilityOverride(map: map)
        let data = try NSKeyedArchiver.archivedData(withRootObject: root, requiringSecureCoding: true)
        guard data.starts(with: Data("bplist00".utf8)) else {
            throw LinwoodError.archiveFormat("expected binary keyed archive")
        }
        return data
    }
}

/// MARK: - Vault plists (what libsystem_eligibility actually reads)

enum LinwoodVault {
    static func eligibilitydVault() -> [String: Any] {
        // GREYMATTER lives in /private/var/db/eligibilityd/eligibility.plist
        [domainKey("GREYMATTER"): forcedEntry()]
    }

    static func osEligibilityVault() -> [String: Any] {
        // AMERICIUM + SIRI_MODE (+ optional aux domains) in /private/var/db/os_eligibility/eligibility.plist
        var out: [String: Any] = [
            domainKey("AMERICIUM"): forcedEntry(),
            domainKey("SIRI_MODE"): forcedEntry(),
        ]
        out[domainKey("FOUNDATION_MODELS")] = forcedEntry()
        out[domainKey("SIRI_WITH_APP_INTENTS")] = forcedEntry()
        return out
    }

    static func domainKey(_ name: String) -> String { "OS_ELIGIBILITY_DOMAIN_\(name)" }

    static func forcedEntry() -> [String: Any] {
        let passed = 3 // OS_ELIGIBILITY_INPUT_STATUS_PASSED
        var status: [String: Int] = [:]
        for input in ["COUNTRY_BILLING", "COUNTRY_LOCATION", "SIRI_LANGUAGE",
                      "DEVICE_SIRI_MODE", "HAS_LINWOOD", "GENERATIVE_MODEL_SYSTEM"] {
            status["OS_ELIGIBILITY_INPUT_\(input)"] = passed
        }
        return [
            "os_eligibility_answer_source_t": 1, // forced
            "os_eligibility_answer_t": 4,        // eligible
            "status": status,
        ]
    }

    static func writePlist(_ doc: [String: Any], to url: URL) throws {
        let data = try PropertyListSerialization.data(fromPropertyList: doc, format: .binary, options: 0)
        try data.write(to: url, options: .atomic)
    }
}

/// MARK: - Forced input overrides (eligibility_input_overrides.plist, iOS 27+)

enum LinwoodInputOverrides {
    static func document(siriLanguage: String = "en-US") -> [String: Any] {
        [
            "OS_ELIGIBILITY_INPUT_DEVICE_SIRI_MODE": 2,
            "OS_ELIGIBILITY_INPUT_HAS_LINWOOD": 2,
            "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": siriLanguage,
            "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": String(siriLanguage.split(separator: "-").first ?? "en"),
            "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": "US",
            "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": "US",
            "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": "LL/A",
            "OS_ELIGIBILITY_INPUT_GENERATIVE_MODEL_SYSTEM": 1,
            "OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE": 0,
            "OS_ELIGIBILITY_INPUT_SHARED_IPAD": 0,
            "OS_ELIGIBILITY_INPUT_CHINA_CELLULAR": 0,
            "OS_ELIGIBILITY_INPUT_DEVICE_CLASS": 1,
        ]
    }
}

/// MARK: - MobileGestalt patch profile (gestalt layer)

enum LinwoodGestaltProfile {
    static func full(region: (code: String, info: String)) -> [String: Any] {
        [
            LinwoodGestaltKeys.aiCapability: 1,
            LinwoodGestaltKeys.siriMode: 2,
            LinwoodGestaltKeys.regionCode: region.code,
            LinwoodGestaltKeys.regionInfo: region.info,
            LinwoodGestaltKeys.legacyRegionInfo: region.info,
            LinwoodGestaltKeys.supportedDeviceFamilies: [1],
        ]
    }

    /// Temporary hardware-spoof profile used while the FM model assets download.
    static func stage(region: (code: String, info: String), spoofProductType: String = "iPhone16,1") -> [String: Any] {
        var patch = full(region: region)
        patch[LinwoodGestaltKeys.productType] = spoofProductType
        return patch
    }

    /// Revert profile: remove the staged spoof, KEEP the generative flag (models persist).
    static func revertStagedSpoof() -> [String: Any?] {
        [LinwoodGestaltKeys.productType: nil]
    }
}

/// MARK: - Assistant user setting (capability bit 0x20)

enum LinwoodUserSetting {
    static let domain = "com.apple.assistant.backedup"
    static func preferences() -> [String: Any] {
        [
            "appleIntelligenceFallbackEnabled": false,      // => _AFIsLinwoodUserSettingOn == true
            "appleIntelligenceFallbackExplicitlySet": true,
        ]
    }
}

enum LinwoodError: LocalizedError {
    case archiveFormat(String)
    case deliveryUnsupported(String)
    var errorDescription: String? {
        switch self {
        case .archiveFormat(let m): return "Override archive format error: \(m)"
        case .deliveryUnsupported(let m): return m
        }
    }
}
