//
//  Tuist.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import ProjectDescription

let tuist = Tuist(
  project: .tuist(
    generationOptions: .options(
      disableSandbox: false,
      includeGenerateScheme: true
    )
  )
)
