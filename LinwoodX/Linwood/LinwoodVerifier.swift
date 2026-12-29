//
//  LinwoodVerifier.swift
//  LinwoodX
//
//  Read-only verification of the Siri AI gate stack:
//   - MobileGestalt answers via MGCopyAnswer (obfuscated + plain keys)
//   - eligibilityd domain answers via os_eligibility_get_domain_answer
//     (libsystem_eligibility; callable by any process — see project-linwood's SiriModeProbe)
//   - capability-mask diagnostics from the assistantd log stream are surfaced
//     through the app console (DeviceConsole).
//
//  SPDX-License-Identifier: GPL-3.0-only
//

import Foundation
import Darwin
import os

struct LinwoodDomainStatus: Identifiable {
    let id: UInt64
    let name: String
    let answer: Int64
    let source: Int64
    var answerName: String {
        switch answer {
        case 2: return "NOT_ELIGIBLE"
        case 4: return "ELIGIBLE"
        default: return "answer(\(answer))"
        }
    }
    var sourceName: String {
        switch source {
        case 1: return "forced"
        case 2: return "computed"
        default: return "source(\(source))"
        }
    }
    var eligible: Bool { answer == 4 }
}

struct LinwoodStatusReport {
    var gestalt: [(String, String)] = []
    var domains: [LinwoodDomainStatus] = []
    var siriModeGestalt: Int64 = -1
    var generativeFlag: Bool = false
    var allEligible: Bool { !domains.isEmpty && domains.allSatisfy { $0.eligible } }
}

enum LinwoodVerifier {
    // MARK: MGCopyAnswer
    @discardableResult
    static func mgCopyAnswer(_ key: String) -> CFTypeRef? {
        guard let handle = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY),
              let sym = dlsym(handle, "MGCopyAnswer") else { return nil }
        typealias Fn = @convention(c) (CFStringRef, CFTypeRef?) -> CFTypeRef?
        let fn = unsafeBitCast(sym, to: Fn.self)
        return fn(key as CFStringRef, nil)
    }

    static func mgBool(_ key: String) -> Bool? {
        guard let v = mgCopyAnswer(key) else { return nil }
        if let n = v as? NSNumber { return n.boolValue }
        if let b = v as? Bool { return b }
        return nil
    }

    static func mgDescription(_ key: String) -> String {
        guard let v = mgCopyAnswer(key) else { return "<no answer>" }
        let desc = CFCopyDescription(v)
        let s = desc.takeRetainedValue() as NSString
        return s as String
    }

    // MARK: eligibility domains
    static func domainStatus(_ domain: UInt64, name: String) -> LinwoodDomainStatus? {
        guard let handle = dlopen("/usr/lib/system/libsystem_eligibility.dylib", RTLD_LAZY),
              let sym = dlsym(handle, "os_eligibility_get_domain_answer") else { return nil }
        typealias Fn = @convention(c) (UInt64, UnsafeMutablePointer<Int64>?, UnsafeMutablePointer<Int64>?, UnsafeMutablePointer<xpc_object_t?>?, UnsafeMutablePointer<xpc_object_t?>?) -> Int32
        let fn = unsafeBitCast(sym, to: Fn.self)
        var answer: Int64 = -1
        var source: Int64 = -1
        var status: xpc_object_t?
        var context: xpc_object_t?
        let rc = fn(domain, &answer, &source, &status, &context)
        guard rc == 0 else { return LinwoodDomainStatus(id: domain, name: name, answer: -1, source: -1) }
        return LinwoodDomainStatus(id: domain, name: name, answer: answer, source: source)
    }

    static func fullReport() -> LinwoodStatusReport {
        var report = LinwoodStatusReport()
        report.gestalt = [
            ("SiriMode", mgDescription(LinwoodGestaltKeys.siriMode)),
            ("generative-model-systems", mgDescription(LinwoodGestaltKeys.aiCapability)),
            ("RegionCode", mgDescription(LinwoodGestaltKeys.regionCode)),
            ("RegionInfo", mgDescription(LinwoodGestaltKeys.regionInfo)),
            ("ProductType", mgDescription(LinwoodGestaltKeys.productType)),
            ("OnDeviceSiriCapability", mgDescription(LinwoodGestaltKeys.siriOnDevice)),
        ]
        report.siriModeGestalt = (mgCopyAnswer(LinwoodGestaltKeys.siriMode) as? NSNumber)?.int64Value ?? -1
        report.generativeFlag = mgBool(LinwoodGestaltKeys.aiCapability) ?? false
        let pairs: [(UInt64, String)] = [
            (LinwoodDomain.americium, "AMERICIUM"),
            (LinwoodDomain.greymatter, "GREYMATTER"),
            (LinwoodDomain.siriMode, "SIRI_MODE"),
            (LinwoodDomain.foundationModels, "FOUNDATION_MODELS"),
            (LinwoodDomain.siriWithAppIntents, "SIRI_WITH_APP_INTENTS"),
            (LinwoodDomain.siriModeNeedsConsent, "SIRI_MODE_NEEDS_CONSENT"),
        ]
        for (id, name) in pairs {
            if let s = domainStatus(id, name: name) { report.domains.append(s) }
        }
        return report
    }
}
