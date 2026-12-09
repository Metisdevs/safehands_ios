import Foundation

struct AuthTokens: Codable {
    let accessToken: String
    let refreshToken: String
    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
    }
}

struct BackendUser: Decodable {
    let id: String
    let email: String
    let names: String
    let isActive: Bool
    enum CodingKeys: String, CodingKey {
        case id, email, names
        case isActive = "is_active"
    }
}

struct DriverRecord: Decodable {
    let userID: String
    let names: String
    let email: String
    let driverNumber: String
    let licenseNumber: String?
    let licenseExpiresOn: String?
    let status: String
    enum CodingKeys: String, CodingKey {
        case names, email, status
        case userID = "user_id"
        case driverNumber = "driver_number"
        case licenseNumber = "license_number"
        case licenseExpiresOn = "license_expires_on"
    }
}

struct RideAddress: Decodable, Hashable {
    let addressLine1: String?
    let addressLine2: String?
    let city: String?
    let stateProvince: String?
    let zipCode: String?
    let countryCode: String?
    enum CodingKeys: String, CodingKey {
        case city
        case addressLine1 = "address_line_1"
        case addressLine2 = "address_line_2"
        case stateProvince = "state_province"
        case zipCode = "zip_code"
        case countryCode = "country_code"
    }
    var display: String {
        [addressLine1, addressLine2, city, stateProvince, zipCode, countryCode]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}

struct DriverRide: Decodable, Identifiable, Hashable {
    let clientName: String?
    let id: String
    let clientID: String
    let serviceDate: String
    let serviceDirection: String?
    let scheduledPickupAt: String
    let expectedDropoffAt: String?
    let status: String
    let instructions: String?
    let pickupAddress: RideAddress?
    let dropoffAddress: RideAddress?
    let pickedUpAt: String?
    let droppedOffAt: String?
    enum CodingKeys: String, CodingKey {
        case id, status, instructions
        case clientName = "client_name"
        case clientID = "client_id"
        case serviceDate = "service_date"
        case serviceDirection = "service_direction"
        case scheduledPickupAt = "scheduled_pickup_at"
        case expectedDropoffAt = "expected_dropoff_at"
        case pickupAddress = "pickup_address"
        case dropoffAddress = "dropoff_address"
        case pickedUpAt = "picked_up_at"
        case droppedOffAt = "dropped_off_at"
    }
}

struct DriverRun: Decodable, Identifiable {
    let id: String
    let routeID: String?
    let driverID: String?
    let serviceDate: String?
    let vehicleID: String?
    enum CodingKeys: String, CodingKey {
        case id
        case routeID = "route_id"
        case driverID = "driver_id"
        case serviceDate = "service_date"
        case vehicleID = "vehicle_id"
    }
}

struct FleetVehicle: Decodable, Identifiable {
    let id: String
    let vehicleNumber: String?
    let registrationNumber: String?
    let make: String?
    let model: String?
    let year: Int?
    let color: String?
    let passengerCapacity: Int?
    let status: String?
    enum CodingKeys: String, CodingKey {
        case id, make, model, year, color, status
        case vehicleNumber = "vehicle_number"
        case registrationNumber = "registration_number"
        case passengerCapacity = "passenger_capacity"
    }
}

struct RideOutcome: Encodable {
    let status: String
    let reason: String
    enum CodingKeys: String, CodingKey { case status, reason }
}

struct IncidentReport: Encodable {
    let description: String
}

struct IncidentAcknowledgement: Decodable { let id: String }

struct VehicleIncidentReport: Encodable { let description: String }

struct APIErrorBody: Decodable {
    let detail: String?
}

enum SafeHandsError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        if case let .message(value) = self { return value }
        return nil
    }
}
