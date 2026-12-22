import SwiftUI
import QuotaCore

enum QuotaClockColors {
    // The champagne gold used by the original welcome guide.
    static let accent = Color(red: 0.70, green: 0.57, blue: 0.34)
    static let accentSelectedBackground = accent.opacity(0.12)
}
/// A picture to choose, with a frame around it when it is chosen and its name below.
struct PictureChoice<Picture: View>: View {
    let title: String
    let selected: Bool
    let width: CGFloat
    let action: () -> Void
    @ViewBuilder let picture: () -> Picture
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                picture().padding(3).overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(selected ? QuotaClockColors.accent : .clear, lineWidth: 3))
                Text(title).font(.system(size: 12, weight: selected ? .semibold : .regular)).foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1).minimumScaleFactor(0.7).frame(width: width + 6)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
/// The real menu bar icon with its present figures, enlarged on a piece of menu bar.
struct MenuBarIconTile: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    let icon: (NSAppearance?) -> NSImage
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    private static let scale: CGFloat = 1.7
    var body: some View {
        let dark = scheme == .dark, image = icon(NSAppearance(named: dark ? .darkAqua : .aqua))
        PictureChoice(title: title, selected: selected, width: 132, action: action) {
            Image(nsImage: image).resizable().frame(width: image.size.width * Self.scale, height: image.size.height * Self.scale)
                .foregroundStyle(dark ? Color.white : .black)
                .frame(width: 132, height: 54)
                .background(LinearGradient(colors: dark ? [Color(red: 0.17, green: 0.19, blue: 0.23), Color(red: 0.31, green: 0.27, blue: 0.21)] : [Color(red: 0.87, green: 0.90, blue: 0.94), Color(red: 0.96, green: 0.89, blue: 0.74)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 8))
        }.opacity(enabled ? 1 : 0.5)
    }
}
/// Vector miniatures stay crisp at every backing scale; Auto shares one scene
/// split down the middle so its light/dark relationship is immediately visible.
private struct AppearanceMiniature: View {
    let appearance: AppAppearance
    private func scene(dark: Bool) -> some View {
        let ink = dark ? Color.white : Color(red: 0.18, green: 0.17, blue: 0.15)
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: dark ? [Color(red: 0.17, green: 0.19, blue: 0.23), Color(red: 0.31, green: 0.27, blue: 0.21)] : [Color(red: 0.87, green: 0.90, blue: 0.94), Color(red: 0.96, green: 0.89, blue: 0.74)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(QuotaClockColors.accent.opacity(0.22)).frame(width: 100).offset(x: 60, y: 22)
            HStack(spacing: 3) {
                Image(systemName: "gauge.with.needle").font(.system(size: 7, weight: .semibold))
                BrandWordmark(size: 6)
                Spacer()
            }.padding(5).foregroundStyle(ink).background(ink.opacity(0.06))
            HStack(spacing: 0) {
                VStack(spacing: 6) {
                    Image(systemName: "gauge.with.needle").font(.system(size: 12))
                    RoundedRectangle(cornerRadius: 2).fill(QuotaClockColors.accent).frame(width: 16, height: 4)
                    RoundedRectangle(cornerRadius: 2).fill(ink.opacity(0.18)).frame(width: 16, height: 3)
                    Spacer(minLength: 0)
                }.padding(.top, 9).frame(width: 29).background(ink.opacity(0.06))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 3) {
                        ForEach([Color.red, .yellow, .green], id: \.self) { $0.frame(width: 3, height: 3).clipShape(Circle()) }
                    }
                    BrandWordmark(size: 7)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("84%").font(.system(size: 18, weight: .medium, design: .serif))
                        Image(systemName: "gauge.with.needle").font(.system(size: 10))
                    }
                    Capsule().fill(QuotaClockColors.accent).frame(height: 3).padding(.trailing, 8)
                }.padding(7).frame(maxWidth: .infinity, alignment: .leading)
            }.foregroundStyle(ink).background(dark ? Color(white: 0.12) : Color(white: 0.98))
                .clipShape(RoundedRectangle(cornerRadius: 6)).shadow(color: .black.opacity(0.2), radius: 3, y: 2)
                .frame(width: 110, height: 70).offset(x: 12, y: 24)
        }.frame(width: 132, height: 92).clipped()
    }
    var body: some View {
        ZStack {
            scene(dark: appearance == .dark)
            if appearance == .system {
                scene(dark: true).mask { HStack(spacing: 0) { Color.clear; Color.black } }
            }
        }.clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)))
            .accessibilityHidden(true)
    }
}
struct AppearanceSelection: View {
    enum Size: CGFloat { case small = 0.66, medium = 0.9 }
    @ObservedObject var model: SnapshotController
    let size: Size
    var body: some View {
        let scale = size.rawValue, width = (132 * scale).rounded()
        HStack(alignment: .top, spacing: size == .small ? 8 : 12) {
            ForEach([AppAppearance.light, .dark, .system], id: \.self) { value in
                PictureChoice(title: AppText.value(value == .system ? "Follow System" : value == .dark ? "Dark" : "Light", model.preferences.language), selected: model.preferences.appearance == value, width: width) {
                    var next = model.preferences; next.appearance = value; model.savePreferences(next)
                } picture: { AppearanceMiniature(appearance: value).scaleEffect(scale).frame(width: width, height: (92 * scale).rounded()) }
            }
        }
    }
}
struct LogoSelection: View {
    @ObservedObject var model: SnapshotController
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ForEach(AppLogoStyle.allCases, id: \.self) { style in
            PictureChoice(title: AppText.value(style == .classic ? "Classic" : "Illuminated", model.preferences.language), selected: model.platform.appLogo == style, width: 83) {
                var next = model.platform; next.appLogo = style; model.savePlatform(next)
            } picture: { AppLogoView(style: style, size: 64).frame(width: 83, height: 83).background(Color.primary.opacity(scheme == .dark ? 0.07 : 0.045), in: RoundedRectangle(cornerRadius: 8)) }
        }
    }
}
