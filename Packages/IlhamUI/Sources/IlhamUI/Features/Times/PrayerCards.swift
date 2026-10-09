import PrayerTimesKit
import SwiftUI

/// Hiç vakit verisi yokken gösterilen kart.
struct NoDataCard: View {
    let isRefreshing: Bool
    let retry: () -> Void

    var body: some View {
        IlhamCard(padding: 24) {
            VStack(spacing: 12) {
                Image(systemName: "icloud.slash")
                    .font(.largeTitle)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .accessibilityHidden(true)
                Text("Vakit verisi yok, internete bağlanın")
                    .font(IlhamTypography.cardTitle)
                    .multilineTextAlignment(.center)
                Text("Seçili ilçenin vakitleri bağlantı kurulunca indirilecek.")
                    .font(IlhamTypography.caption)
                    .foregroundStyle(IlhamColor.secondaryText)
                    .multilineTextAlignment(.center)
                Button(action: retry) {
                    if isRefreshing {
                        ProgressView()
                    } else {
                        Text("Tekrar dene")
                    }
                }
                .buttonStyle(IlhamProminentButtonStyle())
                .disabled(isRefreshing)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
