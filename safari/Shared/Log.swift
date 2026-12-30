//
//  Log.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import os

// MARK: - Log

enum Log {
  static let subsystem = "io.goodkind.ipvfoo-safari"

  static let app = Logger(subsystem: subsystem, category: "app")
  static let extensionHandler = Logger(subsystem: subsystem, category: "extension")
  static let proxy = Logger(subsystem: subsystem, category: "proxy")
  static let store = Logger(subsystem: subsystem, category: "store")
}
