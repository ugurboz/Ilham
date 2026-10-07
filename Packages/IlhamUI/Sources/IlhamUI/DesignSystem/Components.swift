import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Yuvarlatılmış yüzeyli içerik kartı.
public struct IlhamCard<Content: View>: View {
    private let padding: CGFloat
    private let content: Content

    public init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(IlhamColor.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// Ekranın üstünde gösterilen durum şeridi (bakım, veri yok, eski veri, çevrimdışı).
struct StatusBanner: View {
    enum Kind {
        case info, warning, danger

        var color: Color {
            switch self {
            case .info: IlhamColor.accent
            case .warning: IlhamColor.warning
            case .danger: IlhamColor.danger
            }
        }

        var symbol: String {
            switch self {
            case .info: "wifi.slash"
            case .warning: "exclamationmark.triangle"
            case .danger: "wrench.and.screwdriver"
            }
        }
    }

    let kind: Kind
    let title: String
    var message: String?
    var systemImage: String?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage ?? kind.symbol)
                .font(.title3)
                .foregroundStyle(kind.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(IlhamTypography.bodyEmphasis)
                if let message {
                    Text(message).font(IlhamTypography.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(kind.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Kaynak/hukuki bilgi notu.
struct LegalFooter: View {
    static let text = "Kaynak: Diyanet İşleri Başkanlığı takvimi referans alınmıştır, resmi kurum bağlantısı yoktur."

    var body: some View {
        Text(Self.text)
            .font(IlhamTypography.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
    }
}

/// Sistem Ayarlar uygulamasındaki bu uygulamanın sayfası (yalnızca iOS).
enum SystemSettings {
    static var url: URL? {
        #if os(iOS)
        URL(string: UIApplication.openSettingsURLString)
        #else
        nil
        #endif
    }
}

/// Tam ekran sunum iOS'ta, diğer platformlarda sayfa (sheet).
extension View {
    func ilhamFullScreenCover<Cover: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Cover) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}
