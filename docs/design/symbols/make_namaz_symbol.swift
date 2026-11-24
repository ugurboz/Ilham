#!/usr/bin/env swift
// Namaz sekmesi için özel SF Symbol: uygulamadaki PrayerFigure'ün secde duruşu (erkek), tek renk.
//
// Geometri PrayerFigure.swift ile aynı eklem açıları ve uzunluklarından hesaplanır (make_namaz_tab_icon.py ile
// aynı formüller). Çizgiler CoreGraphics ile dolu şekillere çevrilir, kolun gövdeden ayrıldığı boşluk boolean
// çıkarma ile açılır; çıktıda maske/kırpma yoktur (SF Symbol derleyicisi yalnızca dolu yolları kabul eder).
// Özel sembol, sekme çubuğundaki diğer SF Symbol'ler gibi Dynamic Type / Kalın Metin ile ölçeklenir.
//
//     swift docs/design/symbols/make_namaz_symbol.swift
//
// Çıktı: IlhamUI Media.xcassets/namaz.secde.symbolset/namaz.secde.svg (+ Contents.json)
// Gereken: macOS 14+ (CGPath boolean işlemleri).

import CoreGraphics
import Foundation

// MARK: - Figür geometrisi (PrayerPose.secde.vector, erkek)

let hipX = 112.0, hipY = 200.0
let torsoAngle = 105.0, thighAngle = -16.0, shinAngle = 106.0, neckAngle = 60.0

func up(_ degrees: Double) -> CGVector {
    let r = degrees * .pi / 180
    return CGVector(dx: sin(r), dy: -cos(r))
}

func down(_ degrees: Double) -> CGVector {
    let r = degrees * .pi / 180
    return CGVector(dx: -sin(r), dy: cos(r))
}

func move(_ p: CGPoint, _ d: CGVector, _ length: Double) -> CGPoint {
    CGPoint(x: p.x + d.dx * length, y: p.y + d.dy * length)
}

let hip = CGPoint(x: hipX, y: hipY)
let torsoDir = up(torsoAngle)
let shoulder = move(hip, torsoDir, 58)
let neckTop = move(hip, torsoDir, 74)
let head = move(neckTop, up(torsoAngle + neckAngle), 15 + neckAngle * 0.1)
let knee = move(hip, down(thighAngle), 52)
// Uygulamada baldır 50; sekme çubuğu geniş sembolleri genişliğe göre küçülttüğü için ikonda kısaltılır (en-boy ≈ 1,4).
let ankle = move(knee, down(thighAngle + shinAngle), 30)
let torsoEnd = move(hip, torsoDir, 46)
let shinDir = down(thighAngle + shinAngle)
let normal = CGVector(dx: -shinDir.dy, dy: shinDir.dx)
let flare = 17 + 8 * max(0, shinDir.dy)
let hem = [move(knee, normal, 17), move(ankle, normal, flare), move(ankle, normal, -flare), move(knee, normal, -17)]
let floorY = 252.0
// Kol: omuzdan inen, yere yaslanan önkol ve başın yanında avuç (secdenin klasik yan görünümü).
let armPoints = [shoulder, CGPoint(x: shoulder.x - 10, y: floorY - 12), CGPoint(x: shoulder.x + 8, y: floorY - 9)]

// MARK: - Şekiller

func stroked(_ points: [CGPoint], width: Double) -> CGPath {
    let path = CGMutablePath()
    path.addLines(between: points)
    return path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
}

func polygon(_ points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()
    path.addLines(between: points)
    path.closeSubpath()
    return path
}

let headCenter = CGPoint(x: head.x - 4, y: head.y - 3)
var body = polygon(hem)
    .union(stroked([hip, knee], width: 40))
    .union(stroked([hip, torsoEnd], width: 40))
    .union(CGPath(ellipseIn: CGRect(x: headCenter.x - 18, y: headCenter.y - 18, width: 36, height: 36), transform: nil))
// Uygulamadaki beyaz ayrım çizgisinin karşılığı: kol, gövdeden boşlukla ayrılır.
body = body.subtracting(stroked(armPoints, width: 23))
// Yerin altına taşan kısımlar kesilir (diz ve etek yere oturur).
let ground = CGPath(rect: CGRect(x: 40, y: 150, width: 200, height: floorY - 6 - 150), transform: nil)
body = body.intersection(ground)
let arm = stroked(armPoints, width: 13).intersection(ground)
let figure = body.union(arm)
// Yer çizgisi figürün genişliği kadar (tüm kutu kadar olursa sembol gereksiz genişler).
let figureBox = figure.boundingBoxOfPath
let floorBar = CGPath(roundedRect: CGRect(x: figureBox.minX - 4, y: floorY - 1, width: figureBox.width + 8, height: 7),
                      cornerWidth: 3.5, cornerHeight: 3.5, transform: nil)
let glyph = figure.union(floorBar)

// MARK: - SF Symbol şablonu (Regular-M; Xcode diğer ağırlık/ölçekleri bundan türetir)

// Standart şablon kılavuzları (3300×2200 tuval, 100 pt).
let baselines: [(String, Double)] = [("S", 696), ("M", 1126), ("L", 1556)]
let capHeight = 70.4590
// Secde yatay bir duruş: yer çizgisi taban çizgisinin biraz altında, figür büyük harf yüksekliğine yakın.
let box = glyph.boundingBoxOfPath
// Yükseklik büyük harf boyunu aşar: sekme çubuğu sembolü birim ölçeğiyle çizer; 110 birimde yatay secde silueti
// ev/kitap sembolleriyle aynı görsel ağırlığa gelir (simülatörde karşılaştırıldı).
let targetHeight = 110.0
let scale = targetHeight / box.height
let glyphWidth = box.width * scale
let centerX = 1650.0
let originX = centerX - glyphWidth / 2
let bottomY = 1126.0 + 6 // yer çizgisi taban çizgisinin 6 birim altında (inen harfler gibi)

var transform = CGAffineTransform(translationX: originX, y: bottomY - targetHeight)
    .scaledBy(x: scale, y: scale)
    .translatedBy(x: -box.minX, y: -box.minY)
guard let placed = glyph.copy(using: &transform) else { fatalError("dönüşüm başarısız") }

func svgPath(_ path: CGPath) -> String {
    var parts: [String] = []
    func f(_ p: CGPoint) -> String { String(format: "%.3f %.3f", p.x, p.y) }
    path.applyWithBlock { element in
        let e = element.pointee
        switch e.type {
        case .moveToPoint: parts.append("M\(f(e.points[0]))")
        case .addLineToPoint: parts.append("L\(f(e.points[0]))")
        case .addQuadCurveToPoint: parts.append("Q\(f(e.points[0])) \(f(e.points[1]))")
        case .addCurveToPoint: parts.append("C\(f(e.points[0])) \(f(e.points[1])) \(f(e.points[2]))")
        case .closeSubpath: parts.append("Z")
        @unknown default: break
        }
    }
    return parts.joined(separator: " ")
}

let guideStyle = "fill:none;stroke:#27AAE1;stroke-opacity:1.0;stroke-width:0.5;"
let marginStyle = "fill:none;stroke:#00AEEF;stroke-width:0.5;opacity:1.0;"
var guides = baselines.map { scaleName, y in
    """
      <line id="Baseline-\(scaleName)" style="\(guideStyle)" x1="263" x2="3036" y1="\(y)" y2="\(y)"/>
      <line id="Capline-\(scaleName)" style="\(guideStyle)" x1="263" x2="3036" y1="\(String(format: "%.4f", y - capHeight))" y2="\(String(format: "%.4f", y - capHeight))"/>
    """
}.joined(separator: "\n")
let margin = 4.0
let left = String(format: "%.3f", originX - margin), right = String(format: "%.3f", originX + glyphWidth + margin)
guides += """

      <line id="left-margin-Regular-M" style="\(marginStyle)" x1="\(left)" x2="\(left)" y1="1030.79" y2="1150.12"/>
      <line id="right-margin-Regular-M" style="\(marginStyle)" x1="\(right)" x2="\(right)" y1="1030.79" y2="1150.12"/>
    """

let svg = """
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
<!-- Üretildi: docs/design/symbols/make_namaz_symbol.swift — elle düzenlemeyin. -->
<svg version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="3300" height="2200">
  <g id="Notes">
    <text x="263" y="292" style="font-family:'SFPro-Regular';font-size:13px;">namaz.secde</text>
  </g>
  <g id="Guides">
\(guides)
  </g>
  <g id="Symbols">
    <g id="Regular-M">
      <path d="\(svgPath(placed))"/>
    </g>
  </g>
</svg>

"""

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..").standardized
let symbolset = root.appendingPathComponent("Packages/IlhamUI/Sources/IlhamUI/Resources/Media.xcassets/namaz.secde.symbolset")
try FileManager.default.createDirectory(at: symbolset, withIntermediateDirectories: true)
try svg.write(to: symbolset.appendingPathComponent("namaz.secde.svg"), atomically: true, encoding: .utf8)
let contents = """
{
  "info" : { "author" : "xcode", "version" : 1 },
  "symbols" : [ { "filename" : "namaz.secde.svg", "idiom" : "universal" } ]
}

"""
try contents.write(to: symbolset.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("namaz.secde.symbolset yazıldı (\(String(format: "%.1f", glyphWidth))×\(targetHeight) birim)")
