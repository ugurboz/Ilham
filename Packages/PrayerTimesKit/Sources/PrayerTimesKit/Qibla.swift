import Foundation

/// Kıble yönü: bulunulan noktadan Kâbe'ye büyük daire (ortodromik) başlangıç yönü.
/// Hesap cihazda yapılır; konum saklanmaz ve gönderilmez.
public enum Qibla {
    /// Kâbe'nin konumu (derece).
    public static let kaabaLatitude = 21.422487
    public static let kaabaLongitude = 39.826206

    /// Kuzeyden saat yönünde derece, 0..<360.
    public static func bearing(latitude: Double, longitude: Double) -> Double {
        let φ1 = latitude * .pi / 180, φ2 = kaabaLatitude * .pi / 180
        let deltaLambda = (kaabaLongitude - longitude) * .pi / 180
        let y = sin(deltaLambda) * cos(φ2)
        let x = cos(φ1) * sin(φ2) - sin(φ1) * cos(φ2) * cos(deltaLambda)
        let degrees = atan2(y, x) * 180 / .pi
        return (degrees + 360).truncatingRemainder(dividingBy: 360)
    }

    /// Kâbe'ye büyük daire uzaklığı, kilometre.
    public static func distanceKilometers(latitude: Double, longitude: Double) -> Double {
        let φ1 = latitude * .pi / 180, φ2 = kaabaLatitude * .pi / 180
        let deltaPhi = φ2 - φ1, deltaLambda = (kaabaLongitude - longitude) * .pi / 180
        let a = sin(deltaPhi / 2) * sin(deltaPhi / 2) + cos(φ1) * cos(φ2) * sin(deltaLambda / 2) * sin(deltaLambda / 2)
        return 6371.0088 * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    /// Hedef yön ile cihazın baktığı yön arasındaki fark, -180...180 (pozitif: sağa dönülmeli).
    public static func turn(from heading: Double, to bearing: Double) -> Double {
        var difference = (bearing - heading).truncatingRemainder(dividingBy: 360)
        if difference > 180 { difference -= 360 }
        if difference < -180 { difference += 360 }
        return difference
    }

    /// "güneydoğu" gibi sekiz yönlü Türkçe ad.
    public static func compassName(_ degrees: Double) -> String {
        let names = ["kuzey", "kuzeydoğu", "doğu", "güneydoğu", "güney", "güneybatı", "batı", "kuzeybatı"]
        let index = Int(((degrees.truncatingRemainder(dividingBy: 360) + 360 + 22.5) / 45).rounded(.down)) % 8
        return names[index]
    }
}
