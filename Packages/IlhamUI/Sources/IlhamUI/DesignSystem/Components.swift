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

/// Vurgu dolgulu ana düğme. Metin `onAccent` ile çizilir: koyu görünümde altın üstünde lacivert (AA kontrast).
struct IlhamProminentButtonStyle: ButtonStyle {
    var isLarge = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(IlhamTypography.bodyEmphasis)
            .foregroundStyle(IlhamColor.onAccent)
            .padding(.horizontal, isLarge ? 20 : 16)
            .padding(.vertical, isLarge ? 14 : 8)
            .background(IlhamColor.accent, in: RoundedRectangle(cornerRadius: isLarge ? 14 : 10, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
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
    /// İsteğe bağlı eylem düğmesi (ör. "Şimdi yenile").
    var action: (title: String, perform: () -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage ?? kind.symbol)
                .font(.title3)
                .foregroundStyle(kind.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(IlhamTypography.bodyEmphasis)
                if let message {
                    Text(message).font(IlhamTypography.caption).foregroundStyle(IlhamColor.secondaryText)
                }
                if let action {
                    Button(action.title, action: action.perform)
                        .font(IlhamTypography.caption.weight(.semibold))
                        .frame(minHeight: 44)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(IlhamColor.surface)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(kind.color.opacity(0.12)))
        }
        .accessibilityElement(children: action == nil ? .combine : .contain)
    }
}

/// Kaynak/hukuki bilgi notu.
struct LegalFooter: View {
    static let text = "Kaynak: Diyanet İşleri Başkanlığı takvimi referans alınmıştır, resmi kurum bağlantısı yoktur."

    var body: some View {
        Text(Self.text)
            .font(IlhamTypography.caption)
            .foregroundStyle(IlhamColor.secondaryText)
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

/// Eşit genişlikte yan yana çipler; erişilebilirlik yazı boyutlarında (AX1–AX5) alt alta tam genişlik satırlar.
/// Küçültme (`minimumScaleFactor`) büyük yazıyı seçen kullanıcıda vakit adını "Sa…" yapıyordu.
struct AdaptiveChipStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var spacing: CGFloat = 6
    @ViewBuilder let content: Content

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
        layout { content }
    }
}

extension View {
    /// Büyük yazıda tek satırlık "ad ……… değer" satırı: ad bölünmez, yazı AX2'de sınırlanır (AX5'te kart genişliği
    /// hem adı hem saati taşıyamıyor ve "Sab/ah" gibi harf harf kırılıyordu).
    func accessibilityRowText() -> some View {
        lineLimit(1)
            .minimumScaleFactor(0.85)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

extension View {
    /// Uzun zikirlerde ekran kararıp kilitlenmesin: görünüm ekrandayken otomatik kilit kapalı, ayrılınca geri açılır.
    func keepsScreenAwake() -> some View {
        #if os(iOS)
        return onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        #else
        return self
        #endif
    }
}
