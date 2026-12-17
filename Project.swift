import ProjectDescription

let destinations: Destinations = [.iPhone]
let deploymentTargets: DeploymentTargets = .iOS("27.2")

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
            .external(name: "IssueReporting"),
        ]),
        tests(for: "Domain"),

        // MARK: - Data
        // 입력 검사·기억 주입 검사용 테스트 세트(JSON)는 이 번들에 있어서 `Bundle.module` 로 읽는다.
        framework("Data", hasResources: true, dependencies: [
            .target(name: "Domain"),
            .target(name: "Core"),
            .external(name: "Supabase"),
            .sdk(name: "CoreMotion", type: .framework),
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
            .external(name: "ComposableArchitecture"),
        ]),
        tests(for: "Presentation"),

        // MARK: - App
        .target(
            name: "MyAiPet",
            destinations: destinations,
            product: .app,
            bundleId: "dev.parksihyoung.MyAiPet",
            deploymentTargets: deploymentTargets,
            // 나머지 키는 GENERATE_INFOPLIST_FILE 이 채워요. 배열 값은 INFOPLIST_KEY_ 로 넣을 수 없어서 여기에 둬요.
            infoPlist: .dictionary([
                "BGTaskSchedulerPermittedIdentifiers": ["dev.parksihyoung.MyAiPet.stepSync"],
                "UIBackgroundModes": ["fetch"],
            ]),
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
                .external(name: "ComposableArchitecture"),
            ],
            settings: .settings(base: [
                "SWIFT_VERSION": "6",
                "MARKETING_VERSION": "1.0",
                "CURRENT_PROJECT_VERSION": "1",
                "GENERATE_INFOPLIST_FILE": "YES",
                "INFOPLIST_KEY_NSMotionUsageDescription": "걸음 수를 읽어 캘린더에 하루 걸음 기록을 보여 줘요. 걸음 수는 기기 밖으로 보내지 않아요.",
                "INFOPLIST_KEY_UIApplicationSceneManifest_Generation[sdk=iphoneos*]": "YES",
                "INFOPLIST_KEY_UIApplicationSceneManifest_Generation[sdk=iphonesimulator*]": "YES",
                "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents[sdk=iphoneos*]": "YES",
                "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents[sdk=iphonesimulator*]": "YES",
                "INFOPLIST_KEY_UILaunchScreen_Generation[sdk=iphoneos*]": "YES",
                "INFOPLIST_KEY_UILaunchScreen_Generation[sdk=iphonesimulator*]": "YES",
                "INFOPLIST_KEY_UIStatusBarStyle[sdk=iphoneos*]": "UIStatusBarStyleDefault",
                "INFOPLIST_KEY_UIStatusBarStyle[sdk=iphonesimulator*]": "UIStatusBarStyleDefault",
                "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone": "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight",
                "ENABLE_PREVIEWS": "YES",
                "REGISTER_APP_GROUPS": "YES",
                "LD_RUNPATH_SEARCH_PATHS": "@executable_path/Frameworks",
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
