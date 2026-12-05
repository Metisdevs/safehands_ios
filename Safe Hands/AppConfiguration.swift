import Foundation

enum AppConfiguration {
    // Override with SAFEHANDS_API_BASE_URL in the Run scheme for staging.
    static var apiBaseURL: URL {
        let value = ProcessInfo.processInfo.environment["SAFEHANDS_API_BASE_URL"]
            ?? "https://d7bz6uldwyvll.cloudfront.net"
        return URL(string: value.hasSuffix("/") ? String(value.dropLast()) : value)!
    }

    static var serviceTimeZone: TimeZone {
        TimeZone(identifier: "America/New_York") ?? .current
    }

    static func serviceDate(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = serviceTimeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func date(fromServiceDate value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = serviceTimeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: value)
    }
}
