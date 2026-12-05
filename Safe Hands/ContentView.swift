import SwiftUI

struct ContentView: View {
    @StateObject private var session = SessionStore()

    var body: some View {
        Group {
            if session.isSignedIn {
                DriverTabView()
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

struct DriverTabView: View {
    var body: some View {
        TabView {
            NavigationStack { DriverHomeView() }
                .tabItem { Label("Home", systemImage: "house.fill") }
            NavigationStack { TripsView() }
                .tabItem { Label("Trips", systemImage: "map.fill") }
            NavigationStack { VehicleView() }
                .tabItem { Label("Vehicle", systemImage: "car.fill") }
            NavigationStack { DriverProfileView() }
                .tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
        }
        // Keep the system tab bar so iOS supplies its native Liquid Glass treatment.
    }
}

enum SafeHandsStyle {
    static let teal = Color(red: 0.18, green: 0.47, blue: 0.59)
    static let ink = Color(red: 0.09, green: 0.16, blue: 0.23)
    static let muted = Color(red: 0.40, green: 0.47, blue: 0.55)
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
