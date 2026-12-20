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

final class TransparentProxyProvider: ObservingProxyProvider, NEAppProxyUDPFlowHandling {
  private static let pruneInterval = 256
  private static let tunnelRemoteAddress = "127.0.0.1"

  private let store = FlowStore.shared()
  private let lock = NSLock()
  private var recordsSincePrune = 0

  override func startObserving(completionHandler: @escaping @Sendable (Error?) -> Void) {
    let tcpRule = NENetworkRule(
      remoteNetworkEndpoint: nil,
      remotePrefix: 0,
      localNetworkEndpoint: nil,
      localPrefix: 0,
      protocol: .TCP,
      direction: .outbound
    )
    let settings = NETransparentProxyNetworkSettings(
      tunnelRemoteAddress: Self.tunnelRemoteAddress)
    settings.includedNetworkRules = [tcpRule] + FlowObservation.httpsRules()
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
    if let tcpFlow = flow as? NEAppProxyTCPFlow {
      record(flow, endpoint: tcpFlow.remoteFlowEndpoint)
    }
    return false
  }

  func handleNewUDPFlow(
    _ flow: NEAppProxyUDPFlow, initialRemoteFlowEndpoint remoteEndpoint: NWEndpoint
  ) -> Bool {
    record(flow, endpoint: remoteEndpoint)
    return false
  }

  private func record(_ flow: NEAppProxyFlow, endpoint: NWEndpoint) {
    guard let store,
      let observation = FlowObservation(
        source: flow.metaData.sourceAppSigningIdentifier,
        hostname: flow.remoteHostname,
        endpoint: endpoint
      )
    else {
      return
    }
    do {
      try store.record(hostname: observation.hostname, address: observation.address, at: Date())
      let transport = flow is NEAppProxyUDPFlow ? "UDP" : "TCP"
      Log.proxy.debug(
        "observed \(transport, privacy: .public) host=\(observation.hostname, privacy: .public)")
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
