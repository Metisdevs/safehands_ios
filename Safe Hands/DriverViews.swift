import SwiftUI

struct DriverHomeView: View {
    @EnvironmentObject private var session: SessionStore
    private var today: String { AppConfiguration.serviceDate() }
    private var todaysRides: [DriverRide] { session.rides.filter { $0.serviceDate == today } }
    private var nextRide: DriverRide? {
        session.rides.first { $0.serviceDate >= today && !RideStatus.isFinished($0.status) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                        .font(.subheadline.weight(.medium)).foregroundStyle(SafeHandsStyle.muted)
                    Text("Good day, \(session.user?.names.split(separator: " ").first.map(String.init) ?? "Driver")")
                        .font(.largeTitle.bold()).foregroundStyle(SafeHandsStyle.ink)
                    Text("Your journeys, all in one place.")
                        .foregroundStyle(SafeHandsStyle.muted)
                }

                HStack(spacing: 12) {
                    MetricCard(value: "\(todaysRides.count)", label: "Today", symbol: "calendar")
                    MetricCard(value: "\(session.rides.filter { $0.status == "completed" }.count)", label: "Completed", symbol: "checkmark.circle")
                    MetricCard(value: session.vehicle?.registrationNumber ?? "—", label: "Vehicle", symbol: "car")
                }

                if let nextRide {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(nextRide.serviceDate == today ? "NEXT RIDE" : "UPCOMING RIDE")
                                .font(.caption.weight(.bold)).tracking(1.1).foregroundStyle(SafeHandsStyle.teal)
                            Spacer()
                            StatusPill(status: nextRide.status)
                        }
                        Text(nextRide.serviceDirection?.displayDirection ?? "Scheduled ride")
                            .font(.title3.bold()).foregroundStyle(SafeHandsStyle.ink)
                        Label(nextRide.scheduledPickupAt.safeTime, systemImage: "clock")
                            .font(.subheadline.weight(.semibold))
                        AddressLine(title: "Pickup", address: nextRide.pickupAddress?.display ?? "Address unavailable", symbol: "mappin.and.ellipse")
                        AddressLine(title: "Drop-off", address: nextRide.dropoffAddress?.display ?? "Address unavailable", symbol: "arrow.turn.down.right")
                        NavigationLink(value: nextRide) {
                            Text("View ride details")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity).padding(.vertical, 11)
                                .background(SafeHandsStyle.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(17)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                } else {
                    AppCard {
                        Label("A clear schedule", systemImage: "checkmark.seal.fill")
                            .font(.headline).foregroundStyle(SafeHandsStyle.teal)
                        Text("You don’t have any upcoming rides.")
                            .font(.subheadline).foregroundStyle(SafeHandsStyle.muted).padding(.top, 5)
                    }
                }

                HStack {
                    Text("Today’s rides").font(.title3.bold())
                    Spacer()
                    Text("\(todaysRides.count)").foregroundStyle(SafeHandsStyle.muted)
                }
                if todaysRides.isEmpty {
                    Text("No rides scheduled for today.")
                        .font(.subheadline).foregroundStyle(SafeHandsStyle.muted)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                } else {
                    ForEach(todaysRides) { ride in
                        NavigationLink(value: ride) { RideSummaryRow(ride: ride) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
        .background(SafeHandsStyle.canvas)
        .navigationTitle("Safe Hands")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { Task { await session.refresh() } } label: { Image(systemName: "arrow.clockwise") }
                    .accessibilityLabel("Refresh")
            }
        }
        .navigationDestination(for: DriverRide.self) { RideDetailView(ride: $0) }
        .refreshable { await session.refresh() }
        .errorAlert(message: $session.errorMessage)
    }
}

struct TripsView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var filter = TripFilter.today
    @State private var dateFilter = ""

    private var filtered: [DriverRide] {
        let today = AppConfiguration.serviceDate()
        return session.rides.filter { ride in
            let periodMatches: Bool
            switch filter {
            case .today: periodMatches = ride.serviceDate == today
            case .upcoming: periodMatches = ride.serviceDate > today
            case .completed: periodMatches = ride.status == "completed"
            case .history: periodMatches = ride.serviceDate < today || RideStatus.isFinished(ride.status)
            }
            return periodMatches && (dateFilter.isEmpty || ride.serviceDate == dateFilter)
        }.sorted {
            filter == .history || filter == .completed
                ? $0.scheduledPickupAt > $1.scheduledPickupAt
                : $0.scheduledPickupAt < $1.scheduledPickupAt
        }
    }

    var body: some View {
        List {
            Section {
                Picker("Trip period", selection: $filter) {
                    ForEach(TripFilter.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                DatePicker("Filter by date", selection: Binding(
                    get: { AppConfiguration.date(fromServiceDate: dateFilter) ?? Date() },
                    set: { dateFilter = AppConfiguration.serviceDate($0) }
                ), displayedComponents: .date)
                if !dateFilter.isEmpty {
                    Button("Clear date filter", role: .destructive) { dateFilter = "" }
                }
            }
            Section("\(filtered.count) trips") {
                if filtered.isEmpty {
                    NativeEmptyState(title: "No trips found", detail: "Try another trip period or date.", symbol: "map")
                } else {
                    ForEach(filtered) { ride in
                        NavigationLink(value: ride) { RideSummaryRow(ride: ride) }
                    }
                }
            }
        }
        .navigationTitle("Trips")
        .navigationDestination(for: DriverRide.self) { RideDetailView(ride: $0) }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { Task { await session.refresh() } } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .refreshable { await session.refresh() }
        .errorAlert(message: $session.errorMessage)
    }
}

struct RideDetailView: View {
    @EnvironmentObject private var session: SessionStore
    let ride: DriverRide
    @State private var showActions = false
    @State private var actionBusy = false
    @State private var showReason = false
    @State private var requestedStatus: String?
    @State private var outcomeReason = ""
    @State private var showIncident = false
    @State private var incidentText = ""
    @State private var localError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppCard {
                    HStack { Text(ride.serviceDirection?.displayDirection ?? "Ride").font(.title2.bold()); Spacer(); StatusPill(status: ride.status) }
                    Label(ride.serviceDate.safeLongDate, systemImage: "calendar")
                        .padding(.top, 13)
                    Label(ride.scheduledPickupAt.safeDateTime, systemImage: "clock")
                    AddressLine(title: "Pickup", address: ride.pickupAddress?.display ?? "Address unavailable", symbol: "mappin.and.ellipse")
                    AddressLine(title: "Drop-off", address: ride.dropoffAddress?.display ?? "Address unavailable", symbol: "arrow.turn.down.right")
                }
                if let instructions = ride.instructions, !instructions.isEmpty {
                    AppCard {
                        Text("Pickup instructions").font(.headline)
                        Text(instructions).font(.body).foregroundStyle(SafeHandsStyle.muted).padding(.top, 4)
                    }
                }
                if !RideStatus.isFinished(ride.status) {
                    Button { showActions = true } label: {
                        Label("Update ride status", systemImage: "checkmark.circle")
                            .font(.headline).frame(maxWidth: .infinity).padding(15)
                    }
                    .buttonStyle(.borderedProminent)
                    .confirmationDialog("Update ride", isPresented: $showActions, titleVisibility: .visible) {
                        if ride.status == "scheduled" || ride.status == "in_progress" {
                            Button("Mark completed") { startOutcome("completed") }
                            Button("Report no-show", role: .destructive) { startOutcome("no_show") }
                            Button("Report missed pickup", role: .destructive) { startOutcome("missed_pickup") }
                        }
                        Button("Cancel", role: .cancel) { }
                    }
                    .disabled(actionBusy)
                    Button("Report a ride issue") { showIncident = true }
                        .frame(maxWidth: .infinity).buttonStyle(.bordered)
                }
                if let localError { Text(localError).font(.footnote).foregroundStyle(.red) }
            }
            .padding(20)
        }
        .background(SafeHandsStyle.canvas)
        .navigationTitle("Ride details")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showIncident) {
            NavigationStack {
                Form {
                    Section("Describe the issue") {
                        TextEditor(text: $incidentText).frame(minHeight: 130)
                    }
                    Button("Submit incident") {
                        Task {
                            do {
                                try await session.api.sendRideIncident(rideID: ride.id, description: incidentText)
                                showIncident = false
                            } catch { localError = error.localizedDescription }
                        }
                    }
                    .disabled(incidentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .navigationTitle("Report ride issue")
                .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Close") { showIncident = false } } }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showReason) {
            NavigationStack {
                Form {
                    Section("Why are you updating this ride?") {
                        TextEditor(text: $outcomeReason).frame(minHeight: 110)
                    }
                    Button(actionLabel) {
                        guard let requestedStatus else { return }
                        Task { await update(requestedStatus, reason: outcomeReason) }
                    }
                    .disabled(actionBusy || outcomeReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .navigationTitle("Ride update")
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Cancel") { showReason = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var actionLabel: String {
        switch requestedStatus {
        case "completed": "Complete ride"
        case "no_show": "Report no-show"
        case "missed_pickup": "Report missed pickup"
        default: "Save update"
        }
    }

    private func startOutcome(_ status: String) {
        requestedStatus = status
        outcomeReason = ""
        showReason = true
    }

    private func update(_ status: String, reason: String) async {
        actionBusy = true
        defer { actionBusy = false }
        await session.updateRide(ride, status: status, reason: reason.trimmingCharacters(in: .whitespacesAndNewlines))
        if let error = session.errorMessage {
            localError = error
        } else {
            showReason = false
        }
    }
}

struct VehicleView: View {
    @EnvironmentObject private var session: SessionStore
    var body: some View {
        Group {
            if let vehicle = session.vehicle {
                List {
                    Section {
                        HStack(spacing: 16) {
                            Image(systemName: "car.side.fill")
                                .font(.system(size: 34)).foregroundStyle(SafeHandsStyle.teal)
                                .frame(width: 64, height: 64)
                                .background(SafeHandsStyle.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(vehicle.registrationNumber ?? vehicle.vehicleNumber ?? "Assigned vehicle").font(.headline)
                                Text([vehicle.make, vehicle.model].compactMap { $0 }.joined(separator: " "))
                                    .font(.subheadline).foregroundStyle(SafeHandsStyle.muted)
                            }
                        }.padding(.vertical, 8)
                    }
                    Section("Vehicle information") {
                        InfoRow(label: "Status", value: vehicle.status?.replacingOccurrences(of: "_", with: " ").capitalized ?? "Assigned")
                        if let year = vehicle.year { InfoRow(label: "Year", value: String(year)) }
                        if let color = vehicle.color, !color.isEmpty { InfoRow(label: "Color", value: color) }
                        if let capacity = vehicle.passengerCapacity { InfoRow(label: "Passenger capacity", value: "\(capacity)") }
                    }
                }
            } else {
                NativeEmptyState(title: "No vehicle assigned", detail: "Your assigned vehicle will appear here.", symbol: "car.side")
            }
        }
        .navigationTitle("Vehicle")
        .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button { Task { await session.refresh() } } label: { Image(systemName: "arrow.clockwise") } } }
        .refreshable { await session.refresh() }
        .errorAlert(message: $session.errorMessage)
    }
}

struct DriverProfileView: View {
    @EnvironmentObject private var session: SessionStore
    @AppStorage("safehand.driver.notifications") private var notificationsEnabled = true
    @State private var showIncident = false
    @State private var incidentText = ""
    @State private var error: String?
    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image(systemName: "person.crop.circle.fill")
                        .resizable().frame(width: 76, height: 76).foregroundStyle(SafeHandsStyle.teal)
                    Text(session.user?.names ?? "Driver").font(.title2.bold())
                    Text(session.user?.email ?? "").font(.subheadline).foregroundStyle(SafeHandsStyle.muted)
                }.frame(maxWidth: .infinity).padding(.vertical, 16)
            }
            Section("My information") {
                if let driver = session.driver {
                    InfoRow(label: "Driver number", value: driver.driverNumber)
                    InfoRow(label: "License", value: driver.licenseNumber ?? "Not provided")
                    InfoRow(label: "License expiry", value: driver.licenseExpiresOn ?? "Not provided")
                }
                InfoRow(label: "Assigned vehicle", value: session.vehicle?.registrationNumber ?? "Unassigned")
            }
            Section("Preferences") {
                Toggle("In-app notifications", isOn: $notificationsEnabled)
                Text("Push notifications require backend support.")
                    .font(.footnote).foregroundStyle(SafeHandsStyle.muted)
            }
            Section("Help & support") {
                Text("For vehicle, pickup, or account assistance, contact your Safe Hands operations administrator.")
                    .font(.subheadline).foregroundStyle(SafeHandsStyle.muted)
            }
            Section {
                Button { showIncident = true } label: { Label("Report driver incident", systemImage: "exclamationmark.bubble") }
                Button(role: .destructive) { session.signOut() } label: { Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right") }
            }
            if let error { Section { Text(error).foregroundStyle(.red) } }
        }
        .navigationTitle("Profile")
        .sheet(isPresented: $showIncident) {
            NavigationStack {
                Form {
                    Section("Describe the incident") { TextEditor(text: $incidentText).frame(minHeight: 130) }
                    Button("Submit report") {
                        Task {
                            do {
                                try await session.reportIncident(incidentText)
                                showIncident = false
                                incidentText = ""
                            } catch { self.error = error.localizedDescription }
                        }
                    }
                    .disabled(incidentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .navigationTitle("Driver incident")
                .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Close") { showIncident = false } } }
            }
            .presentationDetents([.medium, .large])
        }
        .refreshable { await session.refresh() }
    }
}

private struct MetricCard: View {
    let value: String
    let label: String
    let symbol: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(SafeHandsStyle.teal)
            Text(value).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
            Text(label).font(.caption).foregroundStyle(SafeHandsStyle.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 15))
    }
}

struct RideSummaryRow: View {
    let ride: DriverRide
    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(ride.scheduledPickupAt.safeTime).font(.headline.monospacedDigit())
                Text(ride.serviceDate.safeShortDate).font(.caption).foregroundStyle(SafeHandsStyle.muted)
            }
            .frame(width: 62)
            VStack(alignment: .leading, spacing: 5) {
                Text(ride.serviceDirection?.displayDirection ?? "Scheduled ride")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(SafeHandsStyle.ink)
                Text(ride.pickupAddress?.display ?? "Pickup address unavailable")
                    .font(.caption).foregroundStyle(SafeHandsStyle.muted).lineLimit(2)
            }
            Spacer(minLength: 2)
            StatusPill(status: ride.status)
        }
        .padding(13)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 15))
    }
}

private struct AddressLine: View {
    let title: String
    let address: String
    let symbol: String
    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: symbol).foregroundStyle(SafeHandsStyle.teal).frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(SafeHandsStyle.muted)
                Text(address).font(.subheadline).foregroundStyle(SafeHandsStyle.ink)
            }
        }.padding(.top, 8)
    }
}

private struct StatusPill: View {
    let status: String
    var body: some View {
        Text(status.replacingOccurrences(of: "_", with: " ").capitalized)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 9).padding(.vertical, 5)
            .foregroundStyle(status == "completed" ? .green : SafeHandsStyle.teal)
            .background((status == "completed" ? Color.green : SafeHandsStyle.teal).opacity(0.1), in: Capsule())
    }
}

private struct InfoRow: View {
    let label: String
    let value: String
    var body: some View { HStack { Text(label); Spacer(); Text(value).foregroundStyle(SafeHandsStyle.muted).multilineTextAlignment(.trailing) } }
}

private struct NativeEmptyState: View {
    let title: String
    let detail: String
    let symbol: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 30)).foregroundStyle(SafeHandsStyle.teal)
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(SafeHandsStyle.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 28)
    }
}

private enum TripFilter: String, CaseIterable, Identifiable {
    case today, upcoming, completed, history
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

private enum RideStatus {
    static func isFinished(_ status: String) -> Bool {
        ["completed", "canceled", "cancelled", "no_show", "missed_pickup", "expired"].contains(status)
    }
}

private extension String {
    var displayDirection: String {
        switch self {
        case "home_outbound": "Home outbound"
        case "home_inbound": "Home inbound"
        default: replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
    var safeTime: String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: self) ?? ISO8601DateFormatter.withFractional.date(from: self) else { return self.count >= 16 ? String(self.dropFirst(11).prefix(5)) : self }
        return date.formatted(date: .omitted, time: .shortened)
    }
    var safeDateTime: String {
        guard let date = ISO8601DateFormatter.withFractional.date(from: self) ?? ISO8601DateFormatter().date(from: self) else { return self }
        return date.formatted(date: .long, time: .shortened)
    }
    var safeShortDate: String {
        guard let date = AppConfiguration.date(fromServiceDate: self) else { return self }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
    var safeLongDate: String {
        guard let date = AppConfiguration.date(fromServiceDate: self) else { return self }
        return date.formatted(date: .complete, time: .omitted)
    }
}

private extension ISO8601DateFormatter {
    static let safeDate: ISO8601DateFormatter = {
        let value = ISO8601DateFormatter()
        value.formatOptions = [.withFullDate]
        return value
    }()
    static let withFractional: ISO8601DateFormatter = {
        let value = ISO8601DateFormatter()
        value.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return value
    }()
}

private extension View {
    func errorAlert(message: Binding<String?>) -> some View {
        alert("Safe Hands", isPresented: Binding(
            get: { message.wrappedValue != nil },
            set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("OK") { message.wrappedValue = nil }
        } message: { Text(message.wrappedValue ?? "Something went wrong.") }
    }
}
