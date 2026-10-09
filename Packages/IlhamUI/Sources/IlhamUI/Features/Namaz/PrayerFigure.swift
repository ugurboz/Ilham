import SwiftUI

/// Namaz hareketleri. Figür yandan görünür ve sağa (kıbleye) bakar.
enum PrayerPose: String, CaseIterable, Sendable {
    /// Ayakta, eller yanlarda (niyet, bayram tekbirleri arası).
    case standing
    /// Eller kulak hizasında (iftitah, kunut ve bayram tekbirleri).
    case tekbir
    /// Eller göbek altında bağlı.
    case kiyam
    case ruku
    /// Rükûdan doğrulma.
    case kavme
    case secde
    /// Oturuş (iki secde arası ve teşehhüd).
    case celse
    case selamSag
    case selamSol
    /// Cenaze namazında selam ayakta verilir.
    case selamSagAyakta
    case selamSolAyakta

    /// Eklem açıları (derece). Gövde yukarı yönden, uzuvlar aşağı yönden ölçülür; negatif açı ileri (kıbleye) doğrudur.
    /// Kol ve baldır açıları üstteki parçaya göredir. Değerler iki eklemli ters kinematikle hesaplandı.
    /// Kadınların farklı duruşları (Diyanet İslam İlmihali, namazın sünnetleri): tekbirde parmak uçları omuz hizasında,
    /// kıyamda eller göğüs üstünde, rükûda dizler bükük ve sırt biraz meyilli, secdede kollar yanlara ve karın uyluklara yakın.
    func vector(isFemale: Bool) -> PoseVector {
        guard isFemale else { return vector }
        switch self {
        case .tekbir: return PoseVector(x: 140, y: 148, torso: 0, upper: -40, fore: -157, reach: 0.57, thigh: 0, shin: 0, neck: 0, turn: 0)
        case .kiyam: return PoseVector(x: 140, y: 148, torso: 0, upper: 20, fore: -135.5, reach: 0.78, thigh: 0, shin: 0, neck: 8, turn: 0)
        case .ruku: return PoseVector(x: 128, y: 151.5, torso: 70, upper: -39.6, fore: 0, reach: 1, thigh: -15, shin: 30, neck: 0, turn: 0)
        case .secde: return PoseVector(x: 112, y: 205, torso: 100, upper: -96.6, fore: -93.4, reach: 0.6, thigh: -30, shin: 120, neck: 50, turn: 0)
        case .selamSagAyakta, .selamSolAyakta:
            var value = PrayerPose.kiyam.vector(isFemale: true)
            value.values[9] = self == .selamSagAyakta ? 1 : -1
            return value
        default: return vector
        }
    }

    var vector: PoseVector {
        switch self {
        case .standing, .kavme: PoseVector(x: 140, y: 148, torso: 0, upper: 0, fore: 0, reach: 1, thigh: 0, shin: 0, neck: 0, turn: 0)
        case .tekbir: PoseVector(x: 140, y: 148, torso: 0, upper: -40, fore: -149, reach: 1, thigh: 0, shin: 0, neck: 0, turn: 0)
        case .kiyam: PoseVector(x: 140, y: 148, torso: 0, upper: 12, fore: -84.7, reach: 0.68, thigh: 0, shin: 0, neck: 8, turn: 0)
        case .ruku: PoseVector(x: 128, y: 148, torso: 90, upper: -40.9, fore: 0, reach: 1, thigh: 0, shin: 0, neck: 0, turn: 0)
        case .secde: PoseVector(x: 112, y: 200, torso: 105, upper: -28.8, fore: -134.9, reach: 1, thigh: -16, shin: 106, neck: 60, turn: 0)
        case .celse: PoseVector(x: 116, y: 228, torso: 0, upper: -7.9, fore: -39.6, reach: 1, thigh: -67.4, shin: 157.4, neck: 6, turn: 0)
        case .selamSag: PoseVector(x: 116, y: 228, torso: 0, upper: -7.9, fore: -39.6, reach: 1, thigh: -67.4, shin: 157.4, neck: 0, turn: 1)
        case .selamSol: PoseVector(x: 116, y: 228, torso: 0, upper: -7.9, fore: -39.6, reach: 1, thigh: -67.4, shin: 157.4, neck: 0, turn: -1)
        case .selamSagAyakta: PoseVector(x: 140, y: 148, torso: 0, upper: 12, fore: -84.7, reach: 0.68, thigh: 0, shin: 0, neck: 0, turn: 1)
        case .selamSolAyakta: PoseVector(x: 140, y: 148, torso: 0, upper: 12, fore: -84.7, reach: 0.68, thigh: 0, shin: 0, neck: 0, turn: -1)
        }
    }
}

/// Bir duruşun sayısal hâli; SwiftUI iki duruş arasını bununla canlandırır.
struct PoseVector: VectorArithmetic, Sendable {
    var values: [Double]

    init(x: Double, y: Double, torso: Double, upper: Double, fore: Double, reach: Double,
         thigh: Double, shin: Double, neck: Double, turn: Double) {
        values = [x, y, torso, upper, fore, reach, thigh, shin, neck, turn]
    }

    private init(values: [Double]) { self.values = values }

    subscript(_ index: Int) -> Double { index < values.count ? values[index] : 0 }

    static var zero: PoseVector { PoseVector(values: Array(repeating: 0, count: 10)) }

    static func + (lhs: PoseVector, rhs: PoseVector) -> PoseVector {
        PoseVector(values: (0..<10).map { lhs[$0] + rhs[$0] })
    }

    static func - (lhs: PoseVector, rhs: PoseVector) -> PoseVector {
        PoseVector(values: (0..<10).map { lhs[$0] - rhs[$0] })
    }

    mutating func scale(by rhs: Double) { values = (0..<10).map { self[$0] * rhs } }

    var magnitudeSquared: Double { (0..<10).reduce(0) { $0 + self[$1] * self[$1] } }
}

/// Cübbeli, takkeli, yüzsüz hoca silueti (kadın için başörtülü). Uygulama paletiyle çizilir; kollar beyaz ayrım çizgisiyle öne çıkar.
struct PrayerFigure: View, Animatable {
    var pose: PoseVector
    let isFemale: Bool

    init(pose: PrayerPose, isFemale: Bool = false) {
        self.pose = pose.vector(isFemale: isFemale)
        self.isFemale = isFemale
    }

    nonisolated var animatableData: PoseVector {
        get { pose }
        set { pose = newValue }
    }

    private static let designSize = CGSize(width: 280, height: 262)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / Self.designSize.width, size.height / Self.designSize.height)
            context.translateBy(x: (size.width - Self.designSize.width * scale) / 2, y: (size.height - Self.designSize.height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            draw(in: &context)
        }
        .aspectRatio(Self.designSize.width / Self.designSize.height, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func draw(in context: inout GraphicsContext) {
        let q = pose
        let x = q[0], y = q[1], torso = q[2], upper = q[3], fore = q[4], reach = q[5]
        let thigh = q[6], shin = q[7], neck = q[8], turn = q[9]

        func up(_ a: Double) -> CGPoint { CGPoint(x: sin(a * .pi / 180), y: -cos(a * .pi / 180)) }
        func down(_ a: Double) -> CGPoint { CGPoint(x: -sin(a * .pi / 180), y: cos(a * .pi / 180)) }
        func add(_ p: CGPoint, _ d: CGPoint, _ l: Double) -> CGPoint { CGPoint(x: p.x + d.x * l, y: p.y + d.y * l) }
        func line(_ points: CGPoint...) -> Path {
            var path = Path()
            path.addLines(points)
            return path
        }

        let robe = GraphicsContext.Shading.color(IlhamColor.accent)
        let farColor = GraphicsContext.Shading.color(IlhamColor.heroGradientEnd)
        let separator = GraphicsContext.Shading.color(IlhamColor.surfaceHighlight)
        let round = { (width: Double) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }

        // Seccade.
        context.fill(Path(roundedRect: CGRect(x: 36, y: 251, width: 214, height: 6), cornerRadius: 3), with: .color(IlhamColor.accentTrack))

        context.clip(to: Path(CGRect(x: 0, y: 0, width: Self.designSize.width, height: 253)))

        let hip = CGPoint(x: x, y: y)
        let td = up(torso)
        let shoulderTop = add(hip, td, 64), shoulder = add(hip, td, 58), neckTop = add(hip, td, 74)
        let headDirection = up(torso + neck)
        let head = add(neckTop, headDirection, 15 + neck * 0.1)
        let knee = add(hip, down(thigh), 52)
        let ankle = add(knee, down(thigh + shin), 50)

        let elbowAngle = torso + upper, handAngle = elbowAngle + fore
        func arm(from start: CGPoint) -> (CGPoint, CGPoint) {
            let elbow = add(start, down(elbowAngle), 34)
            return (elbow, add(elbow, down(handAngle), 48 * reach))
        }

        // Uzak kol (gövdenin arkasında kalan).
        let farShoulder = add(shoulder, CGPoint(x: -td.y, y: td.x), -3)
        let (farElbow, farHand) = arm(from: farShoulder)
        context.stroke(line(farShoulder, farElbow, farHand), with: farColor, style: round(10))

        // Ayak (yalnızca ayakta iken görünür).
        let footVisibility = max(0, cos((thigh + shin) * .pi / 180))
        if footVisibility > 0.05 {
            context.opacity = footVisibility
            context.stroke(line(CGPoint(x: ankle.x - 2, y: min(ankle.y, 248)), CGPoint(x: ankle.x + 14, y: min(ankle.y, 248))), with: robe, style: round(7))
            context.opacity = 1
        }

        // Cübbe: gövde ve uyluk kalın yuvarlak hatlar; etek dize doğru daralıp bileğe doğru genişler.
        let shinDirection = down(thigh + shin)
        let hemNormal = CGPoint(x: -shinDirection.y, y: shinDirection.x)
        let flare = 17 + 8 * max(0, shinDirection.y)
        var hem = Path()
        hem.addLines([add(knee, hemNormal, 17), add(ankle, hemNormal, flare), add(ankle, hemNormal, -flare), add(knee, hemNormal, -17)])
        hem.closeSubpath()
        context.fill(hem, with: robe)
        context.stroke(line(hip, knee), with: robe, style: round(38))
        context.stroke(line(hip, add(hip, td, 46)), with: robe, style: round(38))
        context.stroke(line(shoulderTop, neckTop), with: robe, style: round(12))

        // Baş: erkekte takke, kadında omuzlara inen başörtüsü.
        let headRadius = 14.0
        let capAngle = atan2(headDirection.y, headDirection.x)
        if isFemale {
            let scarf = GraphicsContext.Shading.color(IlhamColor.heroGradientEnd)
            context.stroke(line(head, shoulderTop), with: scarf, style: round(30))
            context.fill(Path(ellipseIn: CGRect(x: head.x - headRadius - 2, y: head.y - headRadius - 2, width: (headRadius + 2) * 2, height: (headRadius + 2) * 2)), with: scarf)
            // Yüz açıklığını belirten ince beyaz yay, başın kıbleye bakan tarafında (yüz çizilmez).
            let facing = atan2(headDirection.x, -headDirection.y) // başın "ileri" yönünün açısı
            let opening = (0...12).map { index -> CGPoint in
                let angle = facing - 0.9 + 1.8 * Double(index) / 12
                return CGPoint(x: head.x + (headRadius - 1.5) * cos(angle), y: head.y + (headRadius - 1.5) * sin(angle))
            }
            var openingPath = Path()
            openingPath.addLines(opening)
            context.stroke(openingPath, with: .color(.white.opacity(0.9)), style: round(1.6))
        } else {
            context.fill(Path(ellipseIn: CGRect(x: head.x - headRadius, y: head.y - headRadius, width: headRadius * 2, height: headRadius * 2)), with: robe)
            var cap = Path()
            cap.addArc(center: head, radius: headRadius + 0.6, startAngle: .radians(capAngle - 1.35), endAngle: .radians(capAngle + 1.35), clockwise: false)
            cap.closeSubpath()
            context.fill(cap, with: .color(.white))
            context.stroke(cap, with: robe, lineWidth: 1.2)
        }

        // Selam: başın çevrildiği yönü gösteren yay.
        if abs(turn) > 0.05 {
            context.opacity = min(1, abs(turn))
            let center = add(head, headDirection, 4)
            var arc = Path()
            let start = turn > 0 ? Angle.degrees(200) : Angle.degrees(-20)
            let end = turn > 0 ? Angle.degrees(330) : Angle.degrees(-150)
            arc.addArc(center: center, radius: 22, startAngle: start, endAngle: end, clockwise: turn < 0)
            context.stroke(arc, with: farColor, style: round(2.5))
            let tip = CGPoint(x: center.x + 22 * cos(end.radians), y: center.y + 22 * sin(end.radians))
            let side: Double = turn > 0 ? 1 : -1
            context.stroke(line(CGPoint(x: tip.x - 6 * side, y: tip.y - 3), tip, CGPoint(x: tip.x - 2 * side, y: tip.y + 6)), with: farColor, style: round(2.5))
            context.opacity = 1
        }

        // Yakın kol: önce beyaz ayrım çizgisi, sonra kol.
        let (elbow, hand) = arm(from: shoulder)
        context.stroke(line(shoulder, elbow, hand), with: separator, style: round(15))
        context.stroke(line(shoulder, elbow, hand), with: robe, style: round(10))
    }
}

#Preview("Duruşlar") {
    @Previewable @State var index = 0
    let poses = PrayerPose.allCases
    VStack {
        PrayerFigure(pose: poses[index])
            .frame(height: 260)
            .background(IlhamColor.surfaceHighlight)
        Button(poses[index].rawValue) { withAnimation(.easeInOut(duration: 0.7)) { index = (index + 1) % poses.count } }
    }
    .padding()
}
