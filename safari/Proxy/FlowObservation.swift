//
//  FlowObservation.swift
//  IPvFoo Proxy
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-20.
//  Copyright © 2026, all rights reserved.
//

import Network
import NetworkExtension

// MARK: - FlowObservation

struct FlowObservation {
  private static let safariSigningIdentifiers: Set<String> = [
    "com.apple.Safari",
    "com.apple.SafariTechnologyPreview",
    "com.apple.WebKit.Networking",
  ]

  let hostname: String
  let address: String

  // macOS can attribute DNS datagrams to Safari under the queried hostname.
  static func httpsRules() -> [NENetworkRule] {
    let hosts: [NWEndpoint.Host] = [.ipv4(.any), .ipv6(.any)]
    return hosts.map { host in
      NENetworkRule(
        remoteNetworkEndpoint: .hostPort(host: host, port: .https),
        remotePrefix: 0,
        localNetworkEndpoint: nil,
        localPrefix: 0,
        protocol: .UDP,
        direction: .outbound
      )
    }
  }

  init?(source: String, hostname: String?, endpoint: NWEndpoint) {
    guard Self.safariSigningIdentifiers.contains(source), let hostname,
      let ipAddress = endpoint.ipAddress
    else {
      return nil
    }
    self.hostname = hostname
    address = ipAddress
  }
}
