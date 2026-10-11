import Foundation
import PrayerTimesKit
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(AudioToolbox)
import AudioToolbox
#endif

/// Uygulamanın bildirim sesleri. iOS, `UNNotificationSound(named:)` ile verilen dosyayı uygulama paketinde ya da
/// kapsayıcıdaki `Library/Sounds` klasöründe arar; sesler Swift paketinde olduğu için açılışta oraya kopyalanır.
@MainActor
public enum NotificationSoundLibrary {
    static var soundsDirectory: URL? {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first?.appendingPathComponent("Sounds")
    }

    static func bundledURL(for sound: NotificationSound) -> URL? {
        guard let name = sound.fileName else { return nil }
        return Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Sounds")
    }

    /// Eksik ya da boyutu değişmiş dosyaları kopyalar. Her açılışta çağrılabilir (ucuzdur).
    public static func install() {
        guard let directory = soundsDirectory else { return }
        let manager = FileManager.default
        try? manager.createDirectory(at: directory, withIntermediateDirectories: true)
        for sound in NotificationSound.allCases {
            guard let source = bundledURL(for: sound), let name = sound.fileName else { continue }
            let target = directory.appendingPathComponent(name)
            let sourceSize = (try? manager.attributesOfItem(atPath: source.path)[.size] as? Int) ?? -1
            let targetSize = (try? manager.attributesOfItem(atPath: target.path)[.size] as? Int) ?? -2
            guard sourceSize != targetSize else { continue }
            try? manager.removeItem(at: target)
            try? manager.copyItem(at: source, to: target)
        }
    }

    #if canImport(AVFoundation)
    private static var player: AVAudioPlayer?
    #endif

    /// Ayarlar'da seçilen sesi bir kez çalar (titreşim seçildiyse titretir).
    public static func preview(_ sound: NotificationSound) {
        #if os(iOS)
        player?.stop()
        switch sound {
        case .silent:
            return
        case .vibrate:
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        case .standard:
            AudioServicesPlayAlertSound(1007) // sistemin varsayılan bildirim tonu ("Tri-tone")
        default:
            guard let url = bundledURL(for: sound) else { return }
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            player = try? AVAudioPlayer(contentsOf: url)
            player?.play()
        }
        #endif
    }
}
