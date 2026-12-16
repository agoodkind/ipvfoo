//
//  TransparentProxyProvider.swift
//  IPvFoo Proxy
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import Foundation
import Network
import NetworkExtension

// MARK: - TransparentProxyProvider

final class TransparentProxyProvider: ObservingProxyProvider {
  static let safariSigningIdentifiers: Set<String> = [
    "com.apple.Safari",
    "com.apple.SafariTechnologyPreview",
    "com.apple.WebKit.Networking",
  ]
  private static let pruneInterval = 256
  private static let tunnelRemoteAddress = "127.0.0.1"

  private let store = FlowStore.shared()
  private let lock = NSLock()
  private var recordsSincePrune = 0

  override func startObserving(completionHandler: @escaping @Sendable (Error?) -> Void) {
    let rule = NENetworkRule(
      remoteNetworkEndpoint: nil,
      remotePrefix: 0,
      localNetworkEndpoint: nil,
      localPrefix: 0,
      protocol: .TCP,
      direction: .outbound
    )
    let settings = NETransparentProxyNetworkSettings(
      tunnelRemoteAddress: Self.tunnelRemoteAddress)
    settings.includedNetworkRules = [rule]
    pruneStore()
    setTunnelNetworkSettings(settings) { error in
      if let error {
        Log.proxy.error(
          "applying proxy settings failed: \(error.localizedDescription, privacy: .public)")
      } else {
        Log.proxy.info("proxy started")
      }
      completionHandler(error)
    }
  }

  override func handleNewFlow(_ flow: NEAppProxyFlow) -> Bool {
    let signingIdentifier = flow.metaData.sourceAppSigningIdentifier
    guard Self.safariSigningIdentifiers.contains(signingIdentifier) else {
      return false
    }
    guard let tcpFlow = flow as? NEAppProxyTCPFlow, let hostname = flow.remoteHostname else {
      return false
    }
    guard let address = tcpFlow.remoteFlowEndpoint.ipAddress else {
      Log.proxy.debug("flow has no IP endpoint host=\(hostname, privacy: .public)")
      return false
    }
    record(hostname: hostname, address: address, source: signingIdentifier)
    return false
  }

  private func record(hostname: String, address: String, source: String) {
    guard let store else {
      return
    }
    do {
      try store.record(hostname: hostname, address: address, at: Date())
      Log.proxy.debug(
        "observed source=\(source, privacy: .public) host=\(hostname, privacy: .public)")
    } catch {
      Log.proxy.error(
        "recording flow failed: \(error.localizedDescription, privacy: .public)")
    }
    lock.lock()
    recordsSincePrune += 1
    let shouldPrune = recordsSincePrune >= Self.pruneInterval
    if shouldPrune {
      recordsSincePrune = 0
    }
    lock.unlock()
    if shouldPrune {
      pruneStore()
    }
  }

  private func pruneStore() {
    do {
      try store?.removeExpired(now: Date())
    } catch {
      Log.proxy.error(
        "pruning flow records failed: \(error.localizedDescription, privacy: .public)")
    }
  }
}
