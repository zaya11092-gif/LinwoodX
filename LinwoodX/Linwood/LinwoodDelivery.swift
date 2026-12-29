//
//  LinwoodDelivery.swift
//  LinwoodX
//
//  Delivery of the eligibility layer.
//
//  Ground truth (project-linwood, IPHONE_CLASS12_ACCESS_REVIEW): as of iOS 27,
//  NO published on-device route exists for writing into eligibilityd's Class-12
//  System Data container from an app. The only live-proven delivery is the
//  host-side protective mobilebackup2 restore ("GoldenNugget"), which deposits
//  eligibility_overrides.data into the container natively via BackupAgent2.
//
//  Therefore LinwoodX ships:
//    1. Payload generation + export (this module) — the app produces
//       override_*.data, the two vault plists and the input-overrides plist.
//    2. A companion host tool (tools/host/linwood_restore.py, in the app's
//       Files directory) that performs the protective restore over USB.
//    3. Direct writes wherever they ARE possible from-device:
//         - MobileGestalt cache (via the existing GXMG/YumEdit exploit stack)
//         - assistant backed-up prefs (user setting bit 0x20) via the same
//           container reach as the gestalt cache where available.
//
//  SPDX-License-Identifier: GPL-3.0-only
//

import Foundation

struct LinwoodPayloadBundle {
    let files: [(name: String, data: Data)]
    let generatedAt: Date

    static func generate(profile: LinwoodOverrideProfile) throws -> LinwoodPayloadBundle {
        var files: [(String, Data)] = []
        files.append(("eligibility_overrides.data", try profile.archiveData()))
        let osVault = try PropertyListSerialization.data(fromPropertyList: LinwoodVault.osEligibilityVault(),
                                                        format: .binary, options: 0)
        let eligdVault = try PropertyListSerialization.data(fromPropertyList: LinwoodVault.eligibilitydVault(),
                                                           format: .binary, options: 0)
        let inputs = try PropertyListSerialization.data(fromPropertyList: LinwoodInputOverrides.document(),
                                                        format: .binary, options: 0)
        files.append(("os_eligibility_eligibility.plist", osVault))
        files.append(("eligibilityd_eligibility.plist", eligdVault))
        files.append(("eligibility_input_overrides.plist", inputs))
        return LinwoodPayloadBundle(files: files, generatedAt: Date())
    }

    func export(to directory: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var urls: [URL] = []
        let stamp = ISO8601DateFormatter().string(from: generatedAt).replacingOccurrences(of: ":", with: "-")
        let target = directory.appendingPathComponent("LinwoodPayload-\(stamp)", isDirectory: true)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        for (name, data) in files {
            let url = target.appendingPathComponent(name)
            try data.write(to: url, options: .atomic)
            urls.append(url)
        }
        return urls
    }
}

enum LinwoodDelivery {
    /// What the current device can do directly.
    static func capabilitySummary() -> [String] {
        var notes: [String] = []
        notes.append("MobileGestalt layer: writable via the in-app exploit stack (iOS 26.0–27.3b1 worse_query / ≥27.3 splork-hotd0g).")
        notes.append("eligibilityd container (Class-12): no on-device write route on iOS 27 — use the exported payload with the companion host restore tool (USB).")
        notes.append("Vault plists (/var/db/*): root-only on device — same companion-restore path.")
        notes.append("eligibility_input_overrides.plist (/var/db/eligibilityd/): root-only on device — companion-restore path; applied automatically by the VM pipeline.")
        return notes
    }
}

/// Staged asset assistant state machine (spoof → download → revert).
enum LinwoodAssetStage: String, CaseIterable, Identifiable {
    case idle
    case staged          // ProductType spoof applied
    case downloading     // user watching Settings model download
    case downloaded      // assets present (~2.8GB Apple Intelligence storage)
    case reverted        // spoof removed, generative flag kept

    var id: String { rawValue }
    var label: String {
        switch self {
        case .idle: return "Not staged"
        case .staged: return "Staged (device spoofed as iPhone16,1)"
        case .downloading: return "Downloading model assets…"
        case .downloaded: return "Assets downloaded"
        case .reverted: return "Reverted (Face ID safe)"
        }
    }
}
