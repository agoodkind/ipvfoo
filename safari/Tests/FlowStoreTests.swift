//
//  FlowStoreTests.swift
//  IPvFooTests
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import Foundation
import Testing

// MARK: - FlowStoreTests

struct FlowStoreTests {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)
  private let store = FlowStore(
    directory: FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true))

  @Test
  func latestRecordWins() throws {
    try store.record(hostname: "Example.COM", address: "192.0.2.1", at: start)
    try store.record(hostname: "example.com", address: "2001:db8::1", at: start)

    #expect(try store.address(for: "example.com", now: start) == "2001:db8::1")
  }

  @Test
  func recordExpiresAfterMaximumAge() throws {
    try store.record(hostname: "example.com", address: "192.0.2.1", at: start)
    let expired = start.addingTimeInterval(FlowStore.maximumAge + 1)

    #expect(try store.address(for: "example.com", now: expired) == nil)

    try store.removeExpired(now: expired)
    #expect(try FileManager.default.contentsOfDirectory(atPath: store.directory.path).isEmpty)
  }

  @Test
  func rejectsHostnamesThatAreNotPlainNames() throws {
    try store.record(hostname: "../escape", address: "192.0.2.1", at: start)
    try store.record(hostname: ".hidden", address: "192.0.2.1", at: start)

    #expect(!FileManager.default.fileExists(atPath: store.directory.path))
    #expect(try store.address(for: "../escape", now: start) == nil)
  }
}
