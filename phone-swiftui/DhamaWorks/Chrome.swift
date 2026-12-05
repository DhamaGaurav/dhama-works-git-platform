import SwiftUI

// The round back button from the Expo app's headers.
struct BackCircle: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("‹")
                .font(.system(size: 24))
                .foregroundStyle(Pal.ink)
                .padding(.top, -3)
                .frame(width: 36, height: 36)
                .background(Pal.card, in: Circle())
                .shadow(color: Pal.shadow.opacity(0.25), radius: 10, y: 4)
        }
        .accessibilityLabel("Back")
    }
}
