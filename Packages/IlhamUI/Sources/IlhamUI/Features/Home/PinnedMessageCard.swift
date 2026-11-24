import ContentKit
import SwiftUI

/// Panelden sabitlenmiş mesaj: Bugün ekranında günün ayetinin üstünde. Sakin bir vurgu (alarm rengi yok),
/// paylaşılabilir, "Bugün gizle" ile kapatılabilir.
struct PinnedMessageCard: View {
    let message: PinnedMessage
    let onHide: () -> Void

    var body: some View {
        IlhamCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(message.label, systemImage: "pin.fill")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .foregroundStyle(IlhamColor.accent)
                    Spacer()
                    Menu {
                        Button("Bugün gizle", systemImage: "eye.slash", action: onHide)
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Seçenekler")
                }
                ContentTextBlock(item: message.contentItem)
                HStack {
                    Spacer()
                    ContentShareButton(item: message.contentItem)
                }
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(IlhamColor.accent.opacity(0.35), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
    }
}
