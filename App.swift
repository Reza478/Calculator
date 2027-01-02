import SwiftUI
import AVFoundation
import UIKit

struct Verb: Codable, Hashable {
    let inf: String
    let pres: [String]
    let prat: String
    let perf: String
    let past: [String]
    let imp: [String]
    let k1: [String]
    let k2: [String]
    let kasus: String
    var short: String { "er \(pres[2]) · \(prat) · \(perf)" }
}

struct Word: Codable, Identifiable, Hashable {
    let n: Int
    let c: Int
    let de: String
    let ex: String
    let fa: String
    let exfa: String
    let op: String
    let verb: Verb?
    let syn: String
    let ant: String
    let komp: String?
    let sup: String?
    let lv: Int
    let pos: String
    let kasus: String?
    let en: String?
    let exen: String?
    let rek: String?
    var meaning: String { isEnglish ? (en ?? fa) : fa }
    var exMeaning: String { isEnglish ? (exen ?? exfa) : exfa }
    var title: String { verb?.inf ?? de }
    var id: Int { n }
    var color: Color {
        if de.hasPrefix("der ") { return .blue }
        if de.hasPrefix("die ") { return .red }
        if de.hasPrefix("das ") { return .green }
        return .primary
    }
}

struct Category: Codable {
    let de: String
    let group: String
    let fa: String
    let lv: Int
}

struct Book: Codable {
    let categories: [Category]
    let words: [Word]
    static let shared: Book = {
        guard let url = Bundle.main.url(forResource: "words", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let book = try? JSONDecoder().decode(Book.self, from: data)
        else { return Book(categories: [], words: []) }
        return book
    }()
    func groups(_ level: Int) -> [String] {
        var out: [String] = []
        for c in categories where c.lv == level && !out.contains(c.group) { out.append(c.group) }
        return out
    }
}

let levels = ["A1", "A2", "B1", "B2", "C1", "C2"]
let levelColors: [Color] = [
    Color(red: 0.76, green: 0.07, blue: 0.12),
    Color(red: 0.07, green: 0.52, blue: 0.24),
    Color(red: 0.08, green: 0.38, blue: 0.80),
    Color(red: 0.50, green: 0.30, blue: 0.16),
    Color(red: 0.86, green: 0.22, blue: 0.52),
    Color(red: 0.36, green: 0.24, blue: 0.70)
]

func pool(_ level: Int) -> [Word] {
    level < 0 ? Book.shared.words : Book.shared.words.filter { $0.lv == level }
}

final class Store: ObservableObject {
    @Published var known: Set<Int> { didSet { d.set(Array(known), forKey: "known") } }
    @Published var stars: Set<Int> { didSet { d.set(Array(stars), forKey: "stars") } }
    @Published var boxes: [String: Int] { didSet { d.set(boxes, forKey: "boxes") } }
    @Published var due: [String: Double] { didSet { d.set(due, forKey: "due") } }
    @Published var streak: Int { didSet { d.set(streak, forKey: "streak") } }
    @Published var xp: Int { didSet { d.set(xp, forKey: "xp") } }
    @Published var today: Int { didSet { d.set(today, forKey: "today") } }
    private var lastDay: Double { didSet { d.set(lastDay, forKey: "lastDay") } }
    private let d = UserDefaults.standard
    private let voice = AVSpeechSynthesizer()

    init() {
        let u = UserDefaults.standard
        known = Set(u.array(forKey: "known") as? [Int] ?? [])
        stars = Set(u.array(forKey: "stars") as? [Int] ?? [])
        boxes = u.dictionary(forKey: "boxes") as? [String: Int] ?? [:]
        due = u.dictionary(forKey: "due") as? [String: Double] ?? [:]
        streak = u.integer(forKey: "streak")
        today = u.integer(forKey: "today")
        xp = u.integer(forKey: "xp")
        lastDay = u.double(forKey: "lastDay")
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        refreshDay()
    }

    func refreshDay() {
        let cal = Calendar.current
        let last = Date(timeIntervalSince1970: lastDay)
        if !cal.isDateInToday(last) {
            today = 0
            if !cal.isDateInYesterday(last) { streak = 0 }
        }
    }

    func answer(_ id: Int, correct: Bool) {
        refreshDay()
        if !Calendar.current.isDateInToday(Date(timeIntervalSince1970: lastDay)) {
            streak += 1
            lastDay = Date().timeIntervalSince1970
        }
        today += 1
        xp += correct ? 10 : 2
        let key = String(id)
        let box = correct ? min((boxes[key] ?? 0) + 1, 5) : 0
        boxes[key] = box
        let days: [Double] = [0, 1, 3, 7, 14, 30]
        due[key] = Date().timeIntervalSince1970 + days[box] * 86400
        if correct { known.insert(id) } else { known.remove(id) }
        UINotificationFeedbackGenerator().notificationOccurred(correct ? .success : .warning)
    }

    var dueWords: [Word] {
        let now = Date().timeIntervalSince1970
        return Book.shared.words.filter { (due[String($0.n)] ?? .infinity) <= now }
    }

    func reset() {
        known = []; stars = []; boxes = [:]; due = [:]; streak = 0; today = 0; xp = 0; lastDay = 0
    }

    func toggleStar(_ id: Int) {
        if stars.contains(id) { stars.remove(id) } else { stars.insert(id) }
    }

    func say(_ text: String) {
        let clean = text.components(separatedBy: " -")[0]
            .components(separatedBy: " ¨")[0]
            .components(separatedBy: " (")[0]
        let speech = AVSpeechUtterance(string: clean)
        speech.voice = AVSpeechSynthesisVoice(language: "de-DE")
        speech.rate = UserDefaults.standard.bool(forKey: "slow") ? 0.3 : 0.45
        voice.speak(speech)
    }
}

let brand = Color(red: 0.757, green: 0.071, blue: 0.122)
let brandGradient = LinearGradient(colors: [Color(red: 0.76, green: 0.07, blue: 0.12), Color(red: 0.95, green: 0.32, blue: 0.22), Color(red: 1.0, green: 0.58, blue: 0.20)], startPoint: .topLeading, endPoint: .bottomTrailing)

let groupColors: [Color] = [.pink, .red, .purple, .orange, .brown, .indigo, .blue, .cyan, .green, .teal, .mint, .pink, .purple, .orange, .blue]
func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(uiColor: UIColor { t in
        let v = t.userInterfaceStyle == .dark ? dark : light
        return UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    })
}
let cardColor = dyn(0xFFFFFF, 0x1F1A1D)
let canvas = LinearGradient(colors: [dyn(0xFDF1F3, 0x120E10), dyn(0xF7F4FB, 0x0E0C12)], startPoint: .top, endPoint: .bottom)

@main
struct WortApp: App {
    @StateObject private var store = Store()
    @AppStorage("tab") private var tab = 0
    @AppStorage("theme") private var theme = 0
    @AppStorage("seen") private var seen = false
    @AppStorage("lang") private var lang = ""
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                HomeView().tabItem { Label(L("خانه", "Home"), systemImage: "house.fill") }.tag(0)
                SearchView().tabItem { Label(L("جستجو", "Search"), systemImage: "magnifyingglass") }.tag(1)
                GrammarView().tabItem { Label(L("گرامر", "Grammar"), systemImage: "graduationcap.fill") }.tag(2)
                PracticeView().tabItem { Label(L("تمرین", "Practice"), systemImage: "bolt.fill") }.tag(3)
                ProfileView().tabItem { Label(L("پروفایل", "Profile"), systemImage: "person.fill") }.tag(4)
            }
            .id(lang)
            .environmentObject(store)
            .environment(\.layoutDirection, lang == "en" ? .leftToRight : .rightToLeft)
            .tint(brand)
            .preferredColorScheme(theme == 1 ? .light : theme == 2 ? .dark : nil)
            .onChange(of: phase) { _ in store.refreshDay() }
            .fullScreenCover(isPresented: Binding(get: { !seen || lang.isEmpty }, set: { seen = !$0 })) {
                Onboarding(seen: $seen).environment(\.layoutDirection, lang == "en" ? .leftToRight : .rightToLeft)
            }
        }
    }
}

func words(inGroup group: String, level: Int) -> [Word] {
    let cats = Book.shared.categories
    return Book.shared.words.filter { $0.lv == level && cats[$0.c].group == group }
}

func icon(_ group: String) -> String {
    let map = [("خانواده", "person.2.fill"), ("شخصیت", "face.smiling.fill"), ("احساسات", "face.smiling.fill"),
               ("صحت", "heart.fill"), ("لباس", "tshirt.fill"), ("خوردن", "fork.knife"), ("خانه", "house.fill"),
               ("وقت", "clock.fill"), ("مکتب", "book.fill"), ("آموزش", "book.fill"), ("کارهای", "figure.walk"),
               ("کار", "briefcase.fill"), ("خرید", "cart.fill"), ("سفر", "tram.fill"), ("طبیعت", "leaf.fill"),
               ("توصیف", "paintpalette.fill"), ("رسانه", "play.tv.fill"), ("تفریح", "gamecontroller.fill"),
               ("سیاست", "building.columns.fill"), ("علم", "graduationcap.fill"), ("گفتگو", "bubble.left.and.bubble.right.fill"),
               ("تفکر", "brain.head.profile"), ("اشیا", "wrench.and.screwdriver.fill"), ("فعل", "figure.run")]
    return map.first { group.contains($0.0) }?.1 ?? "textformat.abc"
}

struct Panel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(cardColor)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: brand.opacity(0.08), radius: 12, y: 5)
    }
}

struct IconBadge: View {
    let name: String
    let color: Color
    var body: some View {
        Image(systemName: name)
            .font(.title2)
            .foregroundStyle(color.gradient)
            .frame(width: 54, height: 54)
            .background(color.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct Ring: View {
    let part: Double
    let color: Color
    var size: CGFloat = 48
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.22), lineWidth: size / 10)
            Circle().trim(from: 0, to: part)
                .stroke(color, style: StrokeStyle(lineWidth: size / 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(part * 100))%").font(.system(size: size / 4.2, weight: .bold))
        }
        .frame(width: size, height: size)
    }
}

struct Flag: View {
    var body: some View {
        VStack(spacing: 0) {
            Color.black
            Color(red: 0.86, green: 0.05, blue: 0.1)
            Color(red: 1.0, green: 0.78, blue: 0.1)
        }
        .frame(width: 50, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .rotationEffect(.degrees(-10))
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    @AppStorage("level") private var level = 0
    @AppStorage("tab") private var tab = 0
    @State private var session: Session?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    hero
                    LevelPicker(level: $level)
                    wordOfDay
                    HStack(spacing: 10) {
                        area(L("لغات", "Vocabulary"), "book.fill", brand, 1)
                        area(L("گرامر", "Grammar"), "building.columns.fill", .blue, 2)
                        area(L("تمرین", "Practice"), "pencil", .green, 3)
                    }
                    daily
                    Text(L("دسته‌بندی‌ها", "Categories")).font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Array(Book.shared.groups(level).enumerated()), id: \.element) { i, group in
                        tile(i, group)
                    }
                }
                .padding()
            }
            .background(canvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $session) { SessionView(session: $0) }
        }
    }

    var header: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Flag()
                HStack(spacing: 6) {
                    Text("Einfach").foregroundColor(.primary)
                    Text("Deutsch").foregroundColor(brand)
                }
                .font(.title.weight(.heavy))
                .environment(\.layoutDirection, .leftToRight)
            }
            Text("Lernen • Üben • Bestehen").font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    var hero: some View {
        let list = pool(level)
        let done = list.filter { store.known.contains($0.n) }.count
        let part = Double(done) / Double(max(list.count, 1))
        return HStack {
            VStack(alignment: .leading, spacing: 8) {
                Text(levels[level]).font(.headline).padding(.horizontal, 12).padding(.vertical, 4)
                    .background(Color.yellow).foregroundColor(.black).clipShape(Capsule())
                Text("\(done)").font(.system(size: 42, weight: .heavy))
                Text(L("لغت یاد گرفته شده از \(list.count)", "of \(list.count) words learned"))
                Label(L("\(store.streak) روز پیاپی", "\(store.streak)-day streak"), systemImage: "flame.fill")
            }
            Spacer()
            Ring(part: part, color: .white, size: 100)
        }
        .foregroundColor(.white)
        .padding(20)
        .background(levelColors[level].gradient)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: levelColors[level].opacity(0.4), radius: 14, y: 8)
    }

    @ViewBuilder var wordOfDay: some View {
        let all = pool(level)
        if !all.isEmpty {
            let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
            let w = all[(day * 37) % all.count]
            HStack {
                NavigationLink {
                    DetailView(word: w)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("لغت امروز", "Word of the day")).font(.caption.bold()).foregroundColor(brand)
                        German(text: w.title).font(.title2.bold()).foregroundColor(w.color)
                        Text(w.meaning).foregroundColor(.secondary)
                    }
                    Spacer()
                }
                Button { store.say(w.title) } label: {
                    IconBadge(name: "speaker.wave.2.fill", color: brand)
                }
            }
            .modifier(Panel())
        }
    }

    var daily: some View {
        HStack(spacing: 12) {
            IconBadge(name: "trophy.fill", color: .orange)
            VStack(alignment: .leading) {
                Text(L("تمرین روزانه", "Daily practice")).font(.headline)
                Text(L("امروز ۱۰ سؤال حل کنید", "Solve 10 questions today")).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Button(L("شروع", "Start")) { session = makeSession(.quiz, pool(level), limit: 10) }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        }
        .modifier(Panel())
    }

    func area(_ title: String, _ icon: String, _ color: Color, _ target: Int) -> some View {
        Button { tab = target } label: {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title).foregroundStyle(color.gradient)
                Text(title).font(.subheadline.bold()).foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity, minHeight: 90)
            .background(color.opacity(0.13))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    func tile(_ i: Int, _ group: String) -> some View {
        let list = words(inGroup: group, level: level)
        let done = list.filter { store.known.contains($0.n) }.count
        let color = groupColors[i % groupColors.count]
        return NavigationLink {
            GroupView(group: group, level: level)
        } label: {
            HStack(spacing: 12) {
                IconBadge(name: icon(group), color: color)
                VStack(alignment: .leading, spacing: 4) {
                    Text(trName(group)).font(.headline).foregroundColor(.primary).multilineTextAlignment(.leading)
                    Text(L("\(list.count) لغت", "\(list.count) words")).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Ring(part: Double(done) / Double(max(list.count, 1)), color: color)
                Image(systemName: "chevron.forward").foregroundColor(.secondary)
            }
            .padding(14)
            .background(color.opacity(0.10))
            .background(cardColor)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }
}

struct GroupView: View {
    let group: String
    let level: Int
    var body: some View {
        let cats = Book.shared.categories
        let ids = cats.indices.filter { cats[$0].group == group && cats[$0].lv == level }
        return List {
            NavigationLink {
                WordList(title: trName(group), words: words(inGroup: group, level: level))
            } label: {
                Label(L("همه لغات این بخش", "All words in this section"), systemImage: "square.stack.3d.up.fill")
            }
            ForEach(ids, id: \.self) { i in
                NavigationLink {
                    WordList(title: (isEnglish ? cats[i].de : cats[i].fa), words: Book.shared.words.filter { $0.c == i })
                } label: {
                    VStack(alignment: .leading) {
                        Text(isEnglish ? cats[i].de : cats[i].fa)
                        Text(cats[i].de).font(.caption).foregroundColor(.secondary)
                    }
                }
            }
        }
        .navigationTitle(trName(group))
    }
}

enum Mode: String, Identifiable, CaseIterable {
    case cards, quiz, listen, article
    var id: String { rawValue }
    var title: String {
        switch self {
        case .cards: return L("فلش‌کارت", "Flashcards")
        case .quiz: return L("کوییز معنی", "Meaning quiz")
        case .listen: return L("شنیدن و انتخاب", "Listen and choose")
        case .article: return L("der، die یا das؟", "der, die or das?")
        }
    }
    var icon: String {
        switch self {
        case .cards: return "rectangle.on.rectangle.angled"
        case .quiz: return "questionmark.circle.fill"
        case .listen: return "ear.fill"
        case .article: return "textformat"
        }
    }
    var color: Color {
        switch self {
        case .cards: return .teal
        case .quiz: return .indigo
        case .listen: return .orange
        case .article: return .pink
        }
    }
}

struct Session: Identifiable {
    let id = UUID()
    let mode: Mode
    let deck: [Word]
}

func makeSession(_ mode: Mode, _ pool: [Word], limit: Int = 20) -> Session {
    var list = pool
    if mode == .article { list = list.filter { $0.color != .primary } }
    return Session(mode: mode, deck: Array(list.shuffled().prefix(limit)))
}

struct SessionView: View {
    let session: Session
    var body: some View {
        Group {
            if session.mode == .cards { CardsView(deck: session.deck) }
            else { QuizView(mode: session.mode, deck: session.deck) }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct WordList: View {
    let title: String
    let words: [Word]
    @State private var session: Session?

    var body: some View {
        List(words) { WordRow(word: $0) }
            .navigationTitle(title)
            .toolbar {
                Menu {
                    ForEach(Mode.allCases) { m in
                        Button { session = makeSession(m, words) } label: {
                            Label(m.title, systemImage: m.icon)
                        }
                    }
                } label: {
                    Image(systemName: "play.circle.fill").font(.title2)
                }
            }
            .sheet(item: $session) { SessionView(session: $0) }
    }
}

struct PracticeView: View {
    @EnvironmentObject var store: Store
    @AppStorage("level") private var level = 0
    @State private var session: Session?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    LevelPicker(level: $level)
                    Button { session = makeSession(.cards, store.dueWords) } label: {
                        row("arrow.clockwise", brand, L("مرور امروز", "Today’s review"), L("\(store.dueWords.count) لغت آماده مرور", "\(store.dueWords.count) words due"))
                    }
                    .disabled(store.dueWords.isEmpty)
                    NavigationLink { Builder().lesson(satzLesson) } label: {
                        row("hammer.fill", .pink, L("جمله‌ساز", "Sentence builder"), "Satzbauer")
                    }
                    ForEach(Mode.allCases) { m in
                        Button { session = makeSession(m, pool(level)) } label: {
                            row(m.icon, m.color, m.title, L("۲۰ سوال تصادفی", "20 random questions"))
                        }
                    }
                    Text(L("بخش‌های ویژه", "Special sections")).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                    NavigationLink { SayList(title: L("اصطلاحات روزمره", "Everyday phrases"), intro: "", text: idiomText, color: .orange) } label: {
                        row("bubble.left.and.bubble.right.fill", .orange, L("اصطلاحات روزمره", "Everyday phrases"), "Redewendungen")
                    }
                    NavigationLink { ClockGame() } label: { row("clock.fill", .indigo, L("بازی ساعت", "Clock game"), "Die Uhr") }
                    NavigationLink { CountryView() } label: { row("globe", .green, L("کشورها و پایتخت‌ها", "Countries and capitals"), "Länder und Hauptstädte") }
                }
                .padding()
            }
            .background(canvas.ignoresSafeArea())
            .navigationTitle(L("تمرین", "Practice"))
            .sheet(item: $session) { SessionView(session: $0) }
        }
    }

    func row(_ icon: String, _ color: Color, _ title: String, _ note: String) -> some View {
        HStack(spacing: 14) {
            IconBadge(name: icon, color: color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline).foregroundColor(.primary)
                Text(note).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.forward").foregroundColor(.secondary)
        }
        .modifier(Panel())
    }
}

struct VerbCard: View {
    let verb: Verb
    @State private var tense = 0
    let persons = ["ich", "du", "er/sie/es", "wir", "ihr", "sie/Sie"]
    let tenses = ["Präsens", "Perfekt", "Präteritum", "Imperativ", "Konjunktiv I", "Konjunktiv II"]

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(0..<tenses.count, id: \.self) { i in
                        Button { tense = i } label: {
                            Text(tenses[i]).font(.subheadline.bold())
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(tense == i ? brand : brand.opacity(0.08))
                                .foregroundColor(tense == i ? .white : .primary)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                HStack {
                    Text(r.0).foregroundColor(.secondary)
                    Spacer()
                    Text(r.1).bold()
                }
                Divider()
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .modifier(Panel())
    }

    var rows: [(String, String)] {
        switch tense {
        case 1: return perfect
        case 3: return zip(["du", "ihr", "Sie"], verb.imp).filter { !$0.1.isEmpty }.map { ($0.0, $0.1) }
        default:
            let forms = tense == 0 ? verb.pres : tense == 2 ? verb.past : tense == 4 ? verb.k1 : verb.k2
            return zip(persons, forms).filter { !$0.1.isEmpty }.map { ($0.0, $0.1) }
        }
    }

    var perfect: [(String, String)] {
        var parts = verb.perf.split(separator: " ").map(String.init)
        guard parts.count > 1, parts[0] == "hat" || parts[0] == "ist" else { return [("Perfekt", verb.perf)] }
        let aux = parts.removeFirst() == "hat" ? ["habe", "hast", "hat", "haben", "habt", "haben"] : ["bin", "bist", "ist", "sind", "seid", "sind"]
        let reflexive = ["mich", "dich", "sich", "uns", "euch", "sich"]
        return (0..<6).map { i in
            let rest = parts.map { $0 == "sich" ? reflexive[i] : $0 }.joined(separator: " ")
            return (persons[i], aux[i] + " " + rest)
        }
    }
}

struct CardsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let deck: [Word]
    @State private var i = 0
    @State private var flipped = false
    @State private var drag: CGFloat = 0

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title) }
                ProgressView(value: Double(i), total: Double(max(deck.count, 1)))
            }
            if i < deck.count {
                card(deck[i])
                    .offset(x: drag)
                    .rotationEffect(.degrees(Double(drag) / 25))
                    .gesture(swipe)
                HStack(spacing: 12) {
                    button(L("هنوز نه", "Not yet"), "xmark", .orange) { next(false) }
                    button(L("یاد دارم", "I know it"), "checkmark", brand) { next(true) }
                }
            } else {
                Spacer()
                Image(systemName: "star.circle.fill").font(.system(size: 80)).foregroundColor(.yellow)
                Text(L("تمام شد!", "Finished!")).font(.largeTitle.bold())
                Button(L("بستن", "Close")) { dismiss() }.buttonStyle(.borderedProminent)
                Spacer()
            }
        }
        .padding()
        .environment(\.layoutDirection, .leftToRight)
    }

    var swipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { drag = $0.translation.width }
            .onEnded { value in
                let x = value.translation.width
                if abs(x) > 100 { next(x > 0) }
                withAnimation { drag = 0 }
            }
    }

    func next(_ correct: Bool) {
        guard i < deck.count else { return }
        store.answer(deck[i].n, correct: correct)
        flipped = false
        i += 1
    }

    func card(_ w: Word) -> some View {
        VStack(spacing: 18) {
            Text(w.title).font(.largeTitle.bold()).foregroundColor(w.color)
            if flipped {
                Text(w.meaning).font(.title)
                if let v = w.verb {
                    Text(v.short).font(.subheadline).foregroundColor(brand)
                }
                Divider()
                Text(w.ex).font(.title3)
                Text(w.exMeaning).foregroundColor(.secondary)
            } else {
                Text(L("برای دیدن معنی بزنید", "Tap to see the meaning")).foregroundColor(.secondary)
            }
            Button { store.say(w.title) } label: {
                Image(systemName: "speaker.wave.2.fill").font(.title)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(Panel())
        .onTapGesture { withAnimation(.spring()) { flipped.toggle() } }
    }

    func button(_ title: String, _ icon: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(color)
                .foregroundColor(.white)
                .clipShape(Capsule())
        }
    }
}

struct QuizView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let mode: Mode
    let deck: [Word]
    @State private var i = 0
    @State private var score = 0
    @State private var options: [String] = []
    @State private var picked: String?

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title) }
                ProgressView(value: Double(i), total: Double(max(deck.count, 1)))
            }
            if i < deck.count {
                question(deck[i])
                ForEach(options, id: \.self) { option in
                    choice(option, deck[i])
                }
                if picked != nil {
                    feedback(picked == correct(deck[i]), correct(deck[i]))
                }
            } else {
                Spacer()
                Image(systemName: "trophy.fill").font(.system(size: 80)).foregroundColor(.yellow)
                Text(L("\(score) از \(deck.count) درست", "\(score) of \(deck.count) correct")).font(.largeTitle.bold())
                Button(L("بستن", "Close")) { dismiss() }.buttonStyle(.borderedProminent)
                Spacer()
            }
        }
        .padding()
        .background(canvas.ignoresSafeArea())
        .onAppear { prepare() }
    }

    func correct(_ w: Word) -> String {
        if mode == .article { return String(w.de.prefix(3)) }
        return w.meaning
    }

    func prepare() {
        guard i < deck.count else { return }
        let w = deck[i]
        picked = nil
        if mode == .article {
            options = ["der", "die", "das"]
        } else {
            let right = correct(w)
            let others = Set(Book.shared.words.filter { $0.lv == w.lv && $0.pos == w.pos }.map { $0.meaning }).subtracting([right])
            options = (Array(others.shuffled().prefix(3)) + [right]).shuffled()
        }
        if mode == .listen { store.say(w.title) }
    }

    func advance() {
        i += 1
        prepare()
    }

    func noun(_ w: Word) -> String {
        if mode == .article && picked == nil { return "___ " + String(w.de.dropFirst(4)) }
        return w.title
    }

    func question(_ w: Word) -> some View {
        VStack(spacing: 14) {
            if mode == .listen && picked == nil {
                Text(L("بشنوید و معنی درست را انتخاب کنید", "Listen and pick the meaning")).foregroundColor(.secondary)
            } else {
                German(text: noun(w)).font(.title.bold())
            }
            if mode == .article { Text(w.meaning).foregroundColor(.secondary) }
            if mode != .article || picked != nil {
                Button { store.say(w.title) } label: {
                    Image(systemName: "speaker.wave.2.circle.fill").font(.system(size: 44))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(Panel())
    }

    func choice(_ option: String, _ w: Word) -> some View {
        let isRight = option == correct(w)
        let good = picked != nil && isRight
        let bad = picked == option && !isRight
        return Button {
            guard picked == nil else { return }
            picked = option
            if isRight { score += 1 }
            store.answer(w.n, correct: isRight)
        } label: {
            HStack {
                Text(option).font(.headline).foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                if good { Image(systemName: "checkmark.circle.fill").foregroundColor(.green) }
                if bad { Image(systemName: "xmark.circle.fill").foregroundColor(.red) }
            }
            .padding(.horizontal)
            .frame(minHeight: 52)
            .background(good ? Color.green.opacity(0.28) : bad ? Color.red.opacity(0.22) : cardColor)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
        }
    }

    func feedback(_ right: Bool, _ answer: String) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(right ? "Sehr gut! 🎉" : "Fast! 💪").font(.headline)
                Text(right ? L("عالی است!", "Great!") : answer).font(.caption)
            }
            Spacer()
            Button(i + 1 == deck.count ? L("دیدن نتیجه", "See result") : L("ادامه", "Continue")) { advance() }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
        }
        .padding()
        .background((right ? Color.green : Color.orange).opacity(0.18))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct ProfileView: View {
    @EnvironmentObject var store: Store
    @AppStorage("theme") private var theme = 0
    @AppStorage("slow") private var slow = false
    @AppStorage("lang") private var lang = "fa"
    @State private var confirm = false

    var body: some View {
        let all = Book.shared.words
        let starred = all.filter { store.stars.contains($0.n) }
        let weak = all.filter { store.boxes[String($0.n)] == 0 }
        return NavigationStack {
            List {
                Section { StudentCard() }
                Section(L("دستاوردها", "Achievements")) { Achievements() }
                Section(L("آمار", "Statistics")) {
                    stat(L("یاد گرفته", "Learned"), "checkmark.circle.fill", store.known.count)
                    stat(L("روز پیاپی", "Day streak"), "flame.fill", store.streak)
                    stat(L("تمرین امروز", "Practised today"), "calendar", store.today)
                }
                Section(L("پیشرفت در سطح‌ها", "Progress by level")) {
                    ForEach(0..<levels.count, id: \.self) { i in
                        let list = pool(i)
                        let done = list.filter { store.known.contains($0.n) }.count
                        ProgressView(value: Double(done), total: Double(max(list.count, 1))) {
                            Text("\(levels[i]): \(done) از \(list.count)")
                        }
                        .tint(levelColors[i])
                    }
                }
                Section(L("لیست‌های من", "My lists")) {
                    NavigationLink {
                        WordList(title: L("نشانی‌شده‌ها", "Starred"), words: starred)
                    } label: { stat(L("نشانی‌شده‌ها", "Starred"), "star.fill", starred.count) }
                    NavigationLink {
                        WordList(title: L("لغات دشوار", "Difficult words"), words: weak)
                    } label: { stat(L("لغات دشوار", "Difficult words"), "exclamationmark.triangle.fill", weak.count) }
                }
                Section(L("تنظیمات", "Settings")) {
                    Picker(L("ظاهر", "Appearance"), selection: $theme) {
                        Text(L("خودکار", "Auto")).tag(0)
                        Text(L("روشن", "Light")).tag(1)
                        Text(L("تاریک", "Dark")).tag(2)
                    }
                    Picker("زبان / Language", selection: $lang) {
                        Text("دری").tag("fa")
                        Text("English").tag("en")
                    }
                    Toggle(L("تلفظ آهسته", "Slow pronunciation"), isOn: $slow)
                    Button(L("پاک کردن پیشرفت", "Reset progress"), role: .destructive) { confirm = true }
                }
                Section(L("درباره", "About")) {
                    author
                    contact(L("تماس تلفنی", "Phone"), "+93 76 761 5028", "phone.fill", "tel:+93767615028")
                    contact(L("واتساپ", "WhatsApp"), "+93 76 761 5028", "message.fill", "https://wa.me/93767615028")
                    contact(L("ایمیل", "Email"), "rezawafa91@gmail.com", "envelope.fill", "mailto:rezawafa91@gmail.com")
                }
            }
            .navigationTitle(L("پروفایل دانش‌آموز", "Student profile"))
            .confirmationDialog(L("همه پیشرفت پاک شود؟", "Reset all progress?"), isPresented: $confirm, titleVisibility: .visible) {
                Button(L("پاک کن", "Reset"), role: .destructive) { store.reset() }
            }
        }
    }

    var author: some View {
        VStack(spacing: 10) {
            if let path = Bundle.main.path(forResource: "photo", ofType: "jpg"),
               let image = UIImage(contentsOfFile: path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 130, height: 130)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(brand, lineWidth: 4))
            }
            Text(L("رضا وفا", "Reza Wafa")).font(.title2.bold())
            Text(L("سازندهٔ برنامهٔ Einfach Deutsch", "Creator of the Einfach Deutsch app")).font(.headline).foregroundColor(brand)
            Text(L("مؤلف واژه‌نامه آلمانی – دری", "Author of the German–Dari dictionary")).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    @ViewBuilder func contact(_ title: String, _ value: String, _ icon: String, _ address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) {
                HStack {
                    Label(title, systemImage: icon)
                    Spacer()
                    Text(value)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
        }
    }

    func stat(_ title: String, _ icon: String, _ value: Int) -> some View {
        HStack {
            Label(title, systemImage: icon)
            Spacer()
            Text("\(value)").foregroundColor(.secondary)
        }
    }
}

struct Tags: View {
    let word: Word
    var body: some View {
        HStack(spacing: 6) {
            tag(levels[word.lv], levelColors[word.lv])
            tag(trName(word.pos), .gray)
            if let k = word.verb?.kasus ?? word.kasus, !k.isEmpty {
                tag(trName(short(k)), .teal)
            }
            if let rek = word.rek {
                tag(rek, .indigo)
            }
        }
    }
    func short(_ k: String) -> String {
        if k.hasPrefix("Nominativ") { return "Nominativ" }
        if k.hasPrefix("انعکاسی") { return "sich" }
        if k.hasPrefix("بدون") { return "بدون مفعول" }
        return k
    }
    func tag(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.18))
            .foregroundColor(color)
            .clipShape(Capsule())
    }
}

struct LevelPicker: View {
    @Binding var level: Int
    var all = false
    var body: some View {
        HStack(spacing: 8) {
            if all { chip(L("همه", "All"), -1) }
            ForEach(0..<levels.count, id: \.self) { chip(levels[$0], $0) }
        }
    }
    func chip(_ title: String, _ value: Int) -> some View {
        Button { withAnimation { level = value } } label: {
            Text(title).font(.subheadline.bold())
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(level == value ? tint(value) : tint(value).opacity(0.12))
                .foregroundColor(level == value ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.borderless)
    }
    func tint(_ value: Int) -> Color { value < 0 ? brand : levelColors[value] }
}

struct German: View {
    let text: String
    var body: some View {
        Text(text)
            .environment(\.layoutDirection, .leftToRight)
    }
}

struct WordRow: View {
    @EnvironmentObject var store: Store
    let word: Word

    var body: some View {
        NavigationLink {
            DetailView(word: word)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    German(text: word.title).font(.headline).foregroundColor(word.color)
                    Text(word.meaning).foregroundColor(.secondary)
                    Tags(word: word)
                }
                Spacer()
                if store.known.contains(word.n) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                }
                Button { store.say(word.title) } label: {
                    Image(systemName: "speaker.wave.2.fill").foregroundColor(brand)
                        .frame(width: 38, height: 38).background(brand.opacity(0.1)).clipShape(Circle())
                }
                .buttonStyle(.borderless)
            }
            .padding(.vertical, 4)
        }
    }
}

struct DetailView: View {
    @EnvironmentObject var store: Store
    let word: Word

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 12) {
                    German(text: word.title).font(.system(size: 38, weight: .heavy)).foregroundColor(word.color)
                        .multilineTextAlignment(.center)
                    Button { store.say(word.title) } label: {
                        Label(L("تلفظ", "Listen"), systemImage: "speaker.wave.2.fill").font(.headline)
                            .padding(.horizontal, 28).padding(.vertical, 10)
                            .background(brand.opacity(0.12)).clipShape(Capsule())
                    }
                    Text(word.meaning).font(.title2.bold()).multilineTextAlignment(.center)
                    ScrollView(.horizontal, showsIndicators: false) { Tags(word: word) }
                }
                .frame(maxWidth: .infinity)
                .modifier(Panel())

                if let v = word.verb {
                    VerbCard(verb: v)
                }
                card(L("مثال", "Example"), "lightbulb.fill") {
                    German(text: word.ex).font(.title3)
                    Text(word.exMeaning).foregroundColor(.secondary)
                    Button { store.say(word.ex) } label: {
                        Label(L("تلفظ جمله", "Pronounce sentence"), systemImage: "speaker.wave.2.fill")
                    }
                }
                if let rek = word.rek {
                    card(L("حرف اضافه و حالت", "Preposition and case"), "link") {
                        German(text: "\(word.title) \(rek)").font(.headline)
                    }
                }
                if let komp = word.komp, let sup = word.sup {
                    card(L("درجه‌های صفت", "Comparison"), "chart.bar.fill") {
                        German(text: "\(word.de)  →  \(komp)  →  \(sup)").font(.headline)
                    }
                }
                if !word.syn.isEmpty {
                    card(L("مترادف", "Synonyms"), "equal.circle.fill") { German(text: word.syn) }
                }
                if !word.ant.isEmpty {
                    card(L("متضاد", "Antonyms"), "arrow.left.arrow.right") { German(text: word.ant) }
                }
                HStack(spacing: 12) {
                    Button { store.toggleStar(word.n) } label: {
                        Label(L("علاقه‌مندی", "Favourite"), systemImage: store.stars.contains(word.n) ? "heart.fill" : "heart")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button { store.answer(word.n, correct: true) } label: {
                        Label(L("یاد دارم", "I know it"), systemImage: "checkmark").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.known.contains(word.n))
                }
                .controlSize(.large)
            }
            .padding()
        }
        .background(canvas.ignoresSafeArea())
    }

    func card<C: View>(_ title: String, _ icon: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon).font(.subheadline.bold()).foregroundColor(brand)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(Panel())
    }
}

struct SearchView: View {
    @State private var query = ""
    @State private var level = -1
    @State private var pos = "همه"
    let kinds = ["همه", "اسم", "فعل", "صفت", "قید", "قید و سایر", "ضمیر", "حرف اضافه", "حرف ربط", "کلمه پرسشی", "عدد", "اصطلاح", "سایر"]

    func fold(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{200c}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "ي", with: "ی")
            .replacingOccurrences(of: "ك", with: "ک")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    var results: [Word] {
        let q = fold(query)
        var list = pool(level)
        if pos != "همه" { list = list.filter { $0.pos == pos } }
        if q.isEmpty { return list }
        return list.filter { fold($0.de).contains(q) || fold($0.meaning).contains(q) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LevelPicker(level: $level, all: true)
                    Picker(L("نوع کلمه", "Word type"), selection: $pos) {
                        ForEach(kinds, id: \.self) { Text(trName($0)).tag($0) }
                    }
                }
                Section(L("\(results.count) لغت", "\(results.count) words")) {
                    ForEach(results) { WordRow(word: $0) }
                }
            }
            .navigationTitle(L("جستجو", "Search"))
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: L("آلمانی یا دری", "German or meaning"))
            .autocorrectionDisabled()
        }
    }
}

struct Onboarding: View {
    @Binding var seen: Bool
    @State private var page = 0
    @AppStorage("lang") private var lang = ""
    let pages = [("hand.wave.fill", L("خوش آمدید", "Welcome"), L("واژه‌نامه آلمانی – دری از A1 تا C2، ساخته رضا وفا.", "Welcome to your German dictionary, A1 to C2, by Reza Wafa.")),
                 ("square.grid.2x2.fill", L("۶۶۱۵ لغت", "6615 words"), L("دسته‌بندی‌ها، جستجو، معنی، مثال، تلفظ و صرف فعل‌ها.", "Categories, search, meanings, examples, pronunciation and verb forms.")),
                 ("bolt.fill", L("تمرین هوشمند", "Smart practice"), L("فلش‌کارت، کوییز، تمرین شنیداری و مرور فاصله‌دار.", "Flashcards, quizzes, listening practice and spaced review.")),
                 ("graduationcap.fill", L("گرامر و پروفایل", "Grammar and profile"), L("گرامر را گام به گام بیاموزید، امتیاز بگیرید و پیشرفت خود را ببینید.", "Learn grammar step by step, earn XP and track your progress."))]
    var body: some View {
        if lang.isEmpty {
            VStack(spacing: 20) {
                Image(systemName: "globe").font(.system(size: 80)).foregroundColor(brand)
                Text("زبان خود را انتخاب کنید\nChoose your language").font(.title2.bold()).multilineTextAlignment(.center)
                Button { lang = "fa" } label: { Text("دری").frame(maxWidth: .infinity) }
                Button { lang = "en" } label: { Text("English").frame(maxWidth: .infinity) }
            }
            .buttonStyle(.borderedProminent).controlSize(.large).padding(32)
        } else {
            intro
        }
    }
    var intro: some View {
        VStack {
            TabView(selection: $page) {
                ForEach(0..<4, id: \.self) { i in
                    VStack(spacing: 24) {
                        Image(systemName: pages[i].0).font(.system(size: 90)).foregroundColor(.white)
                            .frame(width: 210, height: 210).background(brandGradient).clipShape(Circle())
                        Text(pages[i].1).font(.largeTitle.bold())
                        Text(pages[i].2).font(.title3).multilineTextAlignment(.center).foregroundColor(.secondary)
                    }
                    .padding(28).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            Button { if page < 3 { withAnimation { page += 1 } } else { seen = true } } label: {
                Text(page < 3 ? L("بعدی", "Next") : L("شروع", "Start")).font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large).padding()
        }
    }
}

let ranks = [(0, "🌱", "Anfänger"), (500, "📖", "Lernender"), (2500, "✏️", "Kenner"), (7500, "💪", "Fortgeschritten"), (17500, "🏆", "Experte"), (32500, "🌟", "Meister"), (50000, "👑", "Großmeister")]

struct StudentCard: View {
    @EnvironmentObject var store: Store
    @AppStorage("name") private var name = ""
    var body: some View {
        let r = ranks.lastIndex { store.xp >= $0.0 } ?? 0
        let next = r < ranks.count - 1 ? ranks[r + 1].0 : max(store.xp, 1)
        return VStack(spacing: 12) {
            Text(ranks[r].1).font(.system(size: 56)).frame(width: 112, height: 112)
                .background(cardColor).clipShape(Circle())
                .overlay(Circle().stroke(brandGradient, lineWidth: 5))
                .overlay(alignment: .bottomTrailing) { Text("👑").font(.title2) }
            TextField(L("نام خود را بنویسید", "Enter your name"), text: $name).font(.title2.bold()).multilineTextAlignment(.center)
            Text("\(ranks[r].2) · \(store.xp) XP").foregroundColor(brand)
            ProgressView(value: Double(min(store.xp, next)), total: Double(next))
            HStack {
                stat("book.fill", store.known.count, L("لغت", "Words"), brand)
                stat("checkmark.circle.fill", store.today, L("تمرین امروز", "Today"), .green)
                stat("flame.fill", store.streak, L("روز", "Days"), .orange)
            }
            HStack {
                ForEach(0..<ranks.count, id: \.self) { i in
                    Text(ranks[i].1).font(.title2).opacity(i <= r ? 1 : 0.3).frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 8)
    }

    func stat(_ icon: String, _ value: Int, _ title: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundColor(color)
            Text("\(value)").font(.title3.bold())
            Text(title).font(.caption2).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

func pairs(_ text: String) -> [[String]] {
    text.split(separator: "\n").map { $0.components(separatedBy: "|") }
}

struct SayRow: View {
    @EnvironmentObject var store: Store
    let de: String
    let fa: String
    var color: Color = brand
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                German(text: de).font(.headline)
                Text(fa).font(.subheadline).foregroundColor(.secondary)
            }
            Spacer()
            Button { store.say(de) } label: {
                Image(systemName: "speaker.wave.2.fill").foregroundColor(color)
            }
            .buttonStyle(.borderless)
        }
    }
}

struct SayList: View {
    let title: String
    let intro: String
    let text: String
    var color: Color = brand
    var body: some View {
        List {
            if !intro.isEmpty {
                Section(L("توضیح", "Explanation")) { Text(intro).lineSpacing(6) }
            }
            Section(L("مثال‌ها", "Examples")) {
                ForEach(pairs(text), id: \.self) { p in SayRow(de: p[0], fa: p[1], color: color) }
            }
        }
        .navigationTitle(title)
    }
}

var akkText: String { isEnglish ? akkTextEN : akkTextFA }
let akkTextFA = """
durch – Wir gehen durch den Park.|از میان پارک می‌رویم.
für – Das Geschenk ist für meinen Vater.|تحفه برای پدرم است.
gegen – Er ist gegen den Plan.|او مخالف پلان است.
ohne – Ich trinke Tee ohne Zucker.|چای بدون بوره می‌نوشم.
um – Wir sitzen um den Tisch.|دور میز می‌نشینیم.
bis – Ich bleibe bis nächsten Montag.|تا دوشنبه آینده می‌مانم.
entlang – Wir gehen den Fluss entlang.|در امتداد دریا می‌رویم.
für – Ich kaufe Obst für die Kinder.|برای اطفال میوه می‌خرم.
"""
let akkTextEN = """
durch – Wir gehen durch den Park.|We walk through the park.
für – Das Geschenk ist für meinen Vater.|The present is for my father.
gegen – Er ist gegen den Plan.|He is against the plan.
ohne – Ich trinke Tee ohne Zucker.|I drink tea without sugar.
um – Wir sitzen um den Tisch.|We sit around the table.
bis – Ich bleibe bis nächsten Montag.|I am staying until next Monday.
entlang – Wir gehen den Fluss entlang.|We walk along the river.
für – Ich kaufe Obst für die Kinder.|I buy fruit for the children.
"""
var datText: String { isEnglish ? datTextEN : datTextFA }
let datTextFA = """
aus – Er kommt aus der Schule.|او از مکتب می‌آید.
bei – Ich wohne bei meinen Eltern.|نزد والدینم زندگی می‌کنم.
mit – Ich fahre mit dem Bus.|با بس می‌روم.
nach – Nach dem Essen lerne ich.|بعد از غذا درس می‌خوانم.
seit – Ich lerne seit einem Jahr Deutsch.|یک سال است آلمانی یاد می‌گیرم.
von – Das ist ein Brief von meinem Freund.|این نامه از دوستم است.
zu – Ich gehe zum Arzt.|نزد داکتر می‌روم.
gegenüber – Die Bank ist gegenüber dem Bahnhof.|بانک روبروی ستیشن است.
"""
let datTextEN = """
aus – Er kommt aus der Schule.|He comes from school.
bei – Ich wohne bei meinen Eltern.|I live with my parents.
mit – Ich fahre mit dem Bus.|I go by bus.
nach – Nach dem Essen lerne ich.|After the meal I study.
seit – Ich lerne seit einem Jahr Deutsch.|I have been learning German for a year.
von – Das ist ein Brief von meinem Freund.|That is a letter from my friend.
zu – Ich gehe zum Arzt.|I am going to the doctor.
gegenüber – Die Bank ist gegenüber dem Bahnhof.|The bank is opposite the station.
"""
var wechselText: String { isEnglish ? wechselTextEN : wechselTextFA }
let wechselTextFA = """
in – Ich gehe in die Schule.|به مکتب می‌روم. (Akk)
in – Ich bin in der Schule.|در مکتب هستم. (Dat)
auf – Er legt das Buch auf den Tisch.|کتاب را روی میز می‌گذارد. (Akk)
auf – Das Buch liegt auf dem Tisch.|کتاب روی میز است. (Dat)
an – Ich hänge das Bild an die Wand.|عکس را به دیوار می‌آویزم. (Akk)
an – Das Bild hängt an der Wand.|عکس بر دیوار است. (Dat)
unter – Die Katze läuft unter das Bett.|پشک زیر تخت می‌دود. (Akk)
unter – Die Katze schläft unter dem Bett.|پشک زیر تخت خواب است. (Dat)
vor – Er stellt das Auto vor das Haus.|موتر را پیش خانه می‌ماند. (Akk)
zwischen – Der Stuhl steht zwischen den Fenstern.|چوکی بین کلکین‌ها است. (Dat)
"""
let wechselTextEN = """
in – Ich gehe in die Schule.|I go to school. (Akk)
in – Ich bin in der Schule.|I am at school. (Dat)
auf – Er legt das Buch auf den Tisch.|He puts the book on the table. (Akk)
auf – Das Buch liegt auf dem Tisch.|The book is on the table. (Dat)
an – Ich hänge das Bild an die Wand.|I hang the picture on the wall. (Akk)
an – Das Bild hängt an der Wand.|The picture hangs on the wall. (Dat)
unter – Die Katze läuft unter das Bett.|The cat runs under the bed. (Akk)
unter – Die Katze schläft unter dem Bett.|The cat sleeps under the bed. (Dat)
vor – Er stellt das Auto vor das Haus.|He parks the car in front of the house. (Akk)
zwischen – Der Stuhl steht zwischen den Fenstern.|The chair stands between the windows. (Dat)
"""

struct PrepView: View {
    var body: some View {
        List {
            Section(L("آنچه خواهید آموخت", "What you will learn")) {
                Text(L("حرف اضافه حالتِ اسمِ بعد از خود را تعیین می‌کند. بعضی همیشه Akkusativ، بعضی همیشه Dativ می‌خواهند. گروه دوگانه: برای حرکت به سوی جایی (Wohin?) Akkusativ و برای ماندن در جایی (Wo?) Dativ.", "A preposition decides the case of the following noun. Some always take the accusative, some the dative. Two-way prepositions take the accusative for movement (wohin?) and the dative for position (wo?).")).lineSpacing(6)
            }
            link(L("حروف اضافه Akkusativ", "Accusative prepositions"), L("durch، für، gegen، ohne، um، bis، entlang (بعد از اسم)", "durch, für, gegen, ohne, um, bis, entlang (after the noun)"), akkText, .orange)
            link(L("حروف اضافه Dativ", "Dative prepositions"), "aus، bei، mit، nach، seit، von، zu، gegenüber", datText, .purple)
            link("Wechselpräpositionen", "an، auf، hinter، in، neben، über، unter، vor، zwischen", wechselText, .indigo)
            NavigationLink { PrepQuiz() } label: {
                Label(L("آزمون حروف اضافه", "Preposition test"), systemImage: "questionmark.circle.fill").foregroundColor(.green)
            }
        }
        .navigationTitle(L("حروف اضافه", "Prepositions"))
    }
    func link(_ t: String, _ intro: String, _ text: String, _ c: Color) -> some View {
        NavigationLink { SayList(title: t, intro: intro, text: text, color: c) } label: {
            Label(t, systemImage: "speaker.wave.2.circle.fill").foregroundColor(c)
        }
    }
}

let quizText = """
Das ist für ___ Vater.|den|dem|der
Ich fahre mit ___ Bus.|dem|den|das
Er geht durch ___ Wald.|den|dem|der
Sie kommt aus ___ Schule.|der|die|den
Das Buch liegt auf ___ Tisch.|dem|den|der
Ich gehe in ___ Küche.|die|der|den
Wir sind gegen ___ Krieg.|den|dem|des
Nach ___ Arbeit schlafe ich.|der|die|den
Die Lampe hängt über ___ Tisch.|dem|den|das
Er stellt den Stuhl an ___ Fenster.|das|dem|der
Ich wohne bei ___ Tante.|meiner|meine|meinen
Wegen ___ Wetters bleiben wir hier.|des|dem|den
"""

struct PrepQuiz: View {
    @State private var items: [[String]]
    @State private var i = 0
    @State private var score = 0
    @State private var options: [String] = []
    @State private var picked: String?

    init(source: String = quizText) {
        _items = State(initialValue: pairs(source).shuffled())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if i < items.count {
                    progress
                    sentence
                    ForEach(Array(options.enumerated()), id: \.element) { n, o in
                        option(["A", "B", "C"][n % 3], o)
                    }
                    if picked != nil { feedback }
                } else {
                    result
                }
            }
            .padding()
        }
        .background(canvas.ignoresSafeArea())
        .navigationTitle(L("آزمون", "Quiz"))
        .onAppear { if options.isEmpty { load() } }
    }

    var progress: some View {
        VStack(spacing: 8) {
            HStack {
                Text(L("سؤال \(i + 1) از \(items.count)", "Question \(i + 1) of \(items.count)")).font(.subheadline.bold())
                Spacer()
                Label("\(score)", systemImage: "star.fill").font(.subheadline.bold()).foregroundColor(.orange)
            }
            ProgressView(value: Double(i), total: Double(items.count)).tint(brand)
        }
    }

    var sentence: some View {
        let answer = picked == nil ? "_____" : items[i][1]
        return VStack(spacing: 10) {
            Text(L("جای خالی را پر کنید", "Fill in the gap")).font(.caption).opacity(0.85)
            Text(items[i][0].replacingOccurrences(of: "___", with: answer))
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .environment(\.layoutDirection, .leftToRight)
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, minHeight: 140)
        .padding()
        .background(brandGradient)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    func option(_ letter: String, _ o: String) -> some View {
        let right = picked != nil && o == items[i][1]
        let wrong = picked == o && o != items[i][1]
        let color: Color = right ? .green : wrong ? .red : brand
        return Button {
            guard picked == nil else { return }
            picked = o
            if o == items[i][1] { score += 1 }
        } label: {
            HStack(spacing: 14) {
                Text(letter).font(.headline).foregroundColor(.white)
                    .frame(width: 36, height: 36).background(color).clipShape(Circle())
                Text(o).font(.title3.bold()).foregroundColor(.primary)
                Spacer()
                if right { Image(systemName: "checkmark.circle.fill").foregroundColor(.green) }
                if wrong { Image(systemName: "xmark.circle.fill").foregroundColor(.red) }
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(14)
            .background(right || wrong ? color.opacity(0.18) : cardColor)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(right || wrong ? 1 : 0.15), lineWidth: 2))
        }
    }

    var feedback: some View {
        VStack(spacing: 10) {
            Text(picked == items[i][1] ? "Sehr gut! 🎉" : L("جواب درست: \(items[i][1])", "Correct answer: \(items[i][1])")).font(.headline)
            ActionButton(title: L("ادامه", "Continue"), icon: "arrow.forward", color: brand, filled: true) {
                i += 1
                load()
            }
        }
        .modifier(Panel())
    }

    var result: some View {
        VStack(spacing: 16) {
            Image(systemName: "trophy.fill").font(.system(size: 80)).foregroundColor(.orange)
            Text(L("\(score) از \(items.count) درست", "\(score) of \(items.count) correct")).font(.largeTitle.bold())
            ActionButton(title: L("دوباره", "Again"), icon: "arrow.clockwise", color: brand, filled: true) {
                items.shuffle()
                i = 0
                score = 0
                load()
            }
        }
        .padding(.top, 40)
    }

    func load() {
        picked = nil
        if i < items.count { options = Array(items[i][1...3]).shuffled() }
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title3.bold())
                Text(title).font(.subheadline.bold())
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(filled ? color : color.opacity(0.16))
            .foregroundColor(filled ? .white : color)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(color, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

struct PronounView: View {
    @State private var tab = 0
    var body: some View {
        List {
            Picker("", selection: $tab) {
                Text(L("جدول‌ها", "Tables")).tag(0)
                Text(L("جملات", "Sentences")).tag(1)
            }
            .pickerStyle(.segmented)
            if tab == 0 {
                table(L("Nominativ (فاعل: کی؟)", "Nominativ (subject: who?)"), L("ich|من\ndu|تو (غیررسمی)\ner|او (مرد)\nsie|او (زن)\nes|آن\nwir|ما\nihr|شما (جمع)\nsie|آن‌ها\nSie|شما (رسمی)", "ich|I\ndu|you (informal)\ner|he\nsie|she\nes|it\nwir|we\nihr|you (plural)\nsie|they\nSie|you (formal)"), .teal)
                table(L("Akkusativ (مفعول مستقیم: کی را؟)", "Akkusativ (direct object: whom?)"), L("mich|من را\ndich|تو را\nihn|او را (مرد)\nsie|او را (زن)\nes|آن را\nuns|ما را\neuch|شما را\nsie|آن‌ها را\nSie|شما را", "mich|me\ndich|you\nihn|him\nsie|her\nes|it\nuns|us\neuch|you (plural)\nsie|them\nSie|you (formal)"), .orange)
                table(L("Dativ (به کی؟)", "Dativ (to whom?)"), L("mir|به من\ndir|به تو\nihm|به او (مرد)\nihr|به او (زن)\nihm|به آن\nuns|به ما\neuch|به شما\nihnen|به آن‌ها\nIhnen|به شما", "mir|to me\ndir|to you\nihm|to him\nihr|to her\nihm|to it\nuns|to us\neuch|to you (plural)\nihnen|to them\nIhnen|to you (formal)"), .purple)
                table(L("ملکیت", "Possessives"), L("mein|از من\ndein|از تو\nsein|از او (مرد)\nihr|از او (زن)\nunser|از ما\neuer|از شما\nihr|از آن‌ها", "mein|my\ndein|your\nsein|his\nihr|her\nunser|our\neuer|your (plural)\nihr|their"), .blue)
            } else {
                table(L("مثال‌ها", "Examples"), L("Ich sehe dich.|من تو را می‌بینم.\nEr hilft mir.|او به من کمک می‌کند.\nWir besuchen ihn.|ما به دیدن او می‌رویم.\nSie gibt ihm das Buch.|او کتاب را به او می‌دهد.\nKönnen Sie uns helfen?|می‌توانید به ما کمک کنید؟\nDas gehört ihnen.|این از آن‌ها است.", "Ich sehe dich.|I see you.\nEr hilft mir.|He helps me.\nWir besuchen ihn.|We visit him.\nSie gibt ihm das Buch.|She gives him the book.\nKönnen Sie uns helfen?|Can you help us?"), .teal)
            }
        }
        .navigationTitle(L("ضمایر", "Pronouns"))
    }
    func table(_ title: String, _ text: String, _ color: Color) -> some View {
        Section(title) {
            ForEach(Array(pairs(text).enumerated()), id: \.offset) { _, p in SayRow(de: p[0], fa: p[1], color: color) }
        }
    }
}

struct AdjView: View {
    @State private var kase = 0
    let names = ["Nominativ", "Akkusativ", "Dativ", "Genitiv"]
    let tables = [["e er er", "e e e", "e es es", "en en e"], ["en en en", "e e e", "e es es", "en en e"],
                  ["en en em", "en en er", "en en em", "en en en"], ["en en en", "en en er", "en en en", "en en er"]]
    let genders = [L("مذکر", "Masculine"), L("مؤنث", "Feminine"), L("خنثی", "Neuter"), L("جمع", "Plural")]
    let tips = [L("فاعل جمله: Der gute Mann kommt.", "Subject: Der gute Mann kommt."), L("مفعول مستقیم؛ فقط مذکر تغییر می‌کند: Ich sehe den guten Mann.", "Direct object; only masculine changes: Ich sehe den guten Mann."),
                L("تقریباً همیشه -en با حرف تعریف: mit dem guten Mann", "Almost always -en with an article: mit dem guten Mann"), L("ملکیت: das Auto des guten Mannes", "Possession: das Auto des guten Mannes")]
    var body: some View {
        List {
            Section(L("توضیح", "Explanation")) {
                Text(L("صفتی که پیش از اسم بیاید پسوند می‌گیرد. پسوند به جنس، حالت و نوع حرف تعریف بستگی دارد. بعد از sein پسوند ندارد: Der Mann ist gut.", "An adjective before a noun takes an ending that depends on gender, case and article. After sein it has none: Der Mann ist gut.")).lineSpacing(6)
            }
            Picker("", selection: $kase) {
                ForEach(0..<4, id: \.self) { Text(names[$0]).tag($0) }
            }
            .pickerStyle(.segmented)
            Section(names[kase]) {
                line([L("جنس", "Gender"), "der/die", "ein/kein", L("بدون", "none")])
                ForEach(0..<4, id: \.self) { g in
                    line([genders[g]] + tables[kase][g].split(separator: " ").map { "-\($0)" })
                }
                Text(tips[kase]).font(.footnote).foregroundColor(.orange)
            }
            Section(L("صفت‌های پرکاربرد", "Common adjectives")) {
                ForEach(pairs(L("gut|خوب\nschlecht|بد\ngroß|بزرگ\nklein|کوچک\nalt|کهنه / پیر\nneu|نو\njung|جوان\nschön|زیبا\nschnell|سریع", "gut|good\nschlecht|bad\ngroß|big\nklein|small\nalt|old\nneu|new\njung|young\nschön|beautiful\nschnell|fast")), id: \.self) { p in
                    SayRow(de: p[0], fa: p[1], color: .orange)
                }
            }
        }
        .navigationTitle(L("صرف صفت", "Adjective endings"))
    }
    func line(_ cells: [String]) -> some View {
        HStack {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, c in
                Text(c).font(.subheadline.bold()).frame(maxWidth: .infinity)
            }
        }
    }
}

struct Tip: Hashable {
    let level: String
    let title: String
    let body: String
    let example: String
}

var tipList: [Tip] { pairs(isEnglish ? tipsEN : tipsFA).map { Tip(level: $0[0], title: $0[1], body: $0[2], example: $0[3]) } }
let tipsFA = """
A1|اسم‌های -ung مؤنث‌اند|همچنین -heit، -keit، -schaft، -ion معمولاً die می‌گیرند.|die Zeitung, die Wohnung, die Freiheit
A1|-chen و -lein خنثی‌اند|شکل کوچک‌سازی همیشه das است.|das Mädchen, das Brötchen
A1|بسیاری از -er مذکرند|به‌ویژه شغل‌ها و ابزار؛ استثنا هم دارد.|der Lehrer, der Computer
A1|فعل در جای دوم|در جمله خبری فعل صرف‌شده دوم می‌آید.|Heute lerne ich Deutsch.
A1|سؤال بلی/نخیر|فعل اول می‌آید.|Kommst du heute?
A1|اسم با حرف بزرگ|همه اسم‌ها در آلمانی با حرف بزرگ نوشته می‌شوند.|das Haus, die Liebe
A1|nicht و kein|kein برای اسم بدون حرف تعریف معین، nicht برای بقیه.|Ich habe kein Geld.
A1|Akkusativ: wen / was|مفعول مستقیم؛ der به den تغییر می‌کند.|Ich kaufe den Apfel.
A2|Dativ: wem|گیرنده عمل؛ der و das به dem، die به der.|Ich helfe dem Kind.
A2|weil و dass|فعل به آخر جمله فرعی می‌رود.|Ich bleibe, weil ich krank bin.
A2|فعل جداشدنی|پیشوند به آخر جمله می‌رود.|Ich stehe um sechs auf.
A2|Perfekt با sein|برای حرکت و تغییر حالت.|Er ist nach Hause gegangen.
B1|Konjunktiv II|برای خواهش و آرزو.|Ich hätte gern einen Tee.
B1|جمله موصولی|ضمیر موصولی با اسم هم‌جنس است.|Der Mann, der dort steht, ist Arzt.
B1|um ... zu|برای بیان هدف.|Ich lerne, um zu arbeiten.
B2|Passiv|werden + Partizip II|Das Haus wird gebaut.
B2|Genitiv|ملکیت؛ مذکر و خنثی -s می‌گیرند.|das Ende des Jahres
C1|Konjunktiv I|نقل قول غیرمستقیم در خبرها.|Er sagt, er habe keine Zeit.
"""
let tipsEN = """
A1|-ung nouns are feminine|-heit, -keit, -schaft, -ion usually take die.|die Zeitung, die Wohnung, die Freiheit
A1|-chen and -lein are neuter|Diminutives always take das.|das Mädchen, das Brötchen
A1|Many -er nouns are masculine|Especially jobs and tools; there are exceptions.|der Lehrer, der Computer
A1|Verb in second position|In statements the conjugated verb comes second.|Heute lerne ich Deutsch.
A1|Yes/no questions|The verb comes first.|Kommst du heute?
A1|Capital letters|All German nouns are capitalised.|das Haus, die Liebe
A1|nicht and kein|kein for nouns without a definite article, nicht otherwise.|Ich habe kein Geld.
A1|Accusative: wen / was|Direct object; der becomes den.|Ich kaufe den Apfel.
A2|Dative: wem|Recipient; der and das become dem, die becomes der.|Ich helfe dem Kind.
A2|weil and dass|The verb goes to the end of the clause.|Ich bleibe, weil ich krank bin.
A2|Separable verbs|The prefix goes to the end.|Ich stehe um sechs auf.
A2|Perfekt with sein|For movement and change of state.|Er ist nach Hause gegangen.
B1|Konjunktiv II|For requests and wishes.|Ich hätte gern einen Tee.
B1|Relative clauses|The relative pronoun matches the noun’s gender.|Der Mann, der dort steht, ist Arzt.
B1|um ... zu|Expresses purpose.|Ich lerne, um zu arbeiten.
B2|Passive|werden + Partizip II|Das Haus wird gebaut.
B2|Genitive|Possession; masculine and neuter add -s.|das Ende des Jahres
C1|Konjunktiv I|Reported speech in the news.|Er sagt, er habe keine Zeit.
"""

struct TipsView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        return List {
            Section(L("نکته روز", "Tip of the day")) { card(tipList[day % tipList.count]) }
                .listRowBackground(Color.yellow.opacity(0.18))
            ForEach(tipList, id: \.self) { t in
                Section(t.level) { card(t) }
            }
        }
        .navigationTitle(L("نکات گرامری", "Grammar tips"))
    }
    func card(_ t: Tip) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t.title).font(.headline)
            Text(t.body).foregroundColor(.secondary)
            HStack {
                German(text: t.example).font(.callout.bold())
                Spacer()
                Button { store.say(t.example) } label: { Image(systemName: "speaker.wave.2.fill") }
                    .buttonStyle(.borderless)
            }
        }
    }
}

struct InfoView: View {
    let title: String
    let intro: String
    let text: String
    var body: some View { SayList(title: title, intro: intro, text: text) }
}

struct VerbList: View {
    @EnvironmentObject var store: Store
    let irregular: Bool
    @State private var query = ""
    @State private var level = -1
    var list: [Word] {
        pool(level).filter { w in
            guard let v = w.verb else { return false }
            let first = v.past[2].split(separator: " ").first ?? ""
            if irregular && (first.hasSuffix("te") || first.isEmpty) { return false }
            return query.isEmpty || v.inf.localizedCaseInsensitiveContains(query)
        }
    }
    var body: some View {
        let items = list
        return List {
            LevelPicker(level: $level, all: true)
            Section(L("\(items.count) فعل", "\(items.count) verbs")) {
                ForEach(items) { w in
                    NavigationLink { DetailView(word: w) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            German(text: w.title.uppercased()).font(.title3.bold())
                            Text(w.meaning).foregroundColor(.secondary)
                            German(text: "ich: \(w.verb?.pres[0] ?? "")  |  \(w.verb?.perf ?? "")").font(.footnote).foregroundColor(brand)
                            Tags(word: w)
                        }
                    }
                }
            }
        }
        .searchable(text: $query)
        .navigationTitle(irregular ? L("فعل‌های بی‌قاعده", "Irregular verbs") : L("جدول‌های صرف", "Conjugation tables"))
    }
}

struct Builder: View {
    @EnvironmentObject var store: Store
    @AppStorage("level") private var level = 0
    @State private var word: Word?
    @State private var parts: [String] = []
    @State private var picked: [Int] = []
    @State private var checked = false
    @State private var score = 0
    @State private var count = 1

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                LevelPicker(level: $level)
                HStack {
                    Text(L("امتیاز: \(score)", "Score: \(score)")).bold()
                    Spacer()
                    Text(L("جمله \(count)", "Sentence \(count)")).foregroundColor(.secondary)
                }
                if let w = word { game(w) }
            }
            .padding()
        }
        .navigationTitle(L("جمله‌ساز", "Sentence builder"))
        .onAppear { if word == nil { load() } }
        .onChange(of: level) { _ in load() }
    }

    @ViewBuilder func game(_ w: Word) -> some View {
        let right = picked.map { parts[$0] } == w.ex.split(separator: " ").map(String.init)
        VStack(alignment: .leading, spacing: 8) {
            Text(L("به آلمانی ترجمه کنید:", "Translate into German:")).foregroundColor(.secondary)
            Text(w.exMeaning).font(.title2.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(Panel())
        Text(picked.isEmpty ? L("روی کلمات زیر بزنید", "Tap the words below") : picked.map { parts[$0] }.joined(separator: " "))
            .font(.title3)
            .frame(maxWidth: .infinity, minHeight: 90)
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.gray, style: StrokeStyle(lineWidth: 2, dash: [8])))
            .environment(\.layoutDirection, .leftToRight)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))]) {
            ForEach(parts.indices, id: \.self) { i in
                Button(parts[i]) { picked.append(i) }
                    .buttonStyle(.bordered)
                    .disabled(picked.contains(i))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        if checked {
            Text(right ? L("درست است ✅", "Correct ✅") : L("جواب: \(w.ex)", "Answer: \(w.ex)")).foregroundColor(right ? .green : .red)
        }
        HStack(spacing: 10) {
            ActionButton(title: L("راهنمایی", "Hint"), icon: "lightbulb.fill", color: .orange) { hint(w) }
            ActionButton(title: L("پاک کردن", "Clear"), icon: "trash.fill", color: .red) { picked = []; checked = false }
            ActionButton(title: L("رد کردن", "Skip"), icon: "forward.fill", color: .blue) { count += 1; load() }
        }
        ActionButton(title: checked ? L("جمله بعدی", "Next sentence") : L("بررسی", "Check"),
                     icon: checked ? "arrow.forward" : "checkmark", color: .green, filled: true) {
            if checked { count += 1; load() } else { checked = true; if right { score += 1 } }
        }
        .disabled(!checked && picked.count < parts.count)
        .opacity(!checked && picked.count < parts.count ? 0.4 : 1)
    }

    func hint(_ w: Word) {
        let answer = w.ex.split(separator: " ").map(String.init)
        var good: [Int] = []
        for (pos, i) in picked.enumerated() {
            if parts[i] != answer[pos] { break }
            good.append(i)
        }
        if good.count < answer.count,
           let next = parts.indices.first(where: { !good.contains($0) && parts[$0] == answer[good.count] }) {
            good.append(next)
        }
        picked = good
    }

    func load() {
        picked = []
        checked = false
        word = pool(level).filter { (3...9).contains($0.ex.split(separator: " ").count) }.randomElement()
        parts = word?.ex.split(separator: " ").map(String.init).shuffled() ?? []
    }
}

var idiomText: String { isEnglish ? idiomTextEN : idiomTextFA }
let idiomTextFA = """
Ich drücke dir die Daumen.|برایت دعا می‌کنم موفق شوی.
Das ist mir Wurst.|برایم فرقی نمی‌کند.
Alles in Butter.|همه چیز خوب است.
Ich verstehe nur Bahnhof.|هیچ نمی‌فهمم.
Da liegt der Hund begraben.|اصل مشکل همین است.
Tomaten auf den Augen haben|چیز آشکار را ندیدن
die Nase voll haben|به ستوه آمدن
ins Fettnäpfchen treten|ناخواسته حرف بی‌جا زدن
Schwein haben|خوش‌چانس بودن
blau machen|بی‌اجازه سر کار نرفتن
zwei Fliegen mit einer Klappe schlagen|با یک تیر دو نشان زدن
den Nagel auf den Kopf treffen|دقیق به هدف زدن
Übung macht den Meister.|کار نیکو کردن از پر کردن است.
Aller Anfang ist schwer.|آغاز هر کار دشوار است.
Ende gut, alles gut.|پایان نیک، همه چیز نیک.
Morgenstund hat Gold im Mund.|سحرخیز کامیاب است.
Wer A sagt, muss auch B sagen.|کاری را که آغاز کردی تمام کن.
Kein Problem!|مشکلی نیست!
Keine Ahnung.|هیچ خبر ندارم.
Bis bald!|به امید دیدار!
Gute Besserung!|زود صحت‌مند شوید!
Viel Erfolg!|موفق باشید!
Guten Appetit!|نوش جان!
Das macht nichts.|پروا ندارد.
Hals- und Beinbruch!|موفق باشی!
"""
let idiomTextEN = """
Ich drücke dir die Daumen.|I’m keeping my fingers crossed for you.
Das ist mir Wurst.|I don’t care.
Alles in Butter.|Everything is fine.
Ich verstehe nur Bahnhof.|I don’t understand a thing.
Da liegt der Hund begraben.|That is the heart of the problem.
Tomaten auf den Augen haben|to miss the obvious
die Nase voll haben|to be fed up
ins Fettnäpfchen treten|to put your foot in it
Schwein haben|to be lucky
blau machen|to skip work or school
zwei Fliegen mit einer Klappe schlagen|to kill two birds with one stone
den Nagel auf den Kopf treffen|to hit the nail on the head
Übung macht den Meister.|Practice makes perfect.
Aller Anfang ist schwer.|Every beginning is hard.
Ende gut, alles gut.|All’s well that ends well.
Morgenstund hat Gold im Mund.|The early bird catches the worm.
Wer A sagt, muss auch B sagen.|In for a penny, in for a pound.
Kein Problem!|No problem!
Keine Ahnung.|No idea.
Bis bald!|See you soon!
Gute Besserung!|Get well soon!
Viel Erfolg!|Good luck!
Guten Appetit!|Enjoy your meal!
Das macht nichts.|Never mind.
Hals- und Beinbruch!|Break a leg!
"""

var countryText: String { isEnglish ? countryTextEN : countryTextFA }
let countryTextFA = """
Afghanistan|افغانستان|Kabul
Deutschland|آلمان|Berlin
Österreich|اتریش|Wien
die Schweiz|سویس|Bern
Frankreich|فرانسه|Paris
Italien|ایتالیا|Rom
Spanien|هسپانیه|Madrid
Portugal|پرتگال|Lissabon
Großbritannien|بریتانیا|London
Irland|آیرلند|Dublin
die Niederlande|هالند|Amsterdam
Belgien|بلجیم|Brüssel
Dänemark|دنمارک|Kopenhagen
Schweden|سویدن|Stockholm
Norwegen|ناروی|Oslo
Finnland|فنلند|Helsinki
Polen|پولند|Warschau
Tschechien|چک|Prag
Ungarn|هنگری|Budapest
Griechenland|یونان|Athen
die Türkei|ترکیه|Ankara
Russland|روسیه|Moskau
die Ukraine|اوکراین|Kiew
der Iran|ایران|Teheran
Pakistan|پاکستان|Islamabad
Tadschikistan|تاجکستان|Duschanbe
Usbekistan|ازبکستان|Taschkent
Turkmenistan|ترکمنستان|Aschgabat
Indien|هند|Neu-Delhi
China|چین|Peking
Japan|جاپان|Tokio
Südkorea|کوریای جنوبی|Seoul
Indonesien|اندونزیا|Jakarta
Saudi-Arabien|عربستان سعودی|Riad
der Irak|عراق|Bagdad
Katar|قطر|Doha
Ägypten|مصر|Kairo
Marokko|مراکش|Rabat
Kenia|کنیا|Nairobi
die USA|ایالات متحده|Washington
Kanada|کانادا|Ottawa
Mexiko|مکسیکو|Mexiko-Stadt
Brasilien|برازیل|Brasília
Argentinien|ارجنتاین|Buenos Aires
Australien|استرالیا|Canberra
"""
let countryTextEN = """
Afghanistan|Afghanistan|Kabul
Deutschland|Germany|Berlin
Österreich|Austria|Wien
die Schweiz|Switzerland|Bern
Frankreich|France|Paris
Italien|Italy|Rom
Spanien|Spain|Madrid
Portugal|Portugal|Lissabon
Großbritannien|United Kingdom|London
Irland|Ireland|Dublin
die Niederlande|Netherlands|Amsterdam
Belgien|Belgium|Brüssel
Dänemark|Denmark|Kopenhagen
Schweden|Sweden|Stockholm
Norwegen|Norway|Oslo
Finnland|Finland|Helsinki
Polen|Poland|Warschau
Tschechien|Czechia|Prag
Ungarn|Hungary|Budapest
Griechenland|Greece|Athen
die Türkei|Turkey|Ankara
Russland|Russia|Moskau
die Ukraine|Ukraine|Kiew
der Iran|Iran|Teheran
Pakistan|Pakistan|Islamabad
Tadschikistan|Tajikistan|Duschanbe
Usbekistan|Uzbekistan|Taschkent
Turkmenistan|Turkmenistan|Aschgabat
Indien|India|Neu-Delhi
China|China|Peking
Japan|Japan|Tokio
Südkorea|South Korea|Seoul
Indonesien|Indonesia|Jakarta
Saudi-Arabien|Saudi Arabia|Riad
der Irak|Iraq|Bagdad
Katar|Qatar|Doha
Ägypten|Egypt|Kairo
Marokko|Morocco|Rabat
Kenia|Kenya|Nairobi
die USA|USA|Washington
Kanada|Canada|Ottawa
Mexiko|Mexico|Mexiko-Stadt
Brasilien|Brazil|Brasília
Argentinien|Argentina|Buenos Aires
Australien|Australia|Canberra
"""

struct CountryView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List(pairs(countryText), id: \.self) { c in
            SayRow(de: "\(c[0]) – \(c[2])", fa: c[1], color: .green)
        }
        .navigationTitle(L("کشورها و پایتخت‌ها", "Countries and capitals"))
    }
}

func timeText(_ h: Int, _ m: Int) -> String {
    let names = ["zwölf", "eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf"]
    let now = names[h % 12]
    let next = names[(h + 1) % 12]
    let hour = now == "eins" ? "ein" : now
    let list = ["\(hour) Uhr", "fünf nach \(now)", "zehn nach \(now)", "Viertel nach \(now)", "zwanzig nach \(now)", "fünf vor halb \(next)",
                "halb \(next)", "fünf nach halb \(next)", "zwanzig vor \(next)", "Viertel vor \(next)", "zehn vor \(next)", "fünf vor \(next)"]
    return "Es ist " + list[m / 5]
}

struct ClockGame: View {
    @State private var h = 3
    @State private var m = 0
    @State private var options: [String] = []
    @State private var picked: String?
    @State private var score = 0
    @State private var round = 1
    @State private var mode = 0
    @EnvironmentObject var store: Store
    private let total = 10
    var answer: String { timeText(h, m) }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker(L("درجه", "Difficulty"), selection: $mode) {
                    Text(L("آسان", "Easy")).tag(0); Text(L("متوسط", "Medium")).tag(1); Text(L("سخت", "Hard")).tag(2)
                }
                .pickerStyle(.segmented)
                HStack {
                    Text(L("سؤال \(round) از \(total)", "Question \(round) of \(total)"))
                    Spacer()
                    Label("\(score)", systemImage: "star.fill").foregroundColor(.orange)
                }
                .font(.headline)
                ProgressView(value: Double(round), total: Double(total))
                dial.padding(20).background(brandGradient).clipShape(RoundedRectangle(cornerRadius: 28))
                Text("Wie spät ist es?").font(.title2.bold())
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(options, id: \.self) { o in
                        Button { choose(o) } label: {
                            Text(o).font(.subheadline.bold()).multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity, minHeight: 60).padding(.horizontal, 6)
                                .background(color(o).opacity(picked == nil ? 0.12 : 0.25))
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(color(o), lineWidth: 2))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                if picked != nil {
                    Text(picked == answer ? L("آفرین! درست است ✅", "Well done! ✅") : L("درست: \(answer)", "Correct: \(answer)")).font(.headline)
                    Button { store.say(answer) } label: { Label(L("تلفظ", "Pronounce"), systemImage: "speaker.wave.2.fill") }
                    if round == total { Text(L("نتیجه: \(score) از \(total)", "Result: \(score) of \(total)")).font(.title3.bold()) }
                    Button(round == total ? L("بازی دوباره", "Play again") : L("سؤال بعدی", "Next question")) { next() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                }
            }
            .padding()
        }
        .background(canvas.ignoresSafeArea())
        .navigationTitle(L("بازی ساعت", "Clock game"))
        .onAppear { if options.isEmpty { load() } }
        .onChange(of: mode) { _ in restart() }
    }

    var dial: some View {
        ZStack {
            Circle().fill(Color.white).shadow(radius: 8)
            ForEach(0..<60, id: \.self) { i in
                Capsule().fill(Color.black.opacity(i % 5 == 0 ? 0.7 : 0.25))
                    .frame(width: i % 5 == 0 ? 3 : 1, height: i % 5 == 0 ? 10 : 5)
                    .offset(y: -110).rotationEffect(.degrees(Double(i) * 6))
            }
            ForEach(1...12, id: \.self) { n in
                let a = Double(n) * .pi / 6
                Text("\(n)").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundColor(.black)
                    .offset(x: CGFloat(sin(a)) * 88, y: CGFloat(-cos(a)) * 88)
            }
            hand(55, 8, Double(h % 12) * 30 + Double(m) / 2, .black)
            hand(82, 5, Double(m) * 6, brand)
            Circle().fill(brand).frame(width: 14, height: 14)
        }
        .frame(width: 240, height: 240)
        .environment(\.layoutDirection, .leftToRight)
    }
    func hand(_ length: CGFloat, _ width: CGFloat, _ angle: Double, _ color: Color) -> some View {
        Capsule().fill(color).frame(width: width, height: length).offset(y: -length / 2).rotationEffect(.degrees(angle))
    }
    func color(_ o: String) -> Color {
        guard let p = picked else { return brand }
        return o == answer ? .green : o == p ? .red : .gray
    }
    func choose(_ o: String) {
        guard picked == nil else { return }
        picked = o
        if o == answer { score += 1 }
        UINotificationFeedbackGenerator().notificationOccurred(o == answer ? .success : .error)
    }
    func randomTime() -> (Int, Int) {
        let minutes = mode == 0 ? [0, 30] : mode == 1 ? [0, 15, 30, 45] : Array(stride(from: 0, to: 60, by: 5))
        return (Int.random(in: 1...12), minutes.randomElement() ?? 0)
    }
    func next() {
        if round == total { restart() } else { round += 1; load() }
    }
    func restart() { round = 1; score = 0; load() }
    func load() {
        picked = nil
        (h, m) = randomTime()
        var set: Set<String> = [timeText(h, m)]
        while set.count < 4 { let t = randomTime(); set.insert(timeText(t.0, t.1)) }
        options = set.shuffled()
    }
}

struct GrammarView: View {
    var body: some View {
        NavigationStack {
            List {
                Section(L("گرامر را گام به گام بیاموزید", "Learn grammar step by step")) {
                    NavigationLink { PrepView().lesson(prepLesson) } label: { label(L("حروف اضافه", "Prepositions"), "Präpositionen", "arrow.left.arrow.right", .indigo) }
                    NavigationLink { VerbList(irregular: false).lesson(konjLesson) } label: { label(L("صرف فعل‌ها", "Conjugation"), "Konjugation", "arrow.triangle.branch", .blue) }
                    NavigationLink {
                        LessonView(title: L("زمان گذشته", "Past tense"), text: pastLesson)
                    } label: { label(L("زمان گذشته", "Past tense"), "Perfekt & Präteritum", "clock.fill", .purple) }
                    NavigationLink { PronounView().lesson(pronLesson) } label: { label(L("ضمایر", "Pronouns"), "Pronomen", "person.fill", .teal) }
                    NavigationLink { AdjView().lesson(adjLesson) } label: { label(L("صفت‌ها", "Adjectives"), "Adjektivdeklination", "paintpalette.fill", .orange) }
                    NavigationLink { LessonView(title: L("ساختار جمله", "Sentence structure"), text: satzLesson) } label: { label(L("ساختار جمله", "Sentence structure"), "Satzbau", "text.alignleft", .pink) }
                    NavigationLink { TipsView().lesson(tipLesson) } label: { label(L("نکات گرامری", "Grammar tips"), "Grammatik-Tipps", "lightbulb.fill", .yellow) }
                    NavigationLink { VerbList(irregular: true).lesson(irrLesson) } label: { label(L("فعل‌های بی‌قاعده", "Irregular verbs"), "Unregelmäßige Verben", "list.clipboard.fill", .brown) }
                }
                Section(L("درس‌های بیشتر با آزمون", "More lessons with quizzes")) {
                    ForEach(moreTopics) { t in
                        NavigationLink { MoreLesson(topic: t) } label: { label(isEnglish ? t.en : t.fa, t.id, t.icon, t.color) }
                    }
                }
            }
            .navigationTitle(L("گرامر", "Grammar"))
        }
    }
    func label(_ fa: String, _ de: String, _ icon: String, _ color: Color) -> some View {
        let tags = ["Perfekt & Präteritum": "A2", "Passiv": "B1", "Konjunktiv II": "B1", "Nebensätze": "A2",
                    "Adjektivdeklination": "A2", "Verben mit Präpositionen": "B1", "Unregelmäßige Verben": "A2"]
        return HStack(spacing: 14) {
            IconBadge(name: icon, color: color)
            VStack(alignment: .leading, spacing: 3) {
                Text(fa).font(.headline)
                Text(de).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Text(tags[de] ?? "A1").font(.caption.bold()).foregroundColor(brand)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(brand.opacity(0.1)).clipShape(Capsule())
        }
        .padding(.vertical, 6)
    }
}

struct Badge: Identifiable {
    let id: String
    let icon: String
    let value: Int
    let goal: Int
    var name: String = ""
}

struct Achievements: View {
    @EnvironmentObject var store: Store
    var badges: [Badge] {
        let known = store.known.count
        let mastered = store.boxes.values.filter { $0 == 5 }.count
        var list: [Badge] = []
        for g in [50, 250, 1000, 2500, 5000] {
            list.append(Badge(id: L("\(g) لغت", "\(g) words"), icon: "book.fill", value: known, goal: g))
        }
        for g in [50, 500, 2000] {
            list.append(Badge(id: L("\(g) لغت تثبیت‌شده", "\(g) mastered"), icon: "brain.head.profile", value: mastered, goal: g))
        }
        for g in [7, 30, 100, 365] {
            list.append(Badge(id: L("\(g) روز پیاپی", "\(g)-day streak"), icon: "flame.fill", value: store.streak, goal: g))
        }
        for g in [1000, 10000, 50000] {
            list.append(Badge(id: "\(g) XP", icon: "trophy.fill", value: store.xp, goal: g))
        }
        let fa = ["اولین جوانه", "شکارچی لغت", "گنجینه‌دار", "استاد واژه‌ها", "فاتح ۵۰۰۰", "حافظهٔ تیز", "ذهن پولادین", "نابغهٔ حافظه",
                  "شعلهٔ روشن", "ارادهٔ آهنین", "صد روز طلایی", "افسانهٔ یک‌ساله", "ستارهٔ درخشان", "قهرمان میدان", "پادشاه آلمانی"]
        let en = ["First Sprout", "Word Hunter", "Treasure Keeper", "Word Master", "Conqueror of 5000", "Sharp Memory", "Steel Mind", "Memory Genius",
                  "Bright Flame", "Iron Will", "Golden Hundred", "Year-long Legend", "Shining Star", "Arena Champion", "King of German"]
        for i in list.indices where i < fa.count {
            list[i].name = L(fa[i], en[i])
        }
        return list
    }
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
            ForEach(badges) { b in
                VStack(spacing: 6) {
                    Image(systemName: b.value >= b.goal ? b.icon : "lock.fill").font(.title2)
                        .foregroundColor(.white)
                        .frame(width: 52, height: 52)
                        .background(b.value >= b.goal ? Color.orange : Color.gray.opacity(0.4))
                        .clipShape(Circle())
                    Text(b.name).font(.caption.bold())
                    Text(b.id).font(.caption2).foregroundColor(.secondary)
                    ProgressView(value: Double(min(b.value, b.goal)), total: Double(b.goal))
                    Text("\(min(b.value, b.goal))/\(b.goal)").font(.caption2).foregroundColor(.secondary)
                }
                .multilineTextAlignment(.center)
            }
        }
    }
}
// MARK: - درس‌های مفصل گرامر
struct LessonView: View {
    let title: String
    let text: String
    var body: some View {
        List {
            ForEach(Array(text.components(separatedBy: "\n#").enumerated()), id: \.offset) { _, block in
                let lines = block.split(separator: "\n").map(String.init)
                Section(String((lines.first ?? "").drop { $0 == "#" || $0 == " " })) {
                    ForEach(Array(lines.dropFirst().enumerated()), id: \.offset) { _, line in
                        let p = line.split(separator: "|").map(String.init)
                        if p.count == 2 {
                            VStack(alignment: .leading, spacing: 4) {
                                German(text: p[0]).font(.headline)
                                Text(p[1]).foregroundColor(.secondary)
                            }
                        } else {
                            Text(line)
                        }
                    }
                }
            }
        }
        .navigationTitle(title)
    }
}

extension View {
    func lesson(_ text: String) -> some View {
        toolbar {
            NavigationLink(L("شرح کامل", "Full lesson")) { LessonView(title: L("شرح کامل", "Full lesson"), text: text) }
        }
    }
}

var prepLesson: String { isEnglish ? prepLessonEN : prepLessonFA }
let prepLessonFA = """
# همیشه با Akkusativ
durch, für, gegen, ohne, um, bis, entlang (بعد از اسم)
Das Geschenk ist für meinen Bruder.|تحفه برای برادرم است.
Wir gehen durch den Park.|ما از میان پارک می‌رویم.
# همیشه با Dativ
aus, bei, mit, nach, seit, von, zu, gegenüber, ab
Ich fahre mit dem Bus.|من با بس می‌روم.
Seit einem Jahr lerne ich Deutsch.|از یک سال به این‌سو آلمانی می‌آموزم.
# دوگانه (Wechselpräpositionen)
an, auf, hinter, in, neben, über, unter, vor, zwischen
سؤال wohin? (حرکت به سوی جای) Akkusativ و سؤال wo? (موقعیت) Dativ می‌خواهد.
Ich lege das Buch auf den Tisch.|کتاب را روی میز می‌گذارم.
Das Buch liegt auf dem Tisch.|کتاب روی میز است.
# با Genitiv
während, wegen, trotz, statt, innerhalb, außerhalb
Trotz des Regens gehen wir.|با وجود باران می‌رویم.
# ادغام‌ها
in dem = im، an dem = am، zu der = zur، zu dem = zum، in das = ins، bei dem = beim
"""

var konjLesson: String { isEnglish ? konjLessonEN : konjLessonFA }
let konjLessonFA = """
# پسوندهای زمان حال
ich -e، du -st، er/sie/es -t، wir -en، ihr -t، sie/Sie -en
ich lerne, du lernst, er lernt|من می‌آموزم، تو می‌آموزی، او می‌آموزد
اگر ریشه به t یا d ختم شود، یک e اضافه می‌شود.
du arbeitest, er findet|تو کار می‌کنی، او می‌یابد
# تغییر حرف صدادار (du و er)
du fährst, er fährt|a به ä
du sprichst, er spricht|e به i
du liest, er liest|e به ie
# فعل‌های جداشدنی
پیشوند جداشدنی در جملهٔ ساده به آخر می‌رود.
Ich stehe um sechs Uhr auf.|ساعت شش برمی‌خیزم.
پیشوندهای be, emp, ent, er, ge, ver, zer هرگز جدا نمی‌شوند.
# فعل‌های مدال
Ich kann gut kochen.|خوب آشپزی کرده می‌توانم.
Du musst heute lernen.|امروز باید درس بخوانی.
# امر
Komm! Kommt! Kommen Sie!|بیا! بیایید! تشریف بیاورید!
# آینده
Ich werde morgen arbeiten.|فردا کار خواهم کرد.
"""

var pastLesson: String { isEnglish ? pastLessonEN : pastLessonFA }
let pastLessonFA = """
# Perfekt
بیشتر در گفتار: haben یا sein در جای دوم و Partizip II در آخر.
Ich habe Brot gekauft.|نان خریدم.
Er ist nach Kabul gefahren.|او به کابل رفت.
sein برای حرکت به جای دیگر، تغییر حالت و فعل‌های sein و bleiben است.
# ساختن Partizip II
gemacht, gearbeitet|باقاعده: ge + ریشه + t
gefahren, gesehen|بی‌قاعده: ge + ریشه + en
aufgestanden, eingekauft|جداشدنی: ge بعد از پیشوند
besucht, studiert|جدانشدنی و ختم به ieren: بدون ge
# Präteritum
بیشتر در نوشتار؛ war, hatte و فعل‌های مدال در گفتار هم رایج‌اند.
ich machte, du machtest, er machte|باقاعده
ich ging, du gingst, er ging|بی‌قاعده
Wir waren zu Hause.|ما در خانه بودیم.
Ich hatte keine Zeit.|وقت نداشتم.
# Plusquamperfekt
کاری که پیش از یک کار گذشتهٔ دیگر انجام شده بود.
Als er ankam, war ich schon gegangen.|وقتی رسید، من رفته بودم.
"""

var pronLesson: String { isEnglish ? pronLessonEN : pronLessonFA }
let pronLessonFA = """
# شخصی: Nominativ، Akkusativ، Dativ
ich, mich, mir|من
du, dich, dir|تو
er, ihn, ihm|او (مذکر)
sie, sie, ihr|او (مؤنث)
es, es, ihm|آن
wir, uns, uns|ما
ihr, euch, euch|شما
sie / Sie, sie / Sie, ihnen / Ihnen|آنها / شما (رسمی)
# ملکی
mein, dein, sein, ihr, unser, euer, ihr, Ihr|پسوندشان مانند ein تغییر می‌کند
Das ist meine Schwester.|این خواهرم است.
# انعکاسی
mich, dich, sich, uns, euch, sich|ضمایر انعکاسی در Akkusativ
Ich wasche mir die Hände.|دست‌هایم را می‌شویم.
# موصولی
Der Mann, der dort steht, ist mein Lehrer.|مردی که آنجا ایستاده، معلم من است.
Die Frau, der ich helfe, ist alt.|زنی که کمکش می‌کنم، پیر است.
"""

var adjLesson: String { isEnglish ? adjLessonEN : adjLessonFA }
let adjLessonFA = """
# بعد از der, die, das
در Nominativ مفرد و Akkusativ مؤنث و خنثی e؛ در دیگر حالت‌ها en.
der gute Mann, den guten Mann, dem guten Mann|مذکر: N, A, D
die gute Frau, der guten Frau|مؤنث: N/A, D
das gute Kind, dem guten Kind|خنثی: N/A, D
die guten Kinder|جمع
# بعد از ein, kein, mein
ein guter Mann, ein gutes Kind, eine gute Frau|Nominativ
einen guten Mann|Akkusativ مذکر
einem guten Mann, einer guten Frau|Dativ
# بدون حرف تعریف
guter Wein, gute Milch, gutes Brot|صفت نشانهٔ جنس را می‌گیرد
mit gutem Wein, mit guter Milch|Dativ
# بدون پسوند
Das Kind ist gut.|صفت بعد از sein صرف نمی‌شود.
# مقایسه
Er ist größer als ich.|او از من قدبلندتر است.
Sie ist so groß wie ich.|او هم‌قد من است.
"""

var satzLesson: String { isEnglish ? satzLessonEN : satzLessonFA }
let satzLessonFA = """
# جملهٔ اصلی: فعل در جای دوم
Heute lerne ich Deutsch.|امروز آلمانی می‌آموزم.
# سؤال
Kommst du morgen?|فردا می‌آیی؟
Wann kommst du?|چه وقت می‌آیی؟
# ترتیب قیدها
زمان، سبب، طرز، مکان (TeKaMoLo)
Ich fahre heute wegen der Arbeit mit dem Zug nach Berlin.|امروز به خاطر کار با قطار به برلین می‌روم.
# بعد از und, aber, oder, denn, sondern
ترتیب کلمات تغییر نمی‌کند.
Ich bleibe, denn ich bin krank.|می‌مانم، چون مریض استم.
# جملهٔ فرعی: فعل در آخر
weil, dass, wenn, als, ob, obwohl, damit, bevor, nachdem
Ich bleibe, weil ich krank bin.|می‌مانم، چون مریض استم.
Wenn es regnet, bleibe ich hier.|اگر باران ببارد، اینجا می‌مانم.
# منفی ساختن
Ich habe kein Auto.|موتر ندارم.
Ich komme heute nicht.|امروز نمی‌آیم.
"""

var tipLesson: String { isEnglish ? tipLessonEN : tipLessonFA }
let tipLessonFA = """
# شناختن جنس اسم
-ung, -heit, -keit, -schaft, -ion, -tät|معمولاً die
-chen, -lein|همیشه das
-er (شخص مذکر), -ling, -ismus|معمولاً der
روزها، ماه‌ها و فصل‌ها der استند.
# حالت‌ها
Nominativ: wer? was?|فاعل
Akkusativ: wen? was?|مفعول مستقیم
Dativ: wem?|گیرنده
Genitiv: wessen?|مالکیت
# نوشتن
همهٔ اسم‌ها با حرف بزرگ شروع می‌شوند.
"""

var irrLesson: String { isEnglish ? irrLessonEN : irrLessonFA }
let irrLessonFA = """
# سه شکل اصلی را یکجا حفظ کنید
مصدر، Präteritum و Partizip II
# گروه‌های تغییر صدا
bleiben, blieb, geblieben|ei, ie, ie
fliegen, flog, geflogen|ie, o, o
finden, fand, gefunden|i, a, u
nehmen, nahm, genommen|e, a, o
geben, gab, gegeben|e, a, e
fahren, fuhr, gefahren|a, u, a
# فعل‌های مختلط
bringen, brachte, gebracht|تغییر ریشه با پسوند te و t
denken, dachte, gedacht|فکر کردن
wissen, wusste, gewusst|دانستن
"""

var isEnglish: Bool { UserDefaults.standard.string(forKey: "lang") == "en" }
func L(_ fa: String, _ en: String) -> String { isEnglish ? en : fa }
let englishNames: [String: String] = ["لغات C2": "C2 vocabulary","انسان و خانواده": "People and family","بدن و صحت": "Body and health","لباس و اشیای شخصی": "Clothes and belongings","خوردن و نوشیدن": "Food and drink","خانه و زندگی": "Home and living","اعداد و وقت": "Numbers and time","مکتب و زبان": "School and language","کار و مسلک": "Work and careers","خرید و پول": "Shopping and money","سفر و شهر": "Travel and city","طبیعت و هوا": "Nature and weather","رنگ‌ها و توصیف": "Colours and description","تفریح و ارتباطات": "Leisure and communication","فعل‌ها": "Verbs","کلمات دستوری و عبارات": "Function words and phrases","خانواده و روابط": "Family and relationships","شخصیت و احساسات": "Personality and feelings","صحت و بدن": "Health and body","خانه و وسایل": "Home and appliances","اشیا، مواد و تخنیک": "Objects, materials, technology","آموزش و زبان": "Education and language","اقتصاد، پول و خرید": "Economy, money, shopping","سفر، ترافیک و مکان‌ها": "Travel, traffic, places","طبیعت و محیط زیست": "Nature and environment","رسانه، فرهنگ و تفریح": "Media, culture, leisure","سیاست، جامعه و قانون": "Politics, society, law","گفتگو و ارتباط": "Conversation","کارهای روزمره و حرکت": "Daily routines and movement","برنامه، تغییر و نتیجه": "Plans, change, results","تفکر، نظر و گفتگو": "Thinking and opinions","صفت‌ها و توصیف": "Adjectives","وقت، مقدار و اندازه": "Time, amount, size","کلمات دستوری و ربط": "Grammar words","مفاهیم و کلمات عمومی": "General concepts","تغییر، روند و تأثیر": "Change and impact","احساسات و حالات": "Emotions","شخصیت و اخلاق": "Character and ethics","علم، تحقیق و مفاهیم اکادمیک": "Science and academia","عبارات و اصطلاحات": "Phrases and idioms","همه": "All","اسم": "Noun","فعل": "Verb","صفت": "Adjective","قید": "Adverb","قید و سایر": "Adverb/other","ضمیر": "Pronoun","حرف اضافه": "Preposition","حرف ربط": "Conjunction","کلمه پرسشی": "Question word","عدد": "Number","اصطلاح": "Idiom","سایر": "Other","بدون مفعول": "No object","ترکیب ثابت": "Fixed expression","مصدر فعل دیگر (Modalverb)": "Modal verb"]
func trName(_ name: String) -> String { isEnglish ? (englishNames[name] ?? name) : name }

let prepLessonEN = """
# Always accusative
durch, für, gegen, ohne, um, bis, entlang (after the noun)
Das Geschenk ist für meinen Bruder.|The present is for my brother.
# Always dative
aus, bei, mit, nach, seit, von, zu, gegenüber, ab
Ich fahre mit dem Bus.|I go by bus.
# Two-way prepositions
an, auf, hinter, in, neben, über, unter, vor, zwischen
Use the accusative for wohin? (movement) and the dative for wo? (position).
Ich lege das Buch auf den Tisch.|I put the book on the table.
Das Buch liegt auf dem Tisch.|The book is on the table.
# With genitive
während, wegen, trotz, statt, innerhalb, außerhalb
# Contractions
in dem = im, an dem = am, zu der = zur, zu dem = zum, in das = ins, bei dem = beim
"""

let konjLessonEN = """
# Present tense endings
ich -e, du -st, er/sie/es -t, wir -en, ihr -t, sie/Sie -en
Stems ending in t or d add an e: du arbeitest, er findet.
# Vowel changes (du and er)
du fährst, er fährt|a to ä
du sprichst, er spricht|e to i
du liest, er liest|e to ie
# Separable verbs
Ich stehe um sechs Uhr auf.|I get up at six.
The prefixes be, emp, ent, er, ge, ver, zer never separate.
# Modal verbs
Ich kann gut kochen.|I can cook well.
# Imperative
Komm! Kommt! Kommen Sie!|Come!
# Future
Ich werde morgen arbeiten.|I will work tomorrow.
"""

let pastLessonEN = """
# Perfekt
Mostly spoken: haben or sein in second position, Partizip II at the end.
Ich habe Brot gekauft.|I bought bread.
Er ist nach Kabul gefahren.|He went to Kabul.
Use sein for movement, change of state, sein and bleiben.
# Partizip II
gemacht, gearbeitet|regular: ge + stem + t
gefahren, gesehen|irregular: ge + stem + en
aufgestanden, eingekauft|separable: ge after the prefix
besucht, studiert|inseparable and -ieren: no ge
# Präteritum
Mostly written; war, hatte and modals are common in speech too.
ich machte, ich ging|regular, irregular
# Plusquamperfekt
Als er ankam, war ich schon gegangen.|When he arrived, I had already left.
"""

let pronLessonEN = """
# Personal: nominative, accusative, dative
ich, mich, mir|I, me
du, dich, dir|you
er, ihn, ihm|he, him
sie, sie, ihr|she, her
es, es, ihm|it
wir, uns, uns|we, us
ihr, euch, euch|you (plural)
sie / Sie, sie / Sie, ihnen / Ihnen|they / you (formal)
# Possessives
mein, dein, sein, ihr, unser, euer, ihr, Ihr|endings like ein
# Reflexive
Ich wasche mir die Hände.|I wash my hands.
# Relative
Der Mann, der dort steht, ist mein Lehrer.|The man standing there is my teacher.
Die Frau, der ich helfe, ist alt.|The woman I am helping is old.
"""

let adjLessonEN = """
# After der, die, das
Ending e in the nominative singular and feminine/neuter accusative; otherwise en.
der gute Mann, den guten Mann, dem guten Mann|masculine: N, A, D
die guten Kinder|plural
# After ein, kein, mein
ein guter Mann, ein gutes Kind, eine gute Frau|nominative
einen guten Mann|masculine accusative
einem guten Mann, einer guten Frau|dative
# Without article
guter Wein, gute Milch, gutes Brot|the adjective shows the gender
# No ending
Das Kind ist gut.|No ending after sein.
# Comparison
Er ist größer als ich.|He is taller than me.
Sie ist so groß wie ich.|She is as tall as me.
"""

let satzLessonEN = """
# Main clause: verb in second position
Heute lerne ich Deutsch.|Today I am learning German.
# Questions
Wann kommst du?|When are you coming?
# Order of adverbials
Time, cause, manner, place (TeKaMoLo)
Ich fahre heute wegen der Arbeit mit dem Zug nach Berlin.|Today I am taking the train to Berlin for work.
# und, aber, oder, denn, sondern
The word order does not change.
# Subordinate clause: verb at the end
weil, dass, wenn, als, ob, obwohl, damit, bevor, nachdem
Ich bleibe, weil ich krank bin.|I am staying because I am ill.
# Negation
Ich habe kein Auto.|I do not have a car.
Ich komme heute nicht.|I am not coming today.
"""

let tipLessonEN = """
# Noun gender
-ung, -heit, -keit, -schaft, -ion, -tät|usually die
-chen, -lein|always das
male persons in -er, -ling, -ismus|usually der
Days, months and seasons are der.
# Cases
Nominativ: wer? was?|subject
Akkusativ: wen? was?|direct object
Dativ: wem?|recipient
Genitiv: wessen?|possession
# Writing
All nouns start with a capital letter.
"""

let irrLessonEN = """
# Learn the three forms together
Infinitive, Präteritum, Partizip II
# Vowel patterns
bleiben, blieb, geblieben|ei, ie, ie
fliegen, flog, geflogen|ie, o, o
finden, fand, gefunden|i, a, u
nehmen, nahm, genommen|e, a, o
geben, gab, gegeben|e, a, e
fahren, fuhr, gefahren|a, u, a
# Mixed verbs
bringen, brachte, gebracht|to bring
denken, dachte, gedacht|to think
wissen, wusste, gewusst|to know
"""

// MARK: - درس‌های تازه
struct MoreTopic: Identifiable {
    let id: String
    let fa: String
    let en: String
    let icon: String
    let color: Color
    let lessonFA: String
    let lessonEN: String
    let quiz: String
}

let moreTopics: [MoreTopic] = [
MoreTopic(id: "Artikel und Fälle", fa: "حرف تعریف و چهار حالت", en: "Articles and the four cases", icon: "square.grid.2x2.fill", color: .cyan, lessonFA: """
# حالت چیست؟
حالت (Kasus) نقش اسم را در جمله نشان می‌دهد و حرف تعریف را تغییر می‌دهد.
Nominativ: wer? was?|فاعل: چه کسی کار را انجام می‌دهد
Akkusativ: wen? was?|مفعول مستقیم
Dativ: wem?|گیرنده: به چه کسی
Genitiv: wessen?|مالکیت: از چه کسی
# حرف تعریف معین (مذکر، مؤنث، خنثی، جمع)
der, die, das, die|Nominativ
den, die, das, die|Akkusativ
dem, der, dem, den (+n)|Dativ
des (+s), der, des (+s), der|Genitiv
# حرف تعریف نامعین
ein, eine, ein|Nominativ
einen, eine, ein|Akkusativ
einem, einer, einem|Dativ
eines, einer, eines|Genitiv
# یک جمله با سه حالت
Der Vater gibt dem Sohn einen Ball.|پدر به پسر یک توپ می‌دهد.
""", lessonEN: """
# What is a case?
The case shows the role of a noun and changes its article.
Nominativ: wer? was?|subject: who does it
Akkusativ: wen? was?|direct object
Dativ: wem?|receiver: to whom
Genitiv: wessen?|possession: whose
# Definite article (masculine, feminine, neuter, plural)
der, die, das, die|Nominativ
den, die, das, die|Akkusativ
dem, der, dem, den (+n)|Dativ
des (+s), der, des (+s), der|Genitiv
# Indefinite article
ein, eine, ein|Nominativ
einen, eine, ein|Akkusativ
einem, einer, einem|Dativ
eines, einer, eines|Genitiv
# One sentence, three cases
Der Vater gibt dem Sohn einen Ball.|The father gives the son a ball.
""", quiz: """
___ Mann liest.|Der|Den|Dem
Ich sehe ___ Mann.|den|der|dem
Ich helfe ___ Frau.|der|die|den
Er gibt ___ Kind ein Buch.|dem|das|den
Das ist das Auto ___ Lehrers.|des|dem|den
Wir kaufen ___ Tisch.|einen|ein|einem
"""),
MoreTopic(id: "Modalverben", fa: "فعل‌های مدال", en: "Modal verbs", icon: "slider.horizontal.3", color: .mint, lessonFA: """
# ساختار
فعل مدال در جای دوم صرف می‌شود و فعل اصلی به شکل مصدر در آخر جمله می‌آید.
Ich kann gut schwimmen.|خوب آب‌بازی کرده می‌توانم.
# معنی‌ها
können|توانستن
müssen|مجبور بودن، باید
dürfen|اجازه داشتن
sollen|باید (به گفتهٔ کس دیگر)
wollen|خواستن
möchten|خواهش مؤدبانه: میل داشتن
# صرف در حال (ich و er شکل یکسان دارند)
ich kann, du kannst, er kann|können
ich muss, du musst, er muss|müssen
ich darf, du darfst, er darf|dürfen
ich will, du willst, er will|wollen
# توجه
nicht müssen|مجبور نیستی
nicht dürfen|اجازه نداری
""", lessonEN: """
# Structure
The modal verb is conjugated in second position and the main verb goes to the end as an infinitive.
Ich kann gut schwimmen.|I can swim well.
# Meanings
können|can, to be able to
müssen|must, to have to
dürfen|may, to be allowed to
sollen|should (someone else says so)
wollen|to want
möchten|would like (polite)
# Present tense (ich and er are identical)
ich kann, du kannst, er kann|können
ich muss, du musst, er muss|müssen
ich darf, du darfst, er darf|dürfen
ich will, du willst, er will|wollen
# Note
nicht müssen|do not have to
nicht dürfen|must not
""", quiz: """
Du ___ hier nicht rauchen.|darfst|darf|dürft
Ich ___ gut kochen.|kann|kannst|können
Er ___ heute arbeiten.|muss|musst|müssen
Wir ___ einen Kaffee.|möchten|möchte|möchtet
___ du mitkommen?|Willst|Will|Wollt
"""),
MoreTopic(id: "Konjunktiv II", fa: "آرزو، شرط و خواهش", en: "Wishes, conditions, requests", icon: "sparkles", color: .purple, lessonFA: """
# کاربرد
برای خواهش مؤدبانه، آرزو، مشوره و شرط غیرواقعی.
Könnten Sie mir helfen?|می‌توانید به من کمک کنید؟
Ich hätte gern ein Wasser.|لطفاً یک آب می‌خواهم.
An deiner Stelle würde ich lernen.|اگر جای تو می‌بودم، درس می‌خواندم.
# ساختن
بیشتر فعل‌ها: würde + مصدر. برای sein، haben و مدال‌ها شکل خودشان استفاده می‌شود.
wäre, hätte, könnte, müsste, dürfte|
# شرط غیرواقعی
Wenn ich Zeit hätte, würde ich kommen.|اگر وقت می‌داشتم، می‌آمدم.
# گذشته
Wenn ich das gewusst hätte, wäre ich gekommen.|اگر این را می‌دانستم، می‌آمدم.
""", lessonEN: """
# Use
Polite requests, wishes, advice and unreal conditions.
Könnten Sie mir helfen?|Could you help me?
Ich hätte gern ein Wasser.|I would like a water.
An deiner Stelle würde ich lernen.|In your place I would study.
# Form
Most verbs: würde + infinitive. sein, haben and modals use their own forms.
wäre, hätte, könnte, müsste, dürfte|
# Unreal condition
Wenn ich Zeit hätte, würde ich kommen.|If I had time, I would come.
# Past
Wenn ich das gewusst hätte, wäre ich gekommen.|If I had known, I would have come.
""", quiz: """
Wenn ich reich ___, würde ich reisen.|wäre|bin|war
Ich ___ gern einen Tee.|hätte|habe|hatte
___ Sie mir bitte helfen?|Könnten|Konnten|Kann
Er ___ gern mitkommen.|würde|wird|wurde
"""),
MoreTopic(id: "Passiv", fa: "جملهٔ مجهول", en: "Passive voice", icon: "arrow.uturn.backward.circle.fill", color: .brown, lessonFA: """
# کاربرد
وقتی خودِ کار مهم است، نه کسی که آن را انجام می‌دهد.
# ساختار: werden + Partizip II
Das Haus wird gebaut.|خانه ساخته می‌شود.
Das Haus wurde gebaut.|خانه ساخته شد.
Das Haus ist gebaut worden.|خانه ساخته شده است.
Das Haus muss gebaut werden.|خانه باید ساخته شود.
# از معلوم به مجهول
Der Mann liest den Brief.|معلوم
Der Brief wird von dem Mann gelesen.|مجهول: مفعول Akkusativ فاعل می‌شود
""", lessonEN: """
# Use
When the action matters, not who does it.
# Form: werden + past participle
Das Haus wird gebaut.|The house is being built.
Das Haus wurde gebaut.|The house was built.
Das Haus ist gebaut worden.|The house has been built.
Das Haus muss gebaut werden.|The house must be built.
# Active to passive
Der Mann liest den Brief.|active
Der Brief wird von dem Mann gelesen.|passive: the accusative object becomes the subject
""", quiz: """
Das Auto ___ repariert.|wird|ist werden|hat
Der Brief ___ gestern geschrieben.|wurde|würde|hat
Die Tür muss geschlossen ___.|werden|worden|wird
Das Essen ist schon gekocht ___.|worden|geworden|werden
"""),
MoreTopic(id: "Nebensätze", fa: "جمله‌های فرعی و ربط", en: "Subordinate clauses", icon: "link", color: .indigo, lessonFA: """
# قاعده
در جملهٔ فرعی فعل صرف‌شده در آخر می‌آید و پیش از آن کامه است.
Ich weiß, dass er kommt.|می‌دانم که او می‌آید.
# wenn و als
Wenn ich Zeit habe, lese ich.|هر وقت وقت داشته باشم، می‌خوانم.
Als ich Kind war, lebte ich dort.|وقتی طفل بودم، آنجا زندگی می‌کردم.
# سبب، تضاد و هدف
weil|چون
obwohl|با آنکه
damit|تا اینکه
# جملهٔ موصولی
Der Mann, den ich kenne, ist Arzt.|مردی که می‌شناسم داکتر است.
Das Kind, dem ich helfe, ist klein.|طفلی که کمکش می‌کنم خرد است.
""", lessonEN: """
# Rule
In a subordinate clause the conjugated verb goes to the end, after a comma.
Ich weiß, dass er kommt.|I know that he is coming.
# wenn and als
Wenn ich Zeit habe, lese ich.|Whenever I have time, I read.
Als ich Kind war, lebte ich dort.|When I was a child, I lived there.
# Reason, contrast, purpose
weil|because
obwohl|although
damit|so that
# Relative clauses
Der Mann, den ich kenne, ist Arzt.|The man I know is a doctor.
Das Kind, dem ich helfe, ist klein.|The child I help is small.
""", quiz: """
Ich bleibe, weil ich krank ___.|bin|ist|sein
___ ich klein war, spielte ich viel.|Als|Wenn|Ob
Er kommt, ___ er müde ist.|obwohl|trotzdem|deshalb
Die Frau, ___ dort steht, ist Lehrerin.|die|der|den
Ich frage, ___ er kommt.|ob|oder|denn
"""),
MoreTopic(id: "Verben mit Präpositionen", fa: "فعل‌ها با حرف اضافه", en: "Verbs with prepositions", icon: "link.badge.plus", color: .teal, lessonFA: """
# قاعده
بسیاری از فعل‌ها حرف اضافهٔ ثابت دارند. فعل و حرف اضافه و حالت را یکجا حفظ کنید.
# با Akkusativ
warten auf|منتظر بودن
denken an|فکر کردن به
sich freuen auf|بی‌صبرانه منتظر بودن
sich interessieren für|علاقه داشتن به
bitten um|خواهش کردن
# با Dativ
sprechen mit|گپ زدن با
fragen nach|پرسیدن دربارهٔ
teilnehmen an|اشتراک کردن در
träumen von|خواب دیدن دربارهٔ
# پرسش و ضمیر
Worauf wartest du?|منتظر چه هستی؟
Ich warte darauf.|منتظر آن هستم.
Auf wen wartest du?|منتظر کی هستی؟
""", lessonEN: """
# Rule
Many verbs take a fixed preposition. Learn verb, preposition and case together.
# With accusative
warten auf|to wait for
denken an|to think of
sich freuen auf|to look forward to
sich interessieren für|to be interested in
bitten um|to ask for
# With dative
sprechen mit|to talk with
fragen nach|to ask about
teilnehmen an|to take part in
träumen von|to dream of
# Questions and pronouns
Worauf wartest du?|What are you waiting for?
Ich warte darauf.|I am waiting for it.
Auf wen wartest du?|Who are you waiting for?
""", quiz: """
Ich warte ___ den Bus.|auf|an|für
Er denkt ___ seine Familie.|an|auf|über
Sie spricht ___ dem Lehrer.|mit|zu|an
Wir interessieren uns ___ Kunst.|für|um|in
Ich träume ___ einer Reise.|von|über|an
""")
]

struct MoreLesson: View {
    let topic: MoreTopic
    var body: some View {
        LessonView(title: isEnglish ? topic.en : topic.fa, text: isEnglish ? topic.lessonEN : topic.lessonFA)
            .toolbar {
                NavigationLink(L("آزمون", "Quiz")) { PrepQuiz(source: topic.quiz) }
            }
    }
}
