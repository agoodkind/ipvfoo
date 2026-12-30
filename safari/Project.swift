//
//  Project.swift
//  IPvFoo
//
//  Created by Alexander Goodkind <alex@goodkind.io> on 2026-12-15.
//  Copyright © 2026, all rights reserved.
//

import ProjectDescription

let bundleIdPrefix = "io.goodkind.ipvfoo-safari"
let deploymentTargets = DeploymentTargets.macOS("15.0")
let mobileTargets = DeploymentTargets.iOS("18.4")
let extensionPlist = InfoPlist.extendingDefault(with: [
  "CFBundleDisplayName": "IPvFoo",
  "NSExtension": [
    "NSExtensionPointIdentifier": "com.apple.Safari.web-extension",
    "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).SafariWebExtensionHandler",
  ],
])
let webExtensionResources: ResourceFileElements = [
  "../src/*.js",
  "../src/*.html",
  "../src/*.png",
  .folderReference(path: "../src/generated_icons"),
]
let installSafariManifest = TargetScript.post(
  path: "Scripts/install-safari-manifest.sh",
  name: "Install Safari manifest",
  inputPaths: [
    "$(SRCROOT)/../src/manifest/safari-manifest.json",
    "$(SRCROOT)/Scripts/install-safari-manifest.sh",
  ],
  outputPaths: ["$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/manifest.json"]
)

let projectSettings = Settings.settings(
  base: [
    "SWIFT_VERSION": "6.0",
    "MACOSX_DEPLOYMENT_TARGET": "15.0",
    "ENABLE_HARDENED_RUNTIME": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "MARKETING_VERSION": "2.36",
    "CURRENT_PROJECT_VERSION": "1",
  ],
  defaultSettings: .recommended
)

func signingSettings(_ target: String) -> SettingsDictionary {
  guard Environment.distributionSigning.getBoolean(default: false) else { return [:] }
  return [
    "CODE_SIGN_STYLE": "Manual",
    "CODE_SIGN_IDENTITY": "Apple Distribution",
    "DEVELOPMENT_TEAM": "H3BMXM4W7H",
    "PROVISIONING_PROFILE_SPECIFIER": .string("Managed AppStore \(target)"),
  ]
}

let project = Project(
  name: "IPvFoo",
  organizationName: "goodkind.io",
  settings: projectSettings,
  targets: [
    .target(
      name: "IPvFoo",
      destinations: .macOS,
      product: .app,
      bundleId: bundleIdPrefix,
      deploymentTargets: deploymentTargets,
      infoPlist: .extendingDefault(with: [
        "CFBundleDisplayName": "IPvFoo",
        "NSMainStoryboardFile": "",
        "LSApplicationCategoryType": "public.app-category.developer-tools",
      ]),
      sources: ["App/**", "Shared/Log.swift"],
      entitlements: .file(path: "Entitlements/App.entitlements"),
      dependencies: [
        .target(name: "IPvFooExtension"),
        .target(name: "IPvFooProxy"),
      ],
      settings: .settings(base: signingSettings("IPvFoo"))
    ),
    .target(
      name: "IPvFooExtension",
      destinations: .macOS,
      product: .appExtension,
      bundleId: "\(bundleIdPrefix).Extension",
      deploymentTargets: deploymentTargets,
      infoPlist: extensionPlist,
      sources: ["Extension/**", "Shared/**"],
      resources: webExtensionResources,
      entitlements: .file(path: "Entitlements/Extension.entitlements"),
      scripts: [installSafariManifest],
      settings: .settings(base: signingSettings("IPvFooExtension"))
    ),
    .target(
      name: "IPvFooMobile",
      destinations: [.iPhone, .iPad],
      product: .app,
      bundleId: bundleIdPrefix,
      deploymentTargets: mobileTargets,
      infoPlist: .extendingDefault(with: [
        "CFBundleDisplayName": "IPvFoo",
        "UILaunchScreen": [:],
      ]),
      sources: ["Mobile/**"],
      dependencies: [.target(name: "IPvFooMobileExtension")]
    ),
    .target(
      name: "IPvFooMobileExtension",
      destinations: [.iPhone, .iPad],
      product: .appExtension,
      bundleId: "\(bundleIdPrefix).Extension",
      deploymentTargets: mobileTargets,
      infoPlist: extensionPlist,
      sources: ["Extension/**", "Shared/Log.swift", "Shared/NWEndpoint+IPAddress.swift"],
      resources: webExtensionResources,
      scripts: [installSafariManifest]
    ),
    .target(
      name: "IPvFooProxy",
      destinations: .macOS,
      product: .appExtension,
      bundleId: "\(bundleIdPrefix).Proxy",
      deploymentTargets: deploymentTargets,
      infoPlist: .extendingDefault(with: [
        "CFBundleDisplayName": "IPvFoo Connection Observer",
        "NSExtension": [
          "NSExtensionPointIdentifier": "com.apple.networkextension.app-proxy",
          "NSExtensionPrincipalClass": "$(PRODUCT_MODULE_NAME).TransparentProxyProvider",
        ],
      ]),
      sources: ["Proxy/**", "Shared/**"],
      entitlements: .file(path: "Entitlements/Proxy.entitlements"),
      settings: .settings(
        base: signingSettings("IPvFooProxy").merging([
          "SWIFT_OBJC_BRIDGING_HEADER": "$(SRCROOT)/Proxy/ProxyBridge.h"
        ]) { _, value in value })
    ),
    .target(
      name: "IPvFooTests",
      destinations: .macOS,
      product: .unitTests,
      bundleId: "\(bundleIdPrefix).Tests",
      deploymentTargets: deploymentTargets,
      infoPlist: .default,
      sources: [
        "Tests/**",
        "Proxy/FlowObservation.swift",
        "Shared/NWEndpoint+IPAddress.swift",
        "Shared/FlowStore.swift",
        "Shared/Log.swift",
      ]
    ),
  ],
  schemes: [
    .scheme(
      name: "IPvFooTests",
      shared: true,
      buildAction: .buildAction(targets: [.target("IPvFooTests")]),
      testAction: .targets([.testableTarget(target: .target("IPvFooTests"))])
    ),
    .scheme(
      name: "IPvFooMobile",
      shared: true,
      buildAction: .buildAction(targets: [.target("IPvFooMobile")]),
      runAction: .runAction(configuration: "Debug")
    ),
    .scheme(
      name: "IPvFoo",
      shared: true,
      buildAction: .buildAction(targets: [.target("IPvFoo")]),
      testAction: .targets([.testableTarget(target: .target("IPvFooTests"))]),
      runAction: .runAction(configuration: "Debug")
    ),
  ]
)
