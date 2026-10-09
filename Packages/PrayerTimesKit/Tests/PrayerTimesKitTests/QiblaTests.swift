@testable import PrayerTimesKit
import Testing

/// Beklenen yönler büyük daire başlangıç yönüdür (İstanbul, Londra, New York yayımlanmış kıble açılarıyla uyumlu; ±1°).
@Test(arguments: [
    (41.0082, 28.9784, 151.6),   // İstanbul
    (39.9334, 32.8597, 160.2),   // Ankara
    (38.4237, 27.1428, 143.7),   // İzmir
    (51.5072, -0.1276, 118.9),   // Londra
    (40.7128, -74.0060, 58.5),   // New York
])
func qiblaBearingMatchesKnownCities(latitude: Double, longitude: Double, expected: Double) {
    #expect(abs(Qibla.bearing(latitude: latitude, longitude: longitude) - expected) < 1)
}

@Test func distanceFromIstanbulIsAbout2400km() {
    let km = Qibla.distanceKilometers(latitude: 41.0082, longitude: 28.9784)
    #expect(km > 2350 && km < 2450)
}

@Test func turnIsShortestDirection() {
    #expect(Qibla.turn(from: 140, to: 151) == 11)
    #expect(Qibla.turn(from: 350, to: 10) == 20)
    #expect(Qibla.turn(from: 10, to: 350) == -20)
    #expect(Qibla.turn(from: 151, to: 151) == 0)
}

@Test func compassNames() {
    #expect(Qibla.compassName(151) == "güneydoğu")
    #expect(Qibla.compassName(0) == "kuzey")
    #expect(Qibla.compassName(359) == "kuzey")
    #expect(Qibla.compassName(270) == "batı")
}
