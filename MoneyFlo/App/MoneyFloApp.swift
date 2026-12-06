import SwiftUI
import FirebaseCore

@main
struct MoneyFloApp: App {
    @State private var environment: AppEnvironment

    init() {
        let launchTheme = ProcessInfo.processInfo.environment["MONEYFLO_THEME"]
            .flatMap(ThemeID.init(rawValue:)) ?? AppThemeStore.loadSharedTheme()
        Theme.apply(launchTheme)

        // Preview every screen with rich dummy data:
        // SIMCTL_CHILD_MONEYFLO_DEMO=1 xcrun simctl launch ...
        if ProcessInfo.processInfo.environment["MONEYFLO_DEMO"] == "1" {
            _environment = State(initialValue: AppEnvironment.demo(isFirebaseConfigured: false))
            return
        }

        let configured = FirebaseSetup.configureIfAvailable()
        if configured {
            let environment = AppEnvironment.live()
            let session = LedgerSession(environment: environment)
            environment.session = session
            _environment = State(initialValue: environment)
        } else {
            _environment = State(initialValue: AppEnvironment.demo(isFirebaseConfigured: false))
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .tint(Theme.primary)
                .fontDesign(environment.themeID.isDark ? .default : .rounded)
        }
    }
}

enum FirebaseSetup {
    @discardableResult
    static func configureIfAvailable() -> Bool {
        if FirebaseApp.app() != nil { return true }
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path) else {
            return false
        }
        FirebaseApp.configure(options: options)
        return true
    }
}
