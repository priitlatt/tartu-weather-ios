import SwiftUI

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
