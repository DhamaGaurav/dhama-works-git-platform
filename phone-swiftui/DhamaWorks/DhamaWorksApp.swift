import SwiftUI

@main
struct DhamaWorksApp: App {
    @StateObject private var app = AppState()
    // "system" follows the phone; "light" and "dark" override it from Settings.
    @AppStorage("appearance") private var appearance = "system"

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .tint(Pal.accent)
                .preferredColorScheme(scheme)
        }
    }

    private var scheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
