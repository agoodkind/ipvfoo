//
//  IPvFooMobileApp.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-20.
//  Copyright © 2026, all rights reserved.
//

import SwiftUI

// MARK: - IPvFooMobileApp

@main
struct IPvFooMobileApp: App {
  var body: some Scene {
    WindowGroup {
      NavigationStack {
        List {
          Section("Set up Safari") {
            Text("1. Open a website in Safari and tap the Page Menu.")
            Text("2. Tap Manage Extensions, turn on IPvFoo, then tap Done.")
            Text("3. Allow access to the website and reload the page.")
            Text("4. Open the Page Menu and tap IPvFoo to see the addresses.")
          }
          Section("DNS estimates") {
            Text("When Safari omits the server address, IPvFoo looks up the hostname separately.")
            Text("An address marked DNS estimate can differ from the one Safari used.")
          }
        }
        .navigationTitle("IPvFoo")
      }
    }
  }
}
