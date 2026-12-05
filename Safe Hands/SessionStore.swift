import Foundation
import Combine

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var user: BackendUser?
    @Published private(set) var rides: [DriverRide] = []
    @Published private(set) var vehicle: FleetVehicle?
    @Published private(set) var driver: DriverRecord?
    @Published var isBusy = false
    @Published var errorMessage: String?

    let api = APIClient()

    var isSignedIn: Bool { user != nil }

    func restore() async {
        guard KeychainStore.load() != nil else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            user = try await api.restoreSession()
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
            api.signOut()
            user = nil
        }
    }

    func signIn(email: String, password: String) async {
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            user = try await api.signIn(email: email, password: password)
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refresh() async {
        guard user != nil else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            async let fetchedRides = api.assignedRides()
            async let drivers = api.driverRecord()
            async let runs = api.driverRuns()
            rides = try await fetchedRides.sorted { $0.scheduledPickupAt < $1.scheduledPickupAt }
            let driverList = try await drivers
            driver = driverList.first { $0.userID == user?.id }
            let assignedRuns = try await runs
            let relevantRuns = assignedRuns
                .filter { $0.driverID == user?.id }
                .sorted { ($0.serviceDate ?? "") < ($1.serviceDate ?? "") }
            vehicle = nil
            if let vehicleID = relevantRuns.compactMap(\.vehicleID).first {
                vehicle = try await api.vehicle(id: vehicleID)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateRide(_ ride: DriverRide, status: String, reason: String) async {
        do {
            try await api.changeRideStatus(id: ride.id, status: status, reason: reason)
            await refresh()
        } catch { errorMessage = error.localizedDescription }
    }

    func reportIncident(_ description: String) async throws {
        guard let user else { return }
        try await api.reportDriverIncident(driverID: user.id, description: description)
    }

    func signOut() {
        api.signOut()
        user = nil
        rides = []
        vehicle = nil
        driver = nil
    }
}
