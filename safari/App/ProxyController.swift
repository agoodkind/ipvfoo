//
//  ProxyController.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import Foundation
import NetworkExtension
import Observation

// MARK: - ProxyController

@MainActor
@Observable
final class ProxyController {
  static let providerBundleIdentifier = "io.goodkind.ipvfoo-safari.Proxy"
  static let configurationName = "IPvFoo"
  static let serverAddress = "localhost"

  private(set) var status: NEVPNStatus = .invalid
  private(set) var lastError: String?

  func refresh() async {
    do {
      let manager = try await Self.loadManager()
      status = manager?.connection.status ?? .invalid
      Log.app.info("proxy status=\(self.status.rawValue, privacy: .public)")
    } catch {
      let reason = error.localizedDescription
      lastError = reason
      Log.app.error("loading proxy configuration failed: \(reason, privacy: .public)")
    }
  }

  func enable() async {
    do {
      let manager = try await Self.loadManager() ?? NETransparentProxyManager()
      let configuration = NETunnelProviderProtocol()
      configuration.providerBundleIdentifier = Self.providerBundleIdentifier
      configuration.serverAddress = Self.serverAddress
      manager.protocolConfiguration = configuration
      manager.localizedDescription = Self.configurationName
      manager.isEnabled = true
      try await manager.saveToPreferences()
      try await manager.loadFromPreferences()
      try manager.connection.startVPNTunnel()
      status = manager.connection.status
      lastError = nil
      Log.app.info("proxy enabled")
    } catch {
      let reason = error.localizedDescription
      lastError = reason
      Log.app.error("enabling proxy failed: \(reason, privacy: .public)")
    }
  }

  private static func loadManager() async throws -> NETransparentProxyManager? {
    try await NETransparentProxyManager.loadAllFromPreferences().first
  }
}
