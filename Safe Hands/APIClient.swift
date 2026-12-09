import Foundation

@MainActor
final class APIClient {
    private let session: URLSession
    private var tokens: AuthTokens?
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init(session: URLSession = .shared) {
        self.session = session
        self.tokens = KeychainStore.load()
    }

    func signIn(email: String, password: String) async throws -> BackendUser {
        let tokens: AuthTokens = try await send(
            path: "/user/login",
            method: "POST",
            bodyData: try encoder.encode(LoginBody(email: email, password: password)),
            authenticated: false
        )
        try KeychainStore.save(tokens)
        self.tokens = tokens
        do {
            let user: BackendUser = try await send(path: "/user/me")
            guard user.isActive else { throw SafeHandsError.message("Your account is inactive.") }
            let claims = decodeClaims(tokens.accessToken)
            let roles = [claims["role"] as? String].compactMap { $0 }
                + (claims["roles"] as? [String] ?? [])
            guard roles.contains("driver") else {
                throw SafeHandsError.message("This account does not have driver access.")
            }
            return user
        } catch {
            signOut()
            throw error
        }
    }

    func restoreSession() async throws -> BackendUser {
        guard tokens != nil else { throw SafeHandsError.message("Please sign in.") }
        let user: BackendUser = try await send(path: "/user/me")
        guard user.isActive else { signOut(); throw SafeHandsError.message("Your account is inactive.") }
        return user
    }

    func assignedRides() async throws -> [DriverRide] {
        var rides: [DriverRide] = []
        var offset = 0
        while true {
            let page: [DriverRide] = try await send(path: "/drivers/list_assigned_rides?limit=100&offset=\(offset)")
            rides.append(contentsOf: page)
            if page.count < 100 { return rides }
            offset += 100
        }
    }

    func driverRecord() async throws -> [DriverRecord] {
        try await send(path: "/drivers/list_drivers?limit=100&offset=0")
    }

    func driverRuns() async throws -> [DriverRun] {
        try await send(path: "/drivers/list_route_runs?limit=100&offset=0")
    }

    func vehicle(id: String) async throws -> FleetVehicle {
        try await send(path: "/vehicles/get_vehicle/\(id)")
    }

    func changeRideStatus(id: String, status: String, reason: String) async throws {
        let _: DriverRide = try await send(
            path: "/drivers/change_ride_status/\(id)",
            method: "POST",
            bodyData: try encoder.encode(RideOutcome(status: status, reason: reason))
        )
    }

    func reportDriverIncident(driverID: String, description: String) async throws {
        let _: IncidentAcknowledgement = try await send(
            path: "/drivers/report_driver_incident/\(driverID)",
            method: "POST",
            bodyData: try encoder.encode(IncidentReport(description: description))
        )
    }

    func sendRideIncident(rideID: String, description: String) async throws {
        let _: IncidentAcknowledgement = try await send(
            path: "/drivers/report_client_incident/\(rideID)",
            method: "POST",
            bodyData: try encoder.encode(IncidentReport(description: description))
        )
    }

    func reportVehicleIncident(vehicleID: String, description: String) async throws {
        let _: IncidentAcknowledgement = try await send(
            path: "/vehicles/report_vehicle_incident/\(vehicleID)",
            method: "POST",
            bodyData: try encoder.encode(VehicleIncidentReport(description: description))
        )
    }

    func signOut() {
        tokens = nil
        KeychainStore.clear()
    }

    private func send<T: Decodable>(
        path: String,
        method: String = "GET",
        bodyData: Data? = nil,
        authenticated: Bool = true,
        retrying: Bool = false
    ) async throws -> T {
        guard let url = URL(string: path, relativeTo: AppConfiguration.apiBaseURL)?.absoluteURL else {
            throw SafeHandsError.message("Invalid API URL.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let bodyData {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = bodyData
        }
        if authenticated, let token = tokens?.accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw SafeHandsError.message("The server returned an invalid response.")
        }
        if response.statusCode == 401, authenticated, !retrying,
           let refreshToken = tokens?.refreshToken {
            do {
                let renewed: AuthTokens = try await send(
                    path: "/user/refresh",
                    method: "POST",
                    bodyData: try encoder.encode(RefreshBody(refreshToken: refreshToken)),
                    authenticated: false,
                    retrying: true
                )
                try KeychainStore.save(renewed)
                tokens = renewed
                return try await send(path: path, method: method, bodyData: bodyData, authenticated: authenticated, retrying: true)
            } catch {
                signOut()
                throw SafeHandsError.message("Your session expired. Sign in again.")
            }
        }
        guard (200..<300).contains(response.statusCode) else {
            let apiError = try? decoder.decode(APIErrorBody.self, from: data)
            let message = apiError?.detail ?? String(data: data, encoding: .utf8) ?? "Request failed."
            throw SafeHandsError.message(message)
        }
        return try decoder.decode(T.self, from: data)
    }

    private func decodeClaims(_ token: String) -> [String: Any] {
        let parts = token.split(separator: ".")
        guard parts.count > 1 else { return [:] }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return value
    }
}

private struct LoginBody: Encodable { let email: String; let password: String }
private struct RefreshBody: Encodable {
    let refreshToken: String
    enum CodingKeys: String, CodingKey { case refreshToken = "refresh_token" }
}
