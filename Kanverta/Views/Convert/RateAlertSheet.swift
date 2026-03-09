import SwiftUI
import SwiftData

struct RateAlertSheet: View {
    let fromCurrency: String
    let toCurrency: String

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \RateAlert.createdAt, order: .reverse)
    private var allAlerts: [RateAlert]

    @State private var isAddingAlert = false
    @State private var targetRateText = ""
    @State private var selectedDirection: AlertDirection = .above
    @State private var notificationGranted = false

    private let alertService = RateAlertService()

    private var filteredAlerts: [RateAlert] {
        allAlerts.filter {
            $0.fromCurrency == fromCurrency && $0.toCurrency == toCurrency
        }
    }

    private var otherAlerts: [RateAlert] {
        allAlerts.filter {
            $0.fromCurrency != fromCurrency || $0.toCurrency != toCurrency
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                if isAddingAlert {
                    addAlertSection
                }

                if !filteredAlerts.isEmpty {
                    Section(String(localized: "alerts.currentPair \(fromCurrency) \(toCurrency)")) {
                        ForEach(filteredAlerts) { alert in
                            alertRow(alert)
                        }
                        .onDelete { offsets in
                            deleteAlerts(from: filteredAlerts, at: offsets)
                        }
                    }
                }

                if !otherAlerts.isEmpty {
                    Section(String(localized: "alerts.otherPairs")) {
                        ForEach(otherAlerts) { alert in
                            alertRow(alert)
                        }
                        .onDelete { offsets in
                            deleteAlerts(from: otherAlerts, at: offsets)
                        }
                    }
                }

                if allAlerts.isEmpty && !isAddingAlert {
                    Section {
                        EmptyStateView(
                            icon: "bell.slash",
                            title: String(localized: "alerts.empty.title"),
                            description: String(localized: "alerts.empty.description"),
                            actionTitle: String(localized: "alerts.addAlert"),
                            action: { withAnimation { isAddingAlert = true } }
                        )
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                    }
                }
            }
            .navigationTitle(String(localized: "nav.rateAlerts"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if allAlerts.count < AppConstants.Limits.maxAlerts {
                        Button {
                            withAnimation { isAddingAlert.toggle() }
                        } label: {
                            Image(systemName: isAddingAlert ? "xmark.circle.fill" : "plus.circle.fill")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "button.done")) { dismiss() }
                }
            }
        }
        .task {
            notificationGranted = await alertService.requestNotificationPermission()
        }
    }

    // MARK: - Add Alert Form

    private var addAlertSection: some View {
        Section(String(localized: "alerts.newAlert")) {
            HStack {
                Text(String(localized: "alerts.pair"))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(fromCurrency)/\(toCurrency)")
                    .fontWeight(.medium)
            }

            HStack {
                Text(String(localized: "alerts.targetRate"))
                    .foregroundStyle(.secondary)
                Spacer()
                TextField("0.0000", text: $targetRateText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 140)
            }

            Picker(String(localized: "alerts.direction"), selection: $selectedDirection) {
                Label(String(localized: "alerts.above"), systemImage: "arrow.up.right")
                    .tag(AlertDirection.above)
                Label(String(localized: "alerts.below"), systemImage: "arrow.down.right")
                    .tag(AlertDirection.below)
            }
            .pickerStyle(.segmented)

            Button {
                addAlert()
            } label: {
                HStack {
                    Spacer()
                    Label(String(localized: "alerts.createAlert"), systemImage: "bell.badge")
                        .fontWeight(.semibold)
                    Spacer()
                }
            }
            .disabled(Double(targetRateText) == nil)
            .tint(Color.kanvertaAccent)

            if !notificationGranted {
                Label(String(localized: "alerts.notificationHint"), systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Alert Row

    private func alertRow(_ alert: RateAlert) -> some View {
        HStack(spacing: 12) {
            // Direction indicator
            Image(systemName: alert.direction == .above ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                .font(.title3)
                .foregroundStyle(alert.direction == .above ? Color.kanvertaSuccess : Color.kanvertaError)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(alert.fromCurrency)/\(alert.toCurrency)")
                    .font(.subheadline.weight(.semibold))

                Text("\(alert.direction == .above ? String(localized: "alerts.above") : String(localized: "alerts.below")) \(String(format: "%.4f", alert.targetRate))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if alert.wasTriggered {
                Button {
                    alert.wasTriggered = false
                    alert.triggeredAt = nil
                    alert.isActive = true
                } label: {
                    Label(String(localized: "alerts.reset"), systemImage: "arrow.counterclockwise.circle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.kanvertaAccent)
                }
                .buttonStyle(.plain)
            } else if alert.isActive {
                Circle()
                    .fill(Color.kanvertaAccent)
                    .frame(width: 8, height: 8)
            } else {
                Text(String(localized: "alerts.inactive"))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 2)
        .opacity(alert.wasTriggered ? 0.6 : (alert.isActive ? 1.0 : 0.5))
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                modelContext.delete(alert)
            } label: {
                Label("Delete", systemImage: "trash")
            }

            Button {
                alert.isActive.toggle()
            } label: {
                Label(
                    alert.isActive ? "Pause" : "Resume",
                    systemImage: alert.isActive ? "pause.circle" : "play.circle"
                )
            }
            .tint(Color.kanvertaAmber)
        }
    }

    // MARK: - Actions

    private func addAlert() {
        guard let rate = Double(targetRateText) else { return }

        let alert = RateAlert(
            from: fromCurrency,
            to: toCurrency,
            targetRate: rate,
            direction: selectedDirection
        )
        modelContext.insert(alert)

        withAnimation {
            targetRateText = ""
            isAddingAlert = false
        }
    }

    private func deleteAlerts(from source: [RateAlert], at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(source[index])
        }
    }
}

#Preview {
    RateAlertSheet(fromCurrency: "USD", toCurrency: "JPY")
        .modelContainer(for: [RateAlert.self])
}
