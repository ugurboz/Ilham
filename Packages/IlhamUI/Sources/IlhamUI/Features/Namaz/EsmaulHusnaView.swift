import ContentKit
import SwiftUI

/// Esmâ-i Hüsnâ: 99 isim, Arapçası ve anlamı; aranabilir. Kaynak altta.
struct EsmaulHusnaView: View {
    @State private var query = ""
    private let esma = try? EsmaulHusna.bundled()

    var body: some View {
        Group {
            if let esma {
                List {
                    Group {
                        Section {
                            ForEach(esma.search(query)) { name in
                                EsmaRow(name: name)
                            }
                        } footer: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(esma.notice)
                                Link("Kaynak: \(esma.source)", destination: esma.sourceURL)
                            }
                        }
                    }
                    .listRowBackground(IlhamColor.listRow)
                }
                .scrollContentBackground(.hidden)
                .searchable(text: $query, prompt: "İsim ya da anlam ara")
            } else {
                ContentUnavailableView("İsimler yüklenemedi", systemImage: "exclamationmark.triangle")
            }
        }
        .ilhamScreenBackground()
        .navigationTitle("Esmâ-i Hüsnâ")
    }
}

private struct EsmaRow: View {
    let name: EsmaulHusna.Name

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(name.number)")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(IlhamColor.accent)
                .frame(minWidth: 28, alignment: .trailing)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(name.name).font(IlhamTypography.bodyEmphasis)
                    Spacer(minLength: 8)
                    Text(name.arabic)
                        .font(.custom(IlhamFonts.arabicName, size: 24, relativeTo: .title3))
                        .foregroundStyle(IlhamColor.arabicText)
                        .environment(\.layoutDirection, .rightToLeft)
                }
                Text(name.meaning)
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name.number). \(name.name): \(name.meaning)")
    }
}
