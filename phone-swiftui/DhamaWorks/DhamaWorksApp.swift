import SwiftUI

@main
struct DhamaWorksApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ReposView()
            }
            .tint(Pal.accent)
        }
    }
}
