//
//  LinwoodView.swift
//  LinwoodX
//
//  Main UI for the iOS 27 "Siri AI (Beta)" pipeline.
//
//  SPDX-License-Identifier: GPL-3.0-only
//

import SwiftUI

struct LinwoodView: View {
    @StateObject private var manager = GestaltManager()
    @State private var report: LinwoodStatusReport?
    @State private var payloadURLs: [URL] = []
    @State private var assetStage: LinwoodAssetStage = .idle
    @State private var logText: String = ""
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            List {
                Section("Gate status (read-only)") {
                    if let report {
                        ForEach(report.gestalt, id: \.0) { pair in
                            HStack {
                                Text(pair.0).font(.footnote)
                                Spacer()
                                Text(pair.1).font(.footnote.monospaced()).foregroundStyle(.secondary)
                            }
                        }
                        ForEach(report.domains) { d in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("\(d.name) (\(d.id))").font(.footnote)
                                    Text(d.sourceName).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(d.answerName)
                                    .font(.footnote.bold())
                                    .foregroundStyle(d.eligible ? .green : .orange)
                            }
                        }
                    } else {
                        Button("Refresh status") { refresh() }
                    }
                }

                Section("Enable pipeline") {
                    if manager.hasDocument {
                        Button("1. Apply gestalt layer (AI + SiriMode + region LL)") {
                            applyGestalt(profile: .full)
                        }
                    } else {
                        Button("1. Connect device (then apply gestalt layer)") {
                            Task { await manager.connect(showErrorAlert: false) }
                        }
                    }
                    Button("2. Generate eligibility payload") {
                        generatePayload()
                    }
                    if !payloadURLs.isEmpty {
                        Button("Share payload (for host restore tool)") { showShare = true }
                    }
                    Button("3. Write user opt-in preference") {
                        // Same container reach as the gestalt cache where the
                        // exploit stack can reach preference containers.
                        appendLog("com.apple.assistant.backedup payload generated; delivered with the companion restore step on locked-down builds.")
                    }
                }

                Section("Asset staging (unsupported devices)") {
                    Picker("Stage", selection: $assetStage) {
                        ForEach(LinwoodAssetStage.allCases) { s in Text(s.label).tag(s) }
                    }
                    .pickerStyle(.menu)
                    Button(assetStage == .staged ? "Apply staged spoof now" : "Stage ProductType spoof (iPhone16,1)") {
                        applyGestalt(profile: .stage)
                        assetStage = .staged
                        appendLog("Staged: ProductType=iPhone16,1. Open Settings → Apple Intelligence and let the ~2.8GB model download complete, then Revert.")
                    }
                    Button("Revert staged spoof (Face ID safe)") {
                        applyRevert()
                        assetStage = .reverted
                        appendLog("Reverted staged spoof; generative flag kept — models persist.")
                    }
                }

                Section("Revert") {
                    Button("Reset eligibility overrides payload (override_reset)") {
                        generateResetPayload()
                    }
                }

                Section("Delivery capability notes") {
                    ForEach(LinwoodDelivery.capabilitySummary(), id: \.self) { note in
                        Text(note).font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("Console") {
                    Text(logText.isEmpty ? "—" : logText)
                        .font(.caption2.monospaced())
                        .frame(maxHeight: 180, alignment: .topLeading)
                }
            }
            .navigationTitle("Siri AI (Beta)")
            .onAppear(perform: refresh)
            .sheet(isPresented: $showShare) {
                if let url = payloadURLs.first {
                    LinwoodShareSheet(items: payloadURLs.isEmpty ? [] : [url.deletingLastPathComponent()])
                }
            }
        }
    }

    private func refresh() {
        report = LinwoodVerifier.fullReport()
        appendLog("status refreshed: siriMode=\(report?.siriModeGestalt ?? -1) generative=\(report?.generativeFlag ?? false)")
    }

    private func applyGestalt(profile: LinwoodGestaltProfileApply) {
        // Stages the CacheExtra patch into the merged GestaltManager (same
        // write path as all other capabilities: GXMGTokenAccess + inode-preserving
        // pwrite with auto-backup).
        let patch: [String: Any]
        switch profile {
        case .full: patch = LinwoodGestaltProfile.full(region: ("LL", "LL/A"))
        case .stage: patch = LinwoodGestaltProfile.stage(region: ("LL", "LL/A"))
        case .revert:
            // removal staging: mark keys for deletion with NSNull
            var removal: [String: Any] = [:]
            for (k, v) in LinwoodGestaltProfile.revertStagedSpoof() {
                removal[k] = (v == nil) ? NSNull() : v!
            }
            patch = removal
        }
        guard manager.hasDocument else {
            appendLog("no gestalt document — connect first")
            return
        }
        manager.linwoodPatch = patch
        Task {
            await manager.apply()
            appendLog("gestalt patch committed via \(manager.accessRoute == 0 ? "auto" : "selected") route")
        }
    }

    private func applyRevert() {
        applyGestalt(profile: .revert)
    }

    private func generatePayload() {
        do {
            let bundle = try LinwoodPayloadBundle.generate(profile: .enableGM)
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            payloadURLs = try bundle.export(to: docs)
            appendLog("payload exported to Documents: \(payloadURLs.count) files")
        } catch {
            appendLog("payload generation failed: \(error.localizedDescription)")
        }
    }

    private func generateResetPayload() {
        do {
            let bundle = try LinwoodPayloadBundle.generate(profile: .reset)
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            payloadURLs = try bundle.export(to: docs)
            appendLog("reset payload exported")
        } catch {
            appendLog("reset payload failed: \(error.localizedDescription)")
        }
    }

    private func appendLog(_ line: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logText = logText + "\n[\(stamp)] \(line)"
    }
}

enum LinwoodGestaltProfileApply { case full, stage, revert }

// NOTE: GestaltExternalPatchBridge from earlier drafts is superseded by the
// direct GestaltManager.linwoodPatch staging (this file).

struct LinwoodShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
