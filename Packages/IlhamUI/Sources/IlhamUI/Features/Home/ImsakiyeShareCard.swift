import CoreTransferable
import PrayerTimesKit
import SwiftUI
import UniformTypeIdentifiers

/// Paylaşılabilir imsakiye: ilçe, Ramazan günleri, sahur (imsak) ve iftar (akşam) saatleri, kaynak satırı.
/// Aile gruplarında paylaşılan Ramazan takvimi; 1080 genişlikte, satır sayısına göre uzayan PNG.
struct ImsakiyeShareCardView: View {
    let districtName: String
    let days: [DayTimes]

    static let width: CGFloat = 1080
    private static let rowHeight: CGFloat = 54

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text("RAMAZAN İMSAKİYESİ")
                    .font(.system(size: 30, weight: .semibold))
                    .tracking(4)
                    .foregroundStyle(ShareCardView.gold)
                Text(districtName)
                    .font(.system(size: 64, weight: .semibold, design: .serif))
                    .foregroundStyle(ShareCardView.ivory)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let first = days.first, let last = days.last {
                    Text("\(Self.dateText(first)) – \(Self.dateText(last))")
                        .font(.system(size: 30))
                        .foregroundStyle(ShareCardView.ivory.opacity(0.7))
                }
            }
            .padding(.bottom, 36)

            HStack {
                Text("Gün").frame(width: 120, alignment: .leading)
                Text("Tarih")
                Spacer()
                Text("Sahur").frame(width: 170, alignment: .trailing)
                Text("İftar").frame(width: 170, alignment: .trailing)
            }
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(ShareCardView.gold)
            .padding(.bottom, 12)

            ForEach(Array(days.enumerated()), id: \.element.date) { index, day in
                HStack {
                    Text("\(day.hijriDate?.day ?? index + 1).").frame(width: 120, alignment: .leading)
                    Text(Self.dateText(day))
                    Spacer()
                    Text(day.imsak).frame(width: 170, alignment: .trailing)
                    Text(day.aksam).frame(width: 170, alignment: .trailing)
                }
                .font(.system(size: 32).monospacedDigit())
                .foregroundStyle(ShareCardView.ivory)
                .frame(height: Self.rowHeight)
                .background(index.isMultiple(of: 2) ? Color.white.opacity(0.05) : .clear)
            }

            HStack(alignment: .lastTextBaseline) {
                Text("Kaynak: Diyanet İşleri Başkanlığı takvimi")
                    .font(.system(size: 26))
                    .foregroundStyle(ShareCardView.ivory.opacity(0.6))
                Spacer()
                Text("İlham")
                    .font(.system(size: 30, weight: .semibold, design: .serif))
                    .foregroundStyle(ShareCardView.ivory.opacity(0.6))
            }
            .padding(.top, 36)
        }
        .padding(80)
        .frame(width: Self.width)
        .background {
            ZStack {
                LinearGradient(colors: [ShareCardView.navyTop, ShareCardView.navyBottom], startPoint: .top, endPoint: .bottom)
                GirihPattern(tile: 96).stroke(ShareCardView.gold.opacity(0.06), lineWidth: 2)
            }
        }
    }

    static func dateText(_ day: DayTimes) -> String {
        guard let date = PrayerSchedule.makeDate(day: day.date, time: "12:00", timeZone: day.timeZone) else { return day.date }
        return date.formatted(Date.FormatStyle(locale: TimesSnapshot.locale, timeZone: day.timeZone).day().month(.abbreviated))
    }

    /// PNG verisi; `ImageRenderer` ana iş parçacığında çalışmalıdır.
    @MainActor
    static func pngData(districtName: String, days: [DayTimes]) -> Data? {
        let renderer = ImageRenderer(content: ImsakiyeShareCardView(districtName: districtName, days: days))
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

/// Paylaş menüsü açılınca çizilir.
struct ImsakiyeShareImage: Transferable {
    let districtName: String
    let days: [DayTimes]

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            guard let data = await ImsakiyeShareCardView.pngData(districtName: card.districtName, days: card.days) else {
                throw CocoaError(.fileWriteUnknown)
            }
            return data
        }
        .suggestedFileName { _ in "imsakiye.png" }
    }
}
