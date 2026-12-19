import SwiftUI
import QuotaCore

/// The welcome guide's language rows, with trailing-aligned native controls.
struct LanguageSelectionRows: View {
    @ObservedObject var model: SnapshotController
    private var language: AppLanguage { model.preferences.language }
    private func t(_ key: String) -> String { AppText.value(key, language) }
    private func title(_ choice: SurfaceLanguageSelection) -> String {
        switch choice {
        case .defaultEnglish: t("Default (English)")
        case .appLanguage: t("Same as App Language")
        default: choice.fixedLanguage!.nativeName
        }
    }
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                Text(t("App language")).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Menu {
                    ForEach(AppLanguage.allCases, id: \.self) { choice in
                        Button {
                            var next = model.preferences; next.language = choice; model.savePreferences(next)
                        } label: {
                            if language == choice { Label(choice.nativeName, systemImage: "checkmark") }
                            else { Text(choice.nativeName) }
                        }
                    }
                } label: {
                    Text(language.nativeName)
                }.fixedSize().frame(width: 154, alignment: .trailing).accessibilityLabel(t("App language")).accessibilityValue(language.nativeName)
            }
            HStack(spacing: 12) {
                Text(t("Surface Language")).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Menu {
                    ForEach(SurfaceLanguageSelection.allCases, id: \.self) { choice in
                        Button {
                            var next = model.preferences; next.selectSurfaceLanguage(choice); model.savePreferences(next)
                        } label: {
                            if model.preferences.displayedSurfaceLanguageSelection == choice {
                                Label(title(choice), systemImage: "checkmark")
                            } else { Text(title(choice)) }
                        }
                    }
                } label: {
                    Text(model.preferences.displayedSurfaceLanguageSelection.map(title) ?? t("Custom"))
                }.fixedSize().frame(width: 154, alignment: .trailing).accessibilityLabel(t("Surface Language"))
                    .accessibilityValue(model.preferences.displayedSurfaceLanguageSelection.map(title) ?? t("Custom"))
            }
        }.font(.system(size: 13))
    }
}
