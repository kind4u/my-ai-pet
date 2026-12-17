import ProjectDescription

let destinations: Destinations = [.iPhone, .iPad, .mac, .appleVision]
let deploymentTargets: DeploymentTargets = .multiplatform(iOS: "27.2", macOS: "27.2", visionOS: "27.2")

let frameworkSettings: Settings = .settings(base: [
    "SWIFT_VERSION": "6",
])

func framework(
    _ name: String,
    hasResources: Bool = false,
    dependencies: [TargetDependency] = []
) -> Target {
    .target(
        name: name,
        destinations: destinations,
        product: .staticFramework,
        bundleId: "dev.parksihyoung.MyAiPet.\(name.lowercased())",
        deploymentTargets: deploymentTargets,
        infoPlist: .default,
        buildableFolders: [.folder("MyAiPet/Modules/\(name)/Sources")]
            + (hasResources ? [.folder("MyAiPet/Modules/\(name)/Resources")] : []),
        dependencies: dependencies,
        settings: frameworkSettings
    )
}

func tests(for name: String, dependencies: [TargetDependency] = []) -> Target {
    .target(
        name: "\(name)Tests",
        destinations: destinations,
        product: .unitTests,
        bundleId: "dev.parksihyoung.MyAiPet.\(name.lowercased()).tests",
        deploymentTargets: deploymentTargets,
        infoPlist: .default,
        buildableFolders: [.folder("MyAiPet/Modules/\(name)/Tests")],
        dependencies: [.target(name: name)] + dependencies,
        settings: frameworkSettings
    )
}

let project = Project(
    name: "MyAiPet",
    // Tuist 의 XcodeProj 통합(Tuist/Package.swift)으로는 supabase-swift 의 Functions 가 Helpers 의 package 심볼을 찾지 못해 빌드되지 않았다. Xcode 의 SPM 통합을 쓴다.
    packages: [
        .remote(url: "https://github.com/pointfreeco/swift-composable-architecture", requirement: .upToNextMajor(from: "1.26.2")),
        .remote(url: "https://github.com/pointfreeco/swift-issue-reporting", requirement: .upToNextMajor(from: "2.1.0")),
        .remote(url: "https://github.com/supabase/supabase-swift", requirement: .upToNextMajor(from: "2.55.8")),
    ],
    settings: .settings(
        base: [
            "DEVELOPMENT_TEAM": "227P6C5P6V",
            "CODE_SIGN_STYLE": "Automatic",
            "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
            "STRING_CATALOG_GENERATE_SYMBOLS": "YES",
        ]
    ),
    targets: [
        // MARK: - Core
        framework("Core"),
        tests(for: "Core"),

        // MARK: - Domain
        framework("Domain", dependencies: [
            .target(name: "Core"),
            .package(product: "IssueReporting"),
        ]),
        tests(for: "Domain"),

        // MARK: - Data
        // 입력 검사·기억 주입 검사용 테스트 세트(JSON)는 이 번들에 있어서 `Bundle.module` 로 읽는다.
        framework("Data", hasResources: true, dependencies: [
            .target(name: "Domain"),
            .target(name: "Core"),
            .package(product: "Supabase"),
        ]),
        tests(for: "Data"),

        // MARK: - DesignSystem
        // 브랜드 색은 이 번들에 있어서 Tuist 가 만든 `DesignSystemAsset` 으로 접근한다.
        framework("DesignSystem", hasResources: true),

        // MARK: - Presentation
        framework("Presentation", dependencies: [
            .target(name: "Domain"),
            .target(name: "Core"),
            .target(name: "DesignSystem"),
            .package(product: "ComposableArchitecture"),
        ]),
        tests(for: "Presentation"),

        // MARK: - App
        .target(
            name: "MyAiPet",
            destinations: destinations,
            product: .app,
            bundleId: "dev.parksihyoung.MyAiPet",
            deploymentTargets: deploymentTargets,
            infoPlist: nil,
            buildableFolders: [
                "MyAiPet/Modules/App/Sources",
                "MyAiPet/Modules/App/Resources",
            ],
            dependencies: [
                .target(name: "Core"),
                .target(name: "Domain"),
                .target(name: "Data"),
                .target(name: "DesignSystem"),
                .target(name: "Presentation"),
                .package(product: "ComposableArchitecture"),
            ],
            settings: .settings(base: [
                "SWIFT_VERSION": "6",
                "MARKETING_VERSION": "1.0",
                "CURRENT_PROJECT_VERSION": "1",
                "GENERATE_INFOPLIST_FILE": "YES",
                "INFOPLIST_KEY_UIApplicationSceneManifest_Generation[sdk=iphoneos*]": "YES",
                "INFOPLIST_KEY_UIApplicationSceneManifest_Generation[sdk=iphonesimulator*]": "YES",
                "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents[sdk=iphoneos*]": "YES",
                "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents[sdk=iphonesimulator*]": "YES",
                "INFOPLIST_KEY_UILaunchScreen_Generation[sdk=iphoneos*]": "YES",
                "INFOPLIST_KEY_UILaunchScreen_Generation[sdk=iphonesimulator*]": "YES",
                "INFOPLIST_KEY_UIStatusBarStyle[sdk=iphoneos*]": "UIStatusBarStyleDefault",
                "INFOPLIST_KEY_UIStatusBarStyle[sdk=iphonesimulator*]": "UIStatusBarStyleDefault",
                "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad": "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
                "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone": "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
                "ENABLE_APP_SANDBOX": "YES",
                "ENABLE_OUTGOING_NETWORK_CONNECTIONS": "YES",
                "ENABLE_USER_SELECTED_FILES": "readonly",
                "ENABLE_PREVIEWS": "YES",
                "REGISTER_APP_GROUPS": "YES",
                "LD_RUNPATH_SEARCH_PATHS": "@executable_path/Frameworks",
                "LD_RUNPATH_SEARCH_PATHS[sdk=macosx*]": "@executable_path/../Frameworks",
                "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
                "ASSETCATALOG_COMPILER_APPICON_NAME": "",
                "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
                "SWIFT_EMIT_LOC_STRINGS": "YES",
                "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
                "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
                "SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY": "YES",
            ])
        ),
    ]
)
