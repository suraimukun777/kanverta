import SwiftUI

struct HelpView: View {
    @State private var searchText = ""

    private struct HelpSection: Identifiable {
        let id = UUID()
        let titleKey: String
        let bodyKey: String
        let icon: String
    }

    private let sections: [HelpSection] = [
        HelpSection(titleKey: "help.conversion.title", bodyKey: "help.conversion.body", icon: "coloncurrencysign.arrow.trianglehead.counterclockwise.rotate.90"),
        HelpSection(titleKey: "help.formula.title", bodyKey: "help.formula.body", icon: "function"),
        HelpSection(titleKey: "help.camera.title", bodyKey: "help.camera.body", icon: "camera.viewfinder"),
        HelpSection(titleKey: "help.chart.title", bodyKey: "help.chart.body", icon: "chart.line.uptrend.xyaxis"),
        HelpSection(titleKey: "help.alerts.title", bodyKey: "help.alerts.body", icon: "bell.badge"),
        HelpSection(titleKey: "help.favorites.title", bodyKey: "help.favorites.body", icon: "star"),
        HelpSection(titleKey: "help.history.title", bodyKey: "help.history.body", icon: "clock.arrow.circlepath"),
        HelpSection(titleKey: "help.travel.title", bodyKey: "help.travel.body", icon: "airplane.departure"),
        HelpSection(titleKey: "help.widgets.title", bodyKey: "help.widgets.body", icon: "rectangle.3.group"),
        HelpSection(titleKey: "help.gps.title", bodyKey: "help.gps.body", icon: "location"),
        HelpSection(titleKey: "help.offline.title", bodyKey: "help.offline.body", icon: "wifi.slash"),
    ]

    private var filteredSections: [HelpSection] {
        guard !searchText.isEmpty else { return sections }
        let query = searchText.lowercased()
        return sections.filter {
            String(localized: String.LocalizationValue($0.titleKey)).lowercased().contains(query) ||
            String(localized: String.LocalizationValue($0.bodyKey)).lowercased().contains(query)
        }
    }

    var body: some View {
        List {
            ForEach(filteredSections) { section in
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(String(localized: String.LocalizationValue(section.bodyKey)))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Label(String(localized: String.LocalizationValue(section.titleKey)), systemImage: section.icon)
                }
            }
        }
        .searchable(text: $searchText, prompt: String(localized: "help.searchPrompt"))
        .navigationTitle(String(localized: "help.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

}
