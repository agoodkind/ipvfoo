//
//  SafariWebExtensionHandler.swift
//  IPvFoo Extension
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import Foundation
import SafariServices

// MARK: - SafariWebExtensionHandler

final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
  static let observedAddressCommand = "observedAddress"
  private static let queue = DispatchQueue(label: "io.goodkind.ipvfoo-safari.extension")

  func beginRequest(with context: NSExtensionContext) {
    let item = context.inputItems.first as? NSExtensionItem
    let message = item?.userInfo?[SFExtensionMessageKey] as? [String: String]
    guard message?["cmd"] == Self.observedAddressCommand, let domain = message?["domain"] else {
      Log.extensionHandler.error("unsupported native message")
      Self.reply(address: nil, source: nil, to: context)
      return
    }
    let reply = ContextReply(context: context)
    Self.observedAddress(domain: domain) { address, source in
      reply.send(address: address, source: source)
    }
  }

  static func observedAddress(
    domain: String, completion: @escaping @Sendable (String?, String) -> Void
  ) {
    #if os(macOS)
      do {
        if let address = try FlowStore.shared()?.address(for: domain, now: Date()) {
          Log.extensionHandler.debug("proxy address host=\(domain, privacy: .public)")
          completion(address, "observer")
          return
        }
      } catch {
        Log.extensionHandler.error(
          "reading flow record failed: \(error.localizedDescription, privacy: .public)")
      }
    #endif
    DNSResolver.resolve(domain: domain, queue: queue) { address in
      completion(address, "dns")
    }
  }

  static func reply(address: String?, source: String?, to context: NSExtensionContext) {
    var payload: [String: String] = [:]
    if let address {
      payload["address"] = address
      payload["source"] = source
    }
    let response = NSExtensionItem()
    response.userInfo = [SFExtensionMessageKey: payload]
    context.completeRequest(returningItems: [response])
  }
}

// MARK: - ContextReply

private final class ContextReply: @unchecked Sendable {
  private let context: NSExtensionContext

  init(context: NSExtensionContext) {
    self.context = context
  }

  func send(address: String?, source: String) {
    SafariWebExtensionHandler.reply(address: address, source: source, to: context)
  }
}
