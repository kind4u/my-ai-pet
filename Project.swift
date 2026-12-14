import ProjectDescription

let project = Project(
    name: "MyAiPet",
    packages: [
        .remote(url: "https://github.com/supabase/supabase-swift", requirement: .upToNextMajor(from: "2.55.8")),
    ],
    settings: .settings(
        base: [
            "DEVELOPMENT_TEAM": "227P6C5P6V",
            "CODE_SIGN_STYLE": "Automatic",
            "SWIFT_VERSION": "5.0",
            "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
            "STRING_CATALOG_GENERATE_SYMBOLS": "YES",
        ]
    ),
    targets: [
        .target(
            name: "MyAiPet",
            destinations: [.iPhone, .iPad, .mac, .appleVision],
            product: .app,
            bundleId: "dev.parksihyoung.MyAiPet",
            deploymentTargets: .multiplatform(iOS: "27.2", macOS: "27.2", visionOS: "27.2"),
            infoPlist: nil,
            buildableFolders: ["MyAiPet"],
            dependencies: [
                .package(product: "Supabase"),
            ],
            settings: .settings(base: [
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
                "STRING_CATALOG_GENERATE_SYMBOLS": "YES",
                "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
                "SWIFT_EMIT_LOC_STRINGS": "YES",
                "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
                "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
                "SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY": "YES",
            ])
        ),
    ]
)
