import ContentKit
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// Paylaşım görseli: motifli lacivert zemin, (ayetlerde) Arapça, Türkçe metin ve kaynak. 1080×1350 (4:5).
struct ShareCardView: View {
    let item: ContentItem
    /// Üst satır; `nil` ise "Günün Ayeti" / "Günün Hadisi".
    var title: String?

    static let size = CGSize(width: 1080, height: 1350)

    var body: some View {
        ZStack {
            LinearGradient(colors: [Self.navyTop, Self.navyBottom], startPoint: .top, endPoint: .bottom)
            GirihPattern(tile: 96)
                .stroke(Self.gold.opacity(0.08), lineWidth: 2)
            VStack(alignment: .leading, spacing: 44) {
                Text((title ?? item.kind.dailyTitle).uppercased(with: Locale(identifier: "tr_TR")))
                    .font(.system(size: 30, weight: .semibold))
                    .tracking(4)
                    .foregroundStyle(Self.gold)
                Spacer(minLength: 0)
                if item.kind == .verse, let arabic = item.arabic, !arabic.isEmpty {
                    Text(arabic)
                        .font(.custom(IlhamFonts.arabicName, size: 58))
                        .foregroundStyle(Self.ivory)
                        .multilineTextAlignment(.trailing)
                        .lineSpacing(18)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .rightToLeft)
                        .minimumScaleFactor(0.5)
                }
                Text(item.turkish)
                    .font(.system(size: 46, design: .serif))
                    .foregroundStyle(Self.ivory)
                    .lineSpacing(10)
                    .minimumScaleFactor(0.4)
                Spacer(minLength: 0)
                HStack(alignment: .lastTextBaseline) {
                    Text(item.reference)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Self.gold)
                    Spacer()
                    Text("İlham")
                        .font(.system(size: 30, weight: .semibold, design: .serif))
                        .foregroundStyle(Self.ivory.opacity(0.6))
                }
            }
            .padding(96)
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    static let gold = Color(red: 0xD4 / 255, green: 0xB0 / 255, blue: 0x6A / 255)
    static let ivory = Color(red: 0xF5 / 255, green: 0xF1 / 255, blue: 0xE6 / 255)
    static let navyTop = Color(red: 0x14 / 255, green: 0x26 / 255, blue: 0x3F / 255)
    static let navyBottom = Color(red: 0x0E / 255, green: 0x1A / 255, blue: 0x2B / 255)

    /// PNG verisi; `ImageRenderer` ana iş parçacığında çalışmalıdır.
    @MainActor
    static func pngData(for item: ContentItem, title: String? = nil) -> Data? {
        IlhamFonts.registerIfNeeded()
        let renderer = ImageRenderer(content: ShareCardView(item: item, title: title))
        renderer.scale = 1
        #if canImport(UIKit)
        return renderer.uiImage?.pngData()
        #elseif canImport(AppKit)
        guard let tiff = renderer.nsImage?.tiffRepresentation else { return nil }
        return NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        #else
        return nil
        #endif
    }
}

/// Paylaşılabilir görsel: istenince çizilir (paylaş menüsü açılmadan çizim yapılmaz).
struct ShareCardImage: Transferable {
    let item: ContentItem
    var title: String?

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            guard let data = await ShareCardView.pngData(for: card.item, title: card.title) else {
                throw CocoaError(.fileWriteUnknown)
            }
            return data
        }
        .suggestedFileName { "ilham-\($0.item.id).png" }
    }
}
