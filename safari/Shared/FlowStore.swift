//
//  FlowStore.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import Foundation

// MARK: - FlowStore

struct FlowStore {
  static let appGroupIdentifier = "H3BMXM4W7H.io.goodkind.ipvfoo"
  static let directoryName = "flows"
  static let maximumAge: TimeInterval = 600
  static let maximumHostnameLength = 253
  private static let recordFieldCount = 2
  private static let separator: Character = "\t"
  private static let allowedHostnameCharacters = Set("abcdefghijklmnopqrstuvwxyz0123456789.-")

  let directory: URL

  static func shared() -> FlowStore? {
    guard
      let container = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: appGroupIdentifier)
    else {
      Log.store.error(
        "app group container unavailable group=\(appGroupIdentifier, privacy: .public)")
      return nil
    }
    return FlowStore(directory: container.appendingPathComponent(directoryName, isDirectory: true))
  }

  static func normalizedHostname(_ hostname: String) -> String? {
    let lowered = hostname.lowercased()
    guard !lowered.isEmpty, lowered.count <= maximumHostnameLength else {
      return nil
    }
    guard !lowered.hasPrefix("."), lowered.allSatisfy(allowedHostnameCharacters.contains) else {
      return nil
    }
    return lowered
  }

  func record(hostname: String, address: String, at time: Date) throws {
    guard let name = Self.normalizedHostname(hostname) else {
      Log.store.debug("skipping hostname that is not a plain DNS name")
      return
    }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let line = "\(address)\(Self.separator)\(time.timeIntervalSince1970)"
    try Data(line.utf8).write(to: directory.appendingPathComponent(name), options: .atomic)
    Log.store.debug("recorded host=\(name, privacy: .public) address=\(address, privacy: .public)")
  }

  func address(for hostname: String, now: Date) throws -> String? {
    guard let name = Self.normalizedHostname(hostname) else {
      return nil
    }
    let url = directory.appendingPathComponent(name)
    guard FileManager.default.fileExists(atPath: url.path) else {
      return nil
    }
    let fields = try String(contentsOf: url, encoding: .utf8).split(separator: Self.separator)
    guard fields.count == Self.recordFieldCount, let seconds = TimeInterval(fields[1]) else {
      Log.store.error("malformed flow record host=\(name, privacy: .public)")
      return nil
    }
    let age = now.timeIntervalSince(Date(timeIntervalSince1970: seconds))
    guard age <= Self.maximumAge else {
      return nil
    }
    return String(fields[0])
  }

  func removeExpired(now: Date) throws {
    guard FileManager.default.fileExists(atPath: directory.path) else {
      return
    }
    let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    var removedCount = 0
    for name in names where try address(for: name, now: now) == nil {
      try FileManager.default.removeItem(at: directory.appendingPathComponent(name))
      removedCount += 1
    }
    Log.store.info("removed expired flow records count=\(removedCount, privacy: .public)")
  }
}
