//
//  IPvFooApp.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import NetworkExtension
import SafariServices
import SwiftUI

// MARK: - IPvFooApp

@main
struct IPvFooApp: App {
  var body: some Scene {
    Window("IPvFoo", id: "main") {
      ContentView()
    }
    .windowResizability(.contentSize)
  }
}

// MARK: - ContentView

struct ContentView: View {
  static let extensionBundleIdentifier = "io.goodkind.ipvfoo-safari.Extension"
  private static let contentWidth: CGFloat = 360
  private static let rowSpacing: CGFloat = 12

  @State private var proxy = ProxyController()

  var body: some View {
    VStack(alignment: .leading, spacing: Self.rowSpacing) {
      Text("IPvFoo shows the server address for every connection Safari makes.")
      Text("Connection observer: \(Self.describe(proxy.status))")
      if let lastError = proxy.lastError {
        Text(lastError).foregroundStyle(.red)
      }
      Button("Turn On Connection Observer") {
        Task { await proxy.enable() }
      }
      Button("Open Safari Extension Settings") {
        SFSafariApplication.showPreferencesForExtension(
          withIdentifier: Self.extensionBundleIdentifier
        ) { error in
          if let error {
            let reason = error.localizedDescription
            Log.app.error("opening Safari settings failed: \(reason, privacy: .public)")
          }
        }
      }
    }
    .padding()
    .frame(width: Self.contentWidth)
    .task { await proxy.refresh() }
  }

  static func describe(_ status: NEVPNStatus) -> String {
    switch status {
    case .connected:
      return "on"
    case .connecting, .reasserting:
      return "starting"
    case .disconnecting:
      return "stopping"
    case .disconnected:
      return "off"
    case .invalid:
      return "not set up"
    @unknown default:
      return "unknown"
    }
  }
}
