// swiftlint:disable line_length
// Bu dosya Diyanet İslam İlmihali'nden alınan metinleri olduğu gibi tutar; satırlar metni bölmemek için uzundur.
import Foundation

// Kaynaklar:
// - Kılınış, niyetler, abdest: Diyanet İşleri Başkanlığı, İslam İlmihali (Hanefî), "Abdest Nasıl Alınır?",
//   "Beş Vakit Namazın Kılınışı", "Vitir Namazı", "Cuma Namazının Kılınışı", "Bayram Namazlarının Kılınışı".
// - Sübhâneke'de "ve celle senâük" namazda okunmaz: Din İşleri Yüksek Kurulu, Fetvalar (DİB Yayınları 1066), soru 171.
// - Dua okunuşları: Diyanet Polatlı İlçe Müftülüğü "Namaz Duaları" ve "Namaz Sureleri"; anlamları: Serdivan İlçe Müftülüğü
//   "Dua ve Sûre Kitapçığı". Fâtiha ve İhlâs anlamları: Diyanet Kur'an Yolu meali (uygulamadaki meal).

/// Namazda okunan bir dua, sure veya zikir.
struct Recitation: Hashable, Sendable {
    let name: String
    let okunus: String
    let anlam: String?

    static let tekbir = Recitation(name: "Tekbir", okunus: "Allâhu ekber.", anlam: "Allah en büyüktür.")
    static let subhaneke = Recitation(
        name: "Sübhâneke",
        okunus: "Sübhânekellâhümme ve bi hamdik ve tebârakesmük ve teâlâ ceddük ve lâ ilâhe ğayrük.",
        anlam: "Allah'ım! Sen eksik sıfatlardan pak ve uzaksın. Seni daima böyle tenzih eder ve överim. Senin adın mübarektir. Varlığın her şeyden üstündür. Senden başka ilah yoktur."
    )
    /// Cenaze namazında "ve celle senâük" de okunur (İslam İlmihali).
    static let subhanekeCenaze = Recitation(
        name: "Sübhâneke (cenaze)",
        okunus: "Sübhânekellâhümme ve bi hamdik ve tebârakesmük ve teâlâ ceddük ve celle senâük ve lâ ilâhe ğayrük.",
        anlam: "Allah'ım! Sen eksik sıfatlardan pak ve uzaksın. Seni daima böyle tenzih eder ve överim. Senin adın mübarektir. Varlığın her şeyden üstündür. Senin şanın yücedir. Senden başka ilah yoktur."
    )
    static let cenazeDuasi = Recitation(
        name: "Cenaze duası",
        okunus: "Allâhümmeğfir lihayyinâ ve meyyitinâ ve şâhidinâ ve ğaibinâ ve zekerinâ ve ünsânâ ve sağîrinâ ve kebîrinâ. Allâhümme men ahyeytehû minnâ fe ehyihi ale'l-İslami ve men teveffeytehû minnâ fe teveffehû ale'l-imân.",
        anlam: "Ya Rab! Dirimizi, ölümüzü, burada bulunanlarımızı, bulunmayanlarımızı, erkeğimizi, kadınımızı, küçüğümüzü ve büyüğümüzü bağışla. Ya Rab! Bizden meydana gelecek yeni nesilleri İslam dini üzerine yarat! Bizden eceli gelip öldüreceklerini de iman üzere öldür."
    )
    static let euzuBesmele = Recitation(
        name: "Eûzü – Besmele",
        okunus: "Eûzü billâhi mine'ş-şeytâni'r-racîm. Bismillâhi'r-Rahmâni'r-Rahîm.",
        anlam: nil
    )
    static let besmele = Recitation(name: "Besmele", okunus: "Bismillâhi'r-Rahmâni'r-Rahîm.", anlam: nil)
    static let fatiha = Recitation(
        name: "Fâtiha",
        okunus: "Elhamdü lillâhi rabbi'l-âlemîn. Er-rahmâni'r-rahîm. Mâliki yevmi'd-dîn. İyyâke na'büdü ve iyyâke neste'în. İhdine's-sırâta'l-müstakîm. Sırâta'llezîne en'amte aleyhim ğayri'l-mağdûbi aleyhim ve le'd-dâllîn.",
        anlam: "Hamd, Âlemlerin Rabbi, Rahmân, Rahîm, hesap, mükâfat ve ceza gününün (ahiret gününün) mâliki Allah'a mahsustur. (Allahım!) Yalnız sana ibadet ederiz ve yalnız senden yardım dileriz. Bizi doğru yola, kendilerine nimet verdiklerinin yoluna ilet; gazaba uğrayanlarınkine ve sapıklarınkine değil."
    )
    static let zammiSure = Recitation(
        name: "Zamm-ı sûre (ör. İhlâs)",
        okunus: "Kul hüvallâhü ehad. Allâhü's-samed. Lem yelid ve lem yûled. Ve lem yekün lehû küfüven ehad.",
        anlam: "De ki: O, Allah'tır, bir tektir. Allah Samed'dir. (Her şey O'na muhtaçtır; O, hiçbir şeye muhtaç değildir.) O'ndan çocuk olmamıştır (kimsenin babası değildir). Kendisi de doğmamıştır (kimsenin çocuğu değildir). Hiçbir şey O'na denk ve benzer değildir. — Bildiğiniz başka bir sure de okunabilir."
    )
    static let ruku = Recitation(name: "Sübhâne Rabbiye'l-azîm", okunus: "Sübhâne Rabbiye'l-azîm.", anlam: nil)
    static let semiallahu = Recitation(name: "Semiallâhü limen hamideh", okunus: "Semiallâhü limen hamideh.", anlam: nil)
    static let rabbenaLekelHamd = Recitation(name: "Rabbenâ leke'l-hamd", okunus: "Rabbenâ leke'l-hamd.", anlam: nil)
    static let secde = Recitation(name: "Sübhâne Rabbiye'l-a'lâ", okunus: "Sübhâne Rabbiye'l-a'lâ.", anlam: nil)
    static let ettehiyyatu = Recitation(
        name: "Ettehiyyâtü",
        okunus: "Ettehiyyâtü lillâhi ve's-salavâtü ve't-tayyibât. Esselâmü aleyke eyyühe'n-nebiyyü ve rahmetullâhi ve berakâtüh. Esselâmü aleynâ ve alâ ibâdillâhi's-sâlihîn. Eşhedü en lâ ilâhe illallâh ve eşhedü enne Muhammeden abdühû ve rasûlüh.",
        anlam: "Dil ile, beden ve mal ile yapılan bütün ibadetler Allah'adır. Ey Peygamber! Allah'ın selamı, rahmet ve bereketleri senin üzerine olsun. Selam bizim üzerimize ve Allah'ın bütün iyi kulları üzerine olsun. Şahitlik ederim ki, Allah'tan başka ilah yoktur. Yine şahitlik ederim ki, Muhammed, O'nun kulu ve Peygamberidir."
    )
    static let salli = Recitation(
        name: "Allâhümme Salli",
        okunus: "Allâhümme salli alâ Muhammedin ve alâ âli Muhammed. Kemâ salleyte alâ İbrâhîme ve alâ âli İbrâhîm. İnneke hamîdün mecîd.",
        anlam: "Allah'ım! Muhammed'e ve Muhammed'in ümmetine rahmet eyle; şerefini yücelt. İbrahim'e ve İbrahim'in ümmetine rahmet ettiğin gibi. Şüphesiz övülmeye layık yalnız sensin, şan ve şeref sahibi de sensin."
    )
    static let barik = Recitation(
        name: "Allâhümme Bârik",
        okunus: "Allâhümme bârik alâ Muhammedin ve alâ âli Muhammed. Kemâ bârekte alâ İbrâhîme ve alâ âli İbrâhîm. İnneke hamîdün mecîd.",
        anlam: "Allah'ım! Muhammed'e ve Muhammed'in ümmetine hayır ve bereket ver. İbrahim'e ve İbrahim'in ümmetine verdiğin gibi. Şüphesiz övülmeye layık yalnız sensin, şan ve şeref sahibi de sensin."
    )
    static let rabbenaAtina = Recitation(
        name: "Rabbenâ Âtinâ",
        okunus: "Rabbenâ âtinâ fi'd-dünyâ haseneten ve fi'l-âhirati haseneten ve kınâ azâbe'n-nâr.",
        anlam: "Allah'ım! Bize dünyada iyilik ve güzellik, ahirette de iyilik, güzellik ver. Bizi ateşin azabından koru."
    )
    static let rabbenagfirli = Recitation(
        name: "Rabbenâğfirlî",
        okunus: "Rabbenâğfirlî ve li-vâlideyye ve li'l-mü'minîne yevme yekûmü'l-hisâb.",
        anlam: "Ey bizim Rabbimiz! Beni, annemi, babamı ve bütün mü'minleri hesap gününde (herkesin sorguya çekileceği günde) bağışla."
    )
    static let kunut1 = Recitation(
        name: "Kunut duası 1",
        okunus: "Allâhümme innâ nesteînüke ve nestağfirüke ve nestehdîk. Ve nü'minü bike ve netûbü ileyk. Ve netevekkelü aleyke ve nüsnî aleyke'l-hayra küllehû neşkürüke ve lâ nekfürüke ve nahleu ve netrükü men yefcürük.",
        anlam: "Allah'ım! Senden yardım isteriz, günahlarımızı bağışlamanı isteriz, razı olduğun şeylere hidayet etmeni isteriz. Sana inanırız, sana tevbe ederiz. Sana güveniriz. Bize verdiğin bütün nimetleri bilerek seni hayır ile överiz. Sana şükrederiz. Hiçbir nimetini inkar etmez ve onları başkasından bilmeyiz. Nimetlerini inkar eden ve sana karşı geleni bırakırız."
    )
    static let kunut2 = Recitation(
        name: "Kunut duası 2",
        okunus: "Allâhümme iyyâke na'büdü ve leke nüsallî ve nescüdü ve ileyke nes'â ve nahfidü nercû rahmeteke ve nahşâ azâbeke inne azâbeke bi'l-küffâri mülhık.",
        anlam: "Allah'ım! Biz yalnız sana kulluk ederiz. Namazı yalnız senin için kılarız, ancak sana secde ederiz. Yalnız sana koşar ve sana yaklaştıracak şeyleri kazanmaya çalışırız. İbadetlerini sevinçle yaparız. Rahmetinin devamını ve çoğalmasını dileriz. Azabından korkarız, şüphesiz senin azabın kafirlere ve inançsızlara ulaşır."
    )
    static let selam = Recitation(name: "Selam", okunus: "Esselâmü aleyküm ve rahmetullâh.", anlam: nil)
    static let enteSselam = Recitation(
        name: "Allâhümme ente's-selâm",
        okunus: "Allâhümme ente's-selâmü ve minke's-selâm, tebârekte yâ ze'l-celâli ve'l-ikrâm.",
        anlam: "Allahım! Sen her türlü noksanlıklardan berisin. Selamet ancak sendendir. Ey ululuk ve ikram sahibi!"
    )
}

struct GuideRead: Hashable, Sendable {
    let recitation: Recitation
    var note: String?
}

struct GuideStep: Hashable, Sendable {
    let title: String
    let rekat: String
    let pose: PrayerPose
    let body: String
    var reads: [GuideRead] = []
}

/// Bir namazın tek bölümü (ör. öğlenin ilk sünneti).
struct PrayerUnit: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case sunnah, farz, vitir, bayram, cenaze, sehiv }

    let title: String
    let rekats: Int
    let kind: Kind
    /// İkindinin sünneti ve yatsının ilk sünneti: ilk oturuşta Salli-Bârik, üçüncü rekatta Sübhâneke okunur.
    var isGayriMuekked = false
    /// İmama uyan cemaat Fâtiha ve sure okumaz, imamı dinler (cuma farzı).
    var followsImam = false
    let niyet: String
    var note: String?

    var subtitle: String { "\(rekats) rekat" }
    var steps: [GuideStep] { NamazGuide.steps(for: self) }
    func steps(isFemale: Bool) -> [GuideStep] { NamazGuide.steps(for: self, isFemale: isFemale) }
}

struct PrayerGuide: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let units: [PrayerUnit]
    var note: String?

    var summary: String { units.map { "\($0.rekats) \($0.title.lowercased(with: Locale(identifier: "tr_TR")))" }.joined(separator: " · ") }
}

enum NamazGuide {
    static let all: [PrayerGuide] = [
        PrayerGuide(id: "sabah", title: "Sabah", units: [
            PrayerUnit(title: "Sünnet", rekats: 2, kind: .sunnah, niyet: "Niyet ettim Allah rızası için bugünkü sabah namazının sünnetini kılmaya"),
            PrayerUnit(title: "Farz", rekats: 2, kind: .farz, niyet: "Niyet ettim Allah rızası için bugünkü sabah namazının farzını kılmaya", note: ikamet),
        ]),
        PrayerGuide(id: "ogle", title: "Öğle", units: [
            PrayerUnit(title: "İlk sünnet", rekats: 4, kind: .sunnah, niyet: "Niyet ettim Allah rızası için bugünkü öğle namazının ilk sünnetini kılmaya"),
            PrayerUnit(title: "Farz", rekats: 4, kind: .farz, niyet: "Niyet ettim Allah rızası için bugünkü öğle namazının farzını kılmaya", note: ikamet),
            PrayerUnit(title: "Son sünnet", rekats: 2, kind: .sunnah, niyet: "Niyet ettim Allah rızası için bugünkü öğle namazının son sünnetini kılmaya"),
        ]),
        PrayerGuide(id: "ikindi", title: "İkindi", units: [
            PrayerUnit(title: "Sünnet", rekats: 4, kind: .sunnah, isGayriMuekked: true, niyet: "Niyet ettim Allah rızası için bugünkü ikindi namazının sünnetini kılmaya"),
            PrayerUnit(title: "Farz", rekats: 4, kind: .farz, niyet: "Niyet ettim Allah rızası için bugünkü ikindi namazının farzını kılmaya", note: ikamet),
        ]),
        PrayerGuide(id: "aksam", title: "Akşam", units: [
            PrayerUnit(title: "Farz", rekats: 3, kind: .farz, niyet: "Niyet ettim Allah rızası için bugünkü akşam namazının farzını kılmaya", note: ikamet),
            PrayerUnit(title: "Sünnet", rekats: 2, kind: .sunnah, niyet: "Niyet ettim Allah rızası için bugünkü akşam namazının sünnetini kılmaya"),
        ]),
        PrayerGuide(id: "yatsi", title: "Yatsı", units: [
            PrayerUnit(title: "İlk sünnet", rekats: 4, kind: .sunnah, isGayriMuekked: true, niyet: "Niyet ettim Allah rızası için bu gecenin yatsı namazının sünnetini kılmaya"),
            PrayerUnit(title: "Farz", rekats: 4, kind: .farz, niyet: "Niyet ettim Allah rızası için bu gecenin yatsı namazının farzını kılmaya", note: ikamet),
            PrayerUnit(title: "Son sünnet", rekats: 2, kind: .sunnah, niyet: "Niyet ettim Allah rızası için bu gecenin yatsı namazının son sünnetini kılmaya"),
        ], note: "Yatsıdan sonra vitir namazı kılınır."),
        PrayerGuide(id: "vitir", title: "Vitir", units: [
            PrayerUnit(title: "Vacip", rekats: 3, kind: .vitir, niyet: "Niyet ettim Allah rızası için bu gecenin vitir namazını kılmaya"),
        ], note: "Vitir namazı vaciptir; yatsının vaktinde, yatsı namazından sonra kılınır. Her rekatında Fâtiha ve sure okunur."),
        PrayerGuide(id: "cuma", title: "Cuma", units: [
            PrayerUnit(title: "İlk sünnet", rekats: 4, kind: .sunnah, niyet: "Niyet ettim Allah rızası için bugünkü cuma namazının ilk sünnetini kılmaya"),
            PrayerUnit(title: "Farz", rekats: 2, kind: .farz, followsImam: true, niyet: "Niyet ettim Allah rızası için bugünkü cuma namazının farzını kılmaya, uydum imama",
                       note: "Hutbe bitince ikamet getirilir ve farz imamla cemaatle kılınır."),
            PrayerUnit(title: "Son sünnet", rekats: 4, kind: .sunnah, niyet: "Niyet ettim Allah rızası için cumanın son sünnetini kılmaya"),
        ], note: "Cuma namazı öğle namazının yerine geçer. İlk sünnetten sonra hatip minbere çıkar, camide ikinci ezan okunur ve hutbe okunur. Zuhr-i âhir kılmak zorunlu değildir; dileyen kılabilir. Kadınlara cuma namazı farz değildir; camiye gidip kılarlarsa namazları sahih olur ve öğle namazının yerine geçer."),
        PrayerGuide(id: "bayram", title: "Bayram", units: [
            PrayerUnit(title: "Vacip", rekats: 2, kind: .bayram, followsImam: true, niyet: "Niyet ettim Allah rızası için Ramazan Bayramı namazını kılmaya, uydum imama",
                       note: "Bayram namazında ezan okunmaz, ikamet getirilmez."),
        ], note: "Bayram namazı vaciptir ve cemaatle kılınır. Kurban Bayramı'nda “Niyet ettim Allah rızası için Kurban Bayramı namazını kılmaya, uydum imama” diye niyet edilir; gerisi aynıdır. Hutbe namazdan sonra okunur."),
    ]

    /// Beş vakit dışındaki namaz ve secdeler.
    static let others: [PrayerGuide] = [
        PrayerGuide(id: "sehiv", title: "Sehiv secdesi", units: [
            PrayerUnit(title: "Sehiv", rekats: 1, kind: .sehiv, niyet: ""),
        ], note: "Namazda farzlardan veya vaciplerden biri unutularak geciktirilir ya da vaciplerden biri terk edilirse namazın sonunda sehiv secdesi yapılır."),
        PrayerGuide(id: "cenaze", title: "Cenaze namazı", units: [
            PrayerUnit(title: "Cenaze", rekats: 1, kind: .cenaze,
                       niyet: "Niyet ettim Allah rızası için hazır olan cenaze namazını kılmaya, şu erkek için duaya, uydum imama"),
        ], note: "Cenaze namazı ayakta kılınır; rükû ve secde yoktur. Niyette ölü kadınsa “şu kadın için duaya”, erkek çocuğuysa “şu erkek çocuğu için duaya”, kız çocuğuysa “şu kız çocuğu için duaya” denir. Bilmeyen “imamın namazını kılacağı şu cenaze namazını kılmaya, ölü için duaya, uydum imama” diye niyet eder."),
    ]

    private static let ikamet = "İkamet getirilir (erkekler için)."

    /// Kadınlarda farklı yapılan kısımlar (Diyanet İslam İlmihali, namazın sünnetleri).
    fileprivate struct Wording {
        let isFemale: Bool
        var raiseHands: String { isFemale ? "Eller, parmak uçları omuz hizasına gelecek şekilde kaldırılıp" : "Eller kulak hizasına kaldırılıp" }
        var bindHands: String { isFemale ? "sağ el sol elin üzerinde olacak şekilde göğüs üstüne konur" : "göbek altında bağlanır" }
        var standingFirst: String { isFemale ? "Eller göğüs üstünde, gözler secde yerinde." : "Eller göbek altında bağlı, gözler secde yerinde." }
        var ruku: String {
            isFemale ? "“Allâhu ekber” diyerek rükûa varılır; parmaklar açılmadan eller dizlerin üzerine konur, dizler biraz bükük, sırt biraz meyilli olur."
                : "“Allâhu ekber” diyerek rükûa varılır; eller dizlere konur, sırt düz tutulur."
        }
        var secde: String {
            isFemale ? "“Allâhu ekber” diyerek secdeye varılır: yere önce dizler, sonra eller, daha sonra alın ve burun konur. Kollar yanlara, karın uyluklara yapıştırılarak yere doğru alçalınır."
                : "“Allâhu ekber” diyerek secdeye varılır: yere önce dizler, sonra eller, daha sonra alın ve burun konur."
        }
        var sit: String { isFemale ? "“Allâhu ekber” diyerek ayaklar sağ tarafa yatık çıkarılıp sol kalça üzerine oturulur." : "“Allâhu ekber” diyerek oturulur." }
    }

    static func steps(for unit: PrayerUnit, isFemale: Bool = false) -> [GuideStep] {
        let words = Wording(isFemale: isFemale)
        switch unit.kind {
        case .cenaze: return cenazeSteps(unit: unit, words: words)
        case .sehiv: return sehivSteps(words: words)
        default: break
        }
        var steps: [GuideStep] = []
        for rekat in 1...unit.rekats {
            let label = "\(rekat). rekat"
            let isLast = rekat == unit.rekats

            if rekat == 1 {
                // Ezan ve ikamet kadınlara mekruhtur; ikamet notu yalnızca erkeklere gösterilir.
                let note = isFemale && unit.note == ikamet ? nil : unit.note
                let prefix = note.map { $0 + " " } ?? ""
                steps.append(GuideStep(title: "Niyet ve iftitah tekbiri", rekat: label, pose: .tekbir,
                                       body: prefix + "“\(unit.niyet)” diye niyet edilir. \(words.raiseHands) “Allâhu ekber” denir ve \(words.bindHands).",
                                       reads: [GuideRead(recitation: .tekbir)]))
            }

            if unit.kind == .bayram {
                steps += bayramStanding(rekat: rekat, label: label, words: words)
            } else {
                steps.append(standing(unit: unit, rekat: rekat, label: label, words: words))
                if unit.kind == .vitir && isLast {
                    steps.append(GuideStep(title: "Kunut tekbiri", rekat: label, pose: .tekbir,
                                           body: "Sure bitince \(words.raiseHands.prefix(1).lowercased() + words.raiseHands.dropFirst()) “Allâhu ekber” denir ve eller tekrar bağlanır.",
                                           reads: [GuideRead(recitation: .tekbir)]))
                    steps.append(GuideStep(title: "Kunut duaları", rekat: label, pose: .kiyam,
                                           body: "Eller bağlı iken Kunut duaları okunur. Bilmeyen, “Rabbenâ âtinâ…” duasını ya da üç kez “Allâhümmağfirlî” okur veya üç kez “Yâ Rabbi” der.",
                                           reads: [GuideRead(recitation: .kunut1), GuideRead(recitation: .kunut2)]))
                }
            }

            let rukuBody = unit.kind == .bayram && rekat == 2
                ? "Dördüncü “Allâhu ekber” ile eller kaldırılmadan rükûa varılır" + words.ruku.drop { $0 != ";" }
                : words.ruku
            steps.append(GuideStep(title: "Rükû", rekat: label, pose: .ruku, body: rukuBody,
                                   reads: [GuideRead(recitation: .ruku, note: "3 kez")]))
            steps.append(GuideStep(title: "Rükûdan doğrulma", rekat: label, pose: .kavme,
                                   body: "“Semiallâhü limen hamideh” diyerek doğrulunur, ayakta “Rabbenâ leke'l-hamd” denir.",
                                   reads: [GuideRead(recitation: .semiallahu, note: "doğrulurken"), GuideRead(recitation: .rabbenaLekelHamd, note: "ayakta")]))
            steps.append(GuideStep(title: "Birinci secde", rekat: label, pose: .secde,
                                   body: words.secde,
                                   reads: [GuideRead(recitation: .secde, note: "3 kez")]))
            steps.append(GuideStep(title: "İki secde arası", rekat: label, pose: .celse,
                                   body: "“Allâhu ekber” diyerek secdeden kalkılıp oturulur; “Sübhânallah” diyecek kadar beklenir."))
            steps.append(GuideStep(title: "İkinci secde", rekat: label, pose: .secde,
                                   body: "“Allâhu ekber” diyerek ikinci defa secdeye varılır.",
                                   reads: [GuideRead(recitation: .secde, note: "3 kez")]))

            if isLast {
                steps.append(GuideStep(title: "Son oturuş", rekat: label, pose: .celse,
                                       body: "\(words.sit) Sırasıyla okunur:",
                                       reads: [.init(recitation: .ettehiyyatu), .init(recitation: .salli), .init(recitation: .barik),
                                               .init(recitation: .rabbenaAtina), .init(recitation: .rabbenagfirli)]))
                steps.append(GuideStep(title: "Sağa selam", rekat: label, pose: .selamSag,
                                       body: "Baş sağa çevrilerek “Esselâmü aleyküm ve rahmetullâh” denir.",
                                       reads: [GuideRead(recitation: .selam)]))
                var last = GuideStep(title: "Sola selam", rekat: label, pose: .selamSol,
                                     body: "Sonra baş sola çevrilerek “Esselâmü aleyküm ve rahmetullâh” denir. Namaz tamamlanır.",
                                     reads: [GuideRead(recitation: .selam)])
                if unit.kind == .farz {
                    last = GuideStep(title: last.title, rekat: label, pose: .selamSol,
                                     body: last.body + " Farzdan sonra “Allâhümme ente's-selâm…” denir.",
                                     reads: [GuideRead(recitation: .selam), GuideRead(recitation: .enteSselam, note: "farzdan sonra")])
                }
                steps.append(last)
            } else if rekat == 2 {
                var reads = [GuideRead(recitation: .ettehiyyatu)]
                var body = words.sit
                if unit.isGayriMuekked {
                    reads += [GuideRead(recitation: .salli), GuideRead(recitation: .barik)]
                    body += " Bu oturuşta Ettehiyyâtü, Allâhümme Salli ve Bârik okunur."
                } else {
                    body += " Bu oturuşta yalnız Ettehiyyâtü okunur."
                }
                steps.append(GuideStep(title: "İlk oturuş", rekat: label, pose: .celse,
                                       body: body + " Sonra “Allâhu ekber” diyerek üçüncü rekata kalkılır.", reads: reads))
            }
        }
        return steps
    }

    private static func standing(unit: PrayerUnit, rekat: Int, label: String, words: Wording) -> GuideStep {
        let opensWithSubhaneke = rekat == 1 || (rekat == 3 && unit.isGayriMuekked)
        let readsSure = unit.kind != .farz || rekat <= 2
        var reads: [GuideRead] = []
        var body = rekat == 1 ? words.standingFirst : "“Allâhu ekber” diyerek ayağa kalkılır ve eller bağlanır."

        if unit.followsImam {
            if opensWithSubhaneke { reads.append(GuideRead(recitation: .subhaneke)) }
            body += " İmam Fâtiha ve sure okur; imama uyan cemaat okumaz, dinler."
            return GuideStep(title: "Kıyam", rekat: label, pose: .kiyam, body: body, reads: reads)
        }

        if opensWithSubhaneke {
            reads += [GuideRead(recitation: .subhaneke), GuideRead(recitation: .euzuBesmele)]
            if rekat == 3 { body += " Bu rekata Sübhâneke ile başlanır." }
        } else {
            reads.append(GuideRead(recitation: .besmele))
        }
        reads.append(GuideRead(recitation: .fatiha))
        if readsSure {
            reads.append(GuideRead(recitation: .zammiSure))
        } else {
            body += " Bu rekatta Fâtiha'dan sonra sure okunmaz."
        }
        return GuideStep(title: "Kıyam", rekat: label, pose: .kiyam, body: body + " Sırasıyla okunur:", reads: reads)
    }

    /// Bayram namazında kıyam ve zevaid tekbirleri (birinci rekatta kıraatten önce, ikincide sonra üçer tekbir).
    private static func bayramStanding(rekat: Int, label: String, words: Wording) -> [GuideStep] {
        var steps: [GuideStep] = []
        func zevaid(_ number: Int) -> GuideStep {
            GuideStep(title: "\(number). zevaid tekbiri", rekat: label, pose: .tekbir,
                      body: "İmam yüksek sesle, cemaat gizlice “Allâhu ekber” der; \(words.isFemale ? "eller, parmak uçları omuz hizasına gelecek şekilde" : "eller kulak hizasına") kaldırılır.",
                      reads: [GuideRead(recitation: .tekbir)])
        }
        let release = GuideStep(title: "Eller salıverilir", rekat: label, pose: .standing,
                                body: "Eller yanlara salıverilir ve kısa bir süre durulur.")
        if rekat == 1 {
            steps.append(GuideStep(title: "Sübhâneke", rekat: label, pose: .kiyam,
                                   body: "İmam da cemaat da Sübhâneke'yi gizlice okur.", reads: [GuideRead(recitation: .subhaneke)]))
            steps += [zevaid(1), release, zevaid(2), release, zevaid(3)]
            steps.append(GuideStep(title: "Kıyam", rekat: label, pose: .kiyam,
                                   body: "Üçüncü tekbirden sonra eller salıverilmeden bağlanır. İmam gizlice Eûzü-Besmele, açıktan Fâtiha ve sure okur; cemaat bir şey okumaz, imamı dinler."))
        } else {
            steps.append(GuideStep(title: "Kıyam", rekat: label, pose: .kiyam,
                                   body: "“Allâhu ekber” diyerek ayağa kalkılır ve eller bağlanır. İmam gizlice Besmele, açıktan Fâtiha ve bir sure okur; cemaat dinler."))
            steps += [zevaid(4), release, zevaid(5), release, zevaid(6)]
            steps.append(GuideStep(title: "Eller salıverilir", rekat: label, pose: .standing,
                                   body: "Üçüncü tekbirden sonra eller bağlanmaz, yanlara salıverilir."))
        }
        return steps
    }
}

extension NamazGuide {
    /// Cenaze namazı: ayakta dört tekbir, rükû ve secde yok, selam ayakta verilir.
    fileprivate static func cenazeSteps(unit: PrayerUnit, words: Wording) -> [GuideStep] {
        let label = "Ayakta"
        return [
            GuideStep(title: "Niyet ve birinci tekbir", rekat: label, pose: .tekbir,
                      body: "Cenaze cemaatin önüne konur, imam ölünün göğsü hizasında durur. “\(unit.niyet)” diye niyet edilir. İmam yüksek sesle, cemaat gizlice “Allâhu ekber” der; \(words.raiseHands.prefix(1).lowercased() + words.raiseHands.dropFirst()) \(words.bindHands).",
                      reads: [GuideRead(recitation: .tekbir)]),
            GuideStep(title: "Sübhâneke", rekat: label, pose: .kiyam,
                      body: "İmam ve cemaat gizlice Sübhâneke'yi okur. Diğer namazlarda okunmayan “ve celle senâük” cümlesi de okunur.",
                      reads: [GuideRead(recitation: .subhanekeCenaze)]),
            GuideStep(title: "İkinci tekbir", rekat: label, pose: .kiyam,
                      body: "Eller kaldırılmadan “Allâhu ekber” denir. İmam ve cemaat gizlice Allâhümme Salli ve Bârik'i okur.",
                      reads: [GuideRead(recitation: .tekbir, note: "eller kaldırılmaz"), GuideRead(recitation: .salli), GuideRead(recitation: .barik)]),
            GuideStep(title: "Üçüncü tekbir", rekat: label, pose: .kiyam,
                      body: "Eller kaldırılmadan “Allâhu ekber” denir ve cenaze duası okunur. Ardından ölünün durumuna göre (erkek, kadın, çocuk) ilgili dua okunur. Cenaze duasını bilmeyen Kunut dualarını, onu da bilmeyen “Rabbenâ âtinâ…” ayetini okur.",
                      reads: [GuideRead(recitation: .tekbir, note: "eller kaldırılmaz"), GuideRead(recitation: .cenazeDuasi)]),
            GuideStep(title: "Dördüncü tekbir", rekat: label, pose: .kiyam,
                      body: "Eller kaldırılmadan tekrar “Allâhu ekber” denir; bir şey okunmaz.",
                      reads: [GuideRead(recitation: .tekbir, note: "eller kaldırılmaz")]),
            GuideStep(title: "Sağa selam", rekat: label, pose: .selamSagAyakta,
                      body: "Baş sağa çevrilerek “Esselâmü aleyküm ve rahmetullâh” denir.", reads: [GuideRead(recitation: .selam)]),
            GuideStep(title: "Sola selam", rekat: label, pose: .selamSolAyakta,
                      body: "Sonra baş sola çevrilerek “Esselâmü aleyküm ve rahmetullâh” denir. Cenaze namazı tamamlanır.",
                      reads: [GuideRead(recitation: .selam)]),
        ]
    }

    /// Sehiv secdesi: son oturuşta yalnız Ettehiyyâtü, sağa selam, iki secde, oturuş dualarıyla iki tarafa selam.
    fileprivate static func sehivSteps(words: Wording) -> [GuideStep] {
        let label = "Namazın sonunda"
        return [
            GuideStep(title: "Son oturuş", rekat: label, pose: .celse,
                      body: "Namazın son oturuşunda yalnız Ettehiyyâtü okunur.", reads: [GuideRead(recitation: .ettehiyyatu)]),
            GuideStep(title: "Sağa selam", rekat: label, pose: .selamSag,
                      body: "Yalnız sağ tarafa selam verilir.", reads: [GuideRead(recitation: .selam)]),
            GuideStep(title: "Birinci secde", rekat: label, pose: .secde,
                      body: "“Allâhu ekber” diyerek secdeye varılır.", reads: [GuideRead(recitation: .secde, note: "3 kez")]),
            GuideStep(title: "İki secde arası", rekat: label, pose: .celse, body: "“Allâhu ekber” denilerek kalkılıp oturulur."),
            GuideStep(title: "İkinci secde", rekat: label, pose: .secde,
                      body: "Tekrar “Allâhu ekber” diyerek ikinci defa secdeye varılır.", reads: [GuideRead(recitation: .secde, note: "3 kez")]),
            GuideStep(title: "Oturuş", rekat: label, pose: .celse,
                      body: "\(words.sit) Sırasıyla okunur:",
                      reads: [.init(recitation: .ettehiyyatu), .init(recitation: .salli), .init(recitation: .barik), .init(recitation: .rabbenaAtina)]),
            GuideStep(title: "Sağa selam", rekat: label, pose: .selamSag,
                      body: "Baş sağa çevrilerek “Esselâmü aleyküm ve rahmetullâh” denir.", reads: [GuideRead(recitation: .selam)]),
            GuideStep(title: "Sola selam", rekat: label, pose: .selamSol,
                      body: "Sonra sola selam verilir. Sehiv secdesi tamamlanır.", reads: [GuideRead(recitation: .selam)]),
        ]
    }
}

/// Teyemmümün yapılışı (Diyanet İslam İlmihali). Farzları ikidir: niyet ve iki vuruşla yüzü ve kolları mesh.
enum TeyemmumGuide {
    static let steps: [AbdestStep] = [
        AbdestStep(title: "Hazırlık", body: "Kollar dirseklerin yukarısına kadar sıvanır.", systemImage: "figure.stand"),
        AbdestStep(title: "Niyet", body: "Ne için teyemmüm edilecekse ona niyet edilir; besmele ile başlanır.", systemImage: "heart", isFarz: true),
        AbdestStep(title: "Birinci vuruş", body: "Parmaklar açık hâlde eller temiz bir toprağa veya toprak cinsinden bir şeyin üzerine konur. Eller önce ileri sürülür, sonra geri çekilerek kaldırılır; yan yana getirilip birbirine hafifçe vurularak silkelenir.", systemImage: "hand.raised"),
        AbdestStep(title: "Yüz", body: "Ellerin içiyle yüzün tamamı bir kere mesh edilir.", systemImage: "face.smiling", isFarz: true),
        AbdestStep(title: "İkinci vuruş", body: "Eller ikinci defa toprağa vurulur.", systemImage: "hand.raised"),
        AbdestStep(title: "Kollar", body: "Sol elin içiyle sağ kol, sağ elin içiyle sol kol dirseklerle beraber bir kere mesh edilir.", systemImage: "hand.raised.fingers.spread", isFarz: true),
    ]

    static let footer = "Su bulunamadığında veya kullanılamadığında abdest ve gusül yerine teyemmüm edilir; ikisi için yapılışı aynıdır. Teyemmümün farzları ikidir: niyet etmek ve elleri temiz toprağa vurup birinci vuruşta yüzü, ikinci vuruşta kolları mesh etmek. Kaynak: Diyanet İslam İlmihali."
}

/// Abdestin alınışı (Diyanet İslam İlmihali).
struct AbdestStep: Hashable, Sendable {
    let title: String
    let body: String
    let systemImage: String
    var isFarz = false

    static let all: [AbdestStep] = [
        AbdestStep(title: "Hazırlık", body: "Kollar dirseklerin yukarısına kadar sıvanır. Mümkünse yüksekçe bir yerde durulur ve kıbleye karşı dönülür.", systemImage: "figure.stand"),
        AbdestStep(title: "Niyet", body: "“Niyet ettim Allah rızası için abdest almaya” diye niyet edilir; “Eûzü billâhi mine'ş-şeytâni'r-racîm. Bismillâhi'r-Rahmâni'r-Rahîm” denir.", systemImage: "heart"),
        AbdestStep(title: "Eller", body: "Eller bileklere kadar üç kez yıkanır. Parmak araları hilallenir; yüzük varsa oynatılarak altı yıkanır.", systemImage: "hand.raised"),
        AbdestStep(title: "Ağız", body: "Sağ avuçla ağza üç kez su alınır ve her defasında iyice çalkalanır.", systemImage: "mouth"),
        AbdestStep(title: "Burun", body: "Sağ avuçla buruna üç kez su çekilir ve her defasında sol elle sümkürülerek temizlenir.", systemImage: "nose"),
        AbdestStep(title: "Yüz", body: "Alnın üst tarafından başlanarak yüzün her tarafı üç kez yıkanır. Sakal varsa parmaklarla aralanır; seyrekse suyun deriye ulaşması sağlanır.", systemImage: "face.smiling", isFarz: true),
        AbdestStep(title: "Kollar", body: "Önce sağ kol, sonra sol kol dirseklerle beraber üçer kez yıkanır.", systemImage: "hand.raised.fingers.spread", isFarz: true),
        AbdestStep(title: "Baş", body: "Eller ıslatılır; sağ elin içi ve parmaklarla başın dörtte biri mesh edilir (farz). Sünnete uyarak iki elle başın önünden arkasına doğru tamamı mesh edilebilir.", systemImage: "person.crop.circle", isFarz: true),
        AbdestStep(title: "Kulaklar", body: "Şehadet parmaklarıyla kulakların içi, başparmaklarla dışı mesh edilir. Elde ıslaklık kalmadıysa eller yeniden ıslatılır.", systemImage: "ear"),
        AbdestStep(title: "Boyun", body: "Yeni suya gerek olmadan iki elin arkasıyla boyun mesh edilir.", systemImage: "hand.wave"),
        AbdestStep(title: "Ayaklar", body: "Önce sağ, sonra sol ayak topuklarla beraber üçer kez yıkanır. Parmak uçlarından başlanır; parmak aralarının temizliğine sağ ayağın küçük parmağından başlanıp sol ayağın küçük parmağında bitirilir.", systemImage: "shoeprints.fill", isFarz: true),
        AbdestStep(title: "Kelime-i şehadet", body: "Sonra kıbleye karşı Kelime-i şehadet getirilir. Böylece abdest usulüne göre alınmış olur.", systemImage: "sparkles"),
    ]
}
