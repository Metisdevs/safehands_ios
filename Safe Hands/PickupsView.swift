import SwiftUI

struct PickupsView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var expanded: String?
    @State private var selected: DriverRide?
    @State private var outcome = "completed"
    @State private var inbound = false
    @Environment(\.colorScheme) private var colorScheme
    private var green: Color { colorScheme == .dark ? Color(red: 0.65, green: 0.79, blue: 0.59) : Color(red: 0.14, green: 0.24, blue: 0.14) }
    private var rides: [DriverRide] {
        session.rides.filter { $0.serviceDate == AppConfiguration.serviceDate() && ($0.serviceDirection == "home_inbound") == inbound }
    }
    private func closed(_ ride: DriverRide) -> Bool {
        ["completed", "canceled", "cancelled", "no_show", "missed_pickup", "expired"].contains(ride.status)
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("SafeHands").font(.title3.weight(.semibold)).foregroundStyle(green)
                    Spacer()
                    NavigationLink { DriverProfileView() } label: {
                        Text(session.user?.names.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined() ?? "")
                            .font(.headline).foregroundStyle(green).frame(width: 44, height: 44)
                            .background(green.opacity(0.09), in: Circle())
                    }
                }
                Text("Pickups").font(.largeTitle.bold())
                if session.isBusy { ProgressView("Loading pickups…") }
                if let error = session.errorMessage {
                    Text(error).font(.footnote).foregroundStyle(.red)
                    Button("Retry") { Task { await session.refresh() } }
                }
                Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day())).font(.title3)
                Menu {
                    Button("Morning pickups") { inbound = false }
                    Button("Return pickups") { inbound = true }
                } label: {
                    Text(inbound ? "Return pickups" : "Morning pickups").font(.subheadline.weight(.medium))
                        .padding(.horizontal, 16).padding(.vertical, 7).background(green.opacity(0.10), in: Capsule()).foregroundStyle(green)
                }
                Text("\(rides.filter { !closed($0) }.count) scheduled · \(rides.filter { closed($0) }.count) closed")
                ForEach(rides.filter { !closed($0) }) { ride in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(time(ride.scheduledPickupAt)).font(.title3.bold())
                            Spacer()
                            Label("Scheduled", systemImage: "circle.fill").font(.caption).foregroundStyle(.secondary)
                        }
                        Text(name(ride)).font(.title3.weight(.semibold))
                        Text(ride.pickupAddress?.display ?? "Pickup address unavailable").font(.subheadline)
                        HStack(alignment: .top) {
                            Text("To: \(ride.dropoffAddress?.display ?? "Destination unavailable")").font(.subheadline)
                            Spacer()
                            Button { withAnimation { expanded = expanded == ride.id ? nil : ride.id } } label: {
                                HStack { Text("Actions"); Image(systemName: expanded == ride.id ? "chevron.up" : "chevron.down") }
                                    .font(.subheadline).padding(.horizontal, 12).padding(.vertical, 6)
                                    .overlay(Capsule().stroke(.gray.opacity(0.3))).foregroundStyle(.primary)
                            }
                        }
                        if expanded == ride.id {
                            VStack(spacing: 0) {
                                action("Complete pickup", symbol: "checkmark.circle", color: .green, ride: ride, status: "completed")
                                Divider()
                                action("No show", symbol: "exclamationmark.circle", color: .orange, ride: ride, status: "no_show")
                                Divider()
                                action("Cancel pickup", symbol: "xmark.circle", color: .red, ride: ride, status: "canceled")
                            }.overlay(RoundedRectangle(cornerRadius: 12).stroke(.gray.opacity(0.25))).padding(.top, 5)
                        }
                    }.padding(16).overlay(RoundedRectangle(cornerRadius: 16).stroke(.gray.opacity(0.25)))
                }
                Divider().padding(.top, 12)
                HStack { Text("Closed rides").font(.headline); Spacer(); Text("\(rides.filter { closed($0) }.count)") }
                ForEach(rides.filter { closed($0) }) { ride in
                    let color: Color = ride.status == "completed" ? .green : ride.status == "no_show" ? .orange : .red
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(name(ride)).font(.headline)
                            Text("\(ride.status.replacingOccurrences(of: "_", with: " ").capitalized) · \(time(ride.scheduledPickupAt))").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: ride.status == "completed" ? "checkmark.circle" : ride.status == "no_show" ? "exclamationmark.circle" : "xmark.circle").font(.title2).foregroundStyle(color)
                    }.padding(14).overlay(RoundedRectangle(cornerRadius: 13).stroke(.gray.opacity(0.25)))
                        .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 3).fill(color.opacity(0.65)).frame(width: 4) }
                }
                if rides.isEmpty { Text("No pickups scheduled for this period.").foregroundStyle(.secondary).padding(.vertical, 24) }
            }.padding(20)
        }
        .background(Color(uiColor: .systemBackground))
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { await session.refresh() }
        .sheet(item: $selected) { ride in PickupConfirmation(ride: ride, passenger: name(ride), outcome: outcome) }
    }
    private func name(_ ride: DriverRide) -> String {
        ride.clientName ?? "Passenger"
    }
    private func time(_ value: String) -> String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = f.date(from: value) ?? ISO8601DateFormatter().date(from: value) else { return value }
        let display = DateFormatter(); display.timeZone = AppConfiguration.serviceTimeZone; display.dateFormat = "h:mm a"
        return display.string(from: date)
    }
    private func action(_ title: String, symbol: String, color: Color, ride: DriverRide, status: String) -> some View {
        Button { outcome = status; selected = ride } label: {
            HStack { Image(systemName: symbol).foregroundStyle(color); Text(title).foregroundStyle(.primary); Spacer() }.padding(10)
        }
    }
}

private struct PickupConfirmation: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    let ride: DriverRide
    let passenger: String
    let outcome: String
    @State private var note = ""
    @State private var reason = "Passenger requested"
    @State private var busy = false
    @State private var error: String?
    private var title: String { outcome == "completed" ? "Confirm pickup" : outcome == "no_show" ? "Confirm no show" : "Confirm cancellation" }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(passenger).font(.title.bold())
                Text(outcome == "completed" ? "Confirm this pickup?" : outcome == "no_show" ? "Mark this passenger as a no-show?" : "Cancel this pickup?").font(.title3)
                if outcome == "canceled" {
                    Picker("Reason (required)", selection: $reason) {
                        ForEach(["Passenger requested", "Transport unavailable", "Schedule changed", "Other"], id: \.self) { Text($0) }
                    }.pickerStyle(.menu)
                }
                if outcome != "completed" { TextField("Add a note (optional)", text: $note, axis: .vertical).lineLimit(3...5).padding(15).background(.gray.opacity(0.08), in: RoundedRectangle(cornerRadius: 14)) }
                if let error { Text(error).foregroundStyle(.red) }
                Button {
                    Task {
                        busy = true
                        session.errorMessage = nil
                        let fallback = outcome == "completed" ? "Pickup confirmed by driver" : outcome == "no_show" ? "Passenger did not show" : reason
                        await session.updateRide(ride, status: outcome, reason: note.isEmpty ? fallback : fallback + ": " + note)
                        busy = false
                        if let message = session.errorMessage { error = message } else { dismiss() }
                    }
                } label: {
                    Text(busy ? "Saving…" : title).font(.headline).frame(maxWidth: .infinity).padding(17).foregroundStyle(Color(uiColor: .systemBackground)).background(Color.primary, in: RoundedRectangle(cornerRadius: 14))
                }.disabled(busy)
                Button("Go back") { dismiss() }.font(.headline).foregroundStyle(.primary).frame(maxWidth: .infinity).disabled(busy)
            }.padding(24).padding(.top, 20)
        }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible).interactiveDismissDisabled(busy)
    }
}
