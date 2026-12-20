import SwiftUI
import WidgetKit

enum AppAppearance: String, CaseIterable {
    case system, light, dark

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

enum AppLanguage: String, CaseIterable {
    case system, et, en

    func locale(system: Locale) -> Locale {
        switch self {
        case .system: system
        case .et: Locale(identifier: "et_EE")
        case .en: Locale(identifier: "en_GB")
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .et: "Estonian"
        case .en: "English"
        }
    }
}

struct SettingsView: View {
    @AppStorage(WidgetMetric.key, store: WidgetMetric.store) private var metric = WidgetMetric.temperature
    @Binding var appearance: AppAppearance
    @Binding var language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    ForEach(AppAppearance.allCases, id: \.self) { option in
                        choice(option.title, selected: appearance == option) {
                            appearance = option
                        }
                        .accessibilityIdentifier("appearance.\(option.rawValue)")
                    }
                }
                Section("Language") {
                    ForEach(AppLanguage.allCases, id: \.self) { option in
                        choice(option.title, selected: language == option) {
                            language = option
                        }
                        .accessibilityIdentifier("language.\(option.rawValue)")
                    }
                }
                Section {
                    Picker("Widget chart", selection: $metric) {
                        ForEach(WidgetMetric.allCases, id: \.self) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    .onChange(of: metric) {
                        WidgetCenter.shared.reloadTimelines(ofKind: WeatherTimeline.kind)
                    }
                }
                AlertSettingsSection()
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("closeSettings")
                }
            }
        }
        .id(language)
        .preferredColorScheme(appearance.colorScheme)
    }

    private func choice(_ title: LocalizedStringKey, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct AlertSettingsSection: View {
    @Bindable private var alerts = WeatherAlerts.shared
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            Toggle("Cold alert", isOn: $alerts.settings.cold)
            if alerts.settings.cold {
                Stepper(value: $alerts.settings.coldThreshold, in: -30...5) {
                    Text("Below \(alerts.settings.coldThreshold) °C")
                }
            }
            Toggle("Wind gust alert", isOn: $alerts.settings.wind)
            if alerts.settings.wind {
                Stepper(value: $alerts.settings.windThreshold, in: 8...30) {
                    Text("At least \(alerts.settings.windThreshold) m/s")
                }
            }
            Toggle("Rain alert", isOn: $alerts.settings.rain)
            if alerts.settings.rain {
                Text("At least \(0.1.formatted(.number.locale(locale))) mm in the last hour")
            }
            if alerts.blocked {
                Text("Enable notifications for Tartu Weather in iOS Settings.")
            }
        } header: {
            Text("Weather alerts")
        } footer: {
            Text("Alerts may be delayed because iOS decides when to refresh in the background.")
        }
    }
}
