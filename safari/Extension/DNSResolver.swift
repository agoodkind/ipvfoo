//
//  DNSResolver.swift
//  IPvFoo Extension
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import Foundation
import Network

// MARK: - DNSResolver

enum DNSResolver {
  static let port: NWEndpoint.Port = .https
  static let timeoutSeconds = 5

  static func resolve(
    domain: String, queue: DispatchQueue, completion: @escaping @Sendable (String?) -> Void
  ) {
    let connection = NWConnection(host: NWEndpoint.Host(domain), port: port, using: .udp)
    let finisher = Finisher(connection: connection, completion: completion)
    connection.stateUpdateHandler = { state in
      switch state {
      case .ready:
        let address = connection.currentPath?.remoteEndpoint?.ipAddress
        Log.extensionHandler.debug("resolved host=\(domain, privacy: .public)")
        finisher.finish(address)
      case .failed(let error), .waiting(let error):
        let reason = error.localizedDescription
        Log.extensionHandler.error(
          "resolve failed host=\(domain, privacy: .public): \(reason, privacy: .public)")
        finisher.finish(nil)
      default:
        break
      }
    }
    connection.start(queue: queue)
    queue.asyncAfter(deadline: .now() + .seconds(timeoutSeconds)) {
      finisher.finish(nil)
    }
  }
}

// MARK: - Finisher

private final class Finisher: @unchecked Sendable {
  private let lock = NSLock()
  private var connection: NWConnection?
  private let completion: @Sendable (String?) -> Void

  init(connection: NWConnection, completion: @escaping @Sendable (String?) -> Void) {
    self.connection = connection
    self.completion = completion
  }

  func finish(_ address: String?) {
    lock.lock()
    let pending = connection
    connection = nil
    lock.unlock()
    guard let pending else {
      return
    }
    pending.stateUpdateHandler = nil
    pending.cancel()
    completion(address)
  }
}
