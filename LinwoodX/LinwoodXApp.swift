//
//  LinwoodXApp.swift
//  LinwoodX
//
//  Merged app entry: all GestaltX features, all YumEdit features,
//  plus the Linwood (iOS 27 Siri AI beta) pipeline.
//
//  SPDX-License-Identifier: GPL-3.0-only
//

import SwiftUI

@main
struct LinwoodXApp: App {
    init() {
        // Same early initialization as GestaltX (token re-consume, console
        // background task, pairing path resolution).
        GXSandboxToken.consumeSavedTokens()
        DeviceConsoleBackgroundTask.shared.registerIfNeeded()
        Task {
            let store = DevicePairingStore(directory: DeviceConsolePaths.pairing,
                                           device: DeviceConsolePaths.deviceIdentifier)
            _ = await store.currentPairingPath()
        }
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem { Label("Gestalt", systemImage: "slider.horizontal.3") }
                LinwoodView()
                    .tabItem { Label("Siri AI", systemImage: "sparkles") }
                ExploitMethodView()
                    .tabItem { Label("Exploit Route", systemImage: "terminal") }
                OlderDeviceFlowView()
                    .tabItem { Label("Older Devices", systemImage: "iphone.gen3") }
            }
        }
    }
}
