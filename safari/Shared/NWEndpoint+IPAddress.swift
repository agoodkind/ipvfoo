//
//  NWEndpoint+IPAddress.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import Network

// MARK: - NWEndpoint IP address

extension NWEndpoint {
  var ipAddress: String? {
    guard case .hostPort(let host, _) = self else {
      return nil
    }
    switch host {
    case .ipv4(let address):
      return "\(address)"
    case .ipv6(let address):
      return "\(address)"
    case .name:
      return nil
    @unknown default:
      return nil
    }
  }
}
