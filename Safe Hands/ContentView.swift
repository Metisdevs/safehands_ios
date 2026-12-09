import SwiftUI

struct ContentView: View {
    @StateObject private var session = SessionStore()

    var body: some View {
        Group {
            if session.isSignedIn {
                NavigationStack { PickupsView() }
            } else if session.isBusy && KeychainStore.load() != nil {
                ProgressView("Restoring your session…")
            } else {
                LoginView()
            }
        }
        .environmentObject(session)
        .task { await session.restore() }
        .tint(SafeHandsStyle.teal)
    }
}

enum SafeHandsStyle {
    static let teal = Color(red: 0.18, green: 0.47, blue: 0.59)
    static let ink = Color.primary
    static let muted = Color.secondary
    static let canvas = Color(uiColor: .systemGroupedBackground)
}

struct AppCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
