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

let levels = ["A1", "A2", "B1", "B2", "C1"]
let levelColors: [Color] = [.red, .green, .blue, .purple, .orange]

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
let canvas = LinearGradient(colors: [Color.orange.opacity(0.10), Color.pink.opacity(0.07), Color.blue.opacity(0.10)], startPoint: .top, endPoint: .bottom)

@main
struct WortApp: App {
    @StateObject private var store = Store()
    @AppStorage("theme") private var theme = 0
    @AppStorage("seen") private var seen = false
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView().tabItem { Label("خانه", systemImage: "house.fill") }
                SearchView().tabItem { Label("جستجو", systemImage: "magnifyingglass") }
                GrammarView().tabItem { Label("گرامر", systemImage: "graduationcap.fill") }
                PracticeView().tabItem { Label("تمرین", systemImage: "bolt.fill") }
                ProfileView().tabItem { Label("پروفایل", systemImage: "person.fill") }
            }
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .tint(brand)
            .preferredColorScheme(theme == 1 ? .light : theme == 2 ? .dark : nil)
            .onChange(of: phase) { _ in store.refreshDay() }
            .fullScreenCover(isPresented: Binding(get: { !seen }, set: { seen = !$0 })) {
                Onboarding(seen: $seen).environment(\.layoutDirection, .rightToLeft)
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
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
    }
}

struct IconBadge: View {
    let name: String
    let color: Color
    var body: some View {
        Image(systemName: name)
            .font(.title3)
            .foregroundColor(.white)
            .frame(width: 46, height: 46)
            .background(color.gradient)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    @AppStorage("level") private var level = 0
    let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    hero
                    LevelPicker(level: $level)
                    wordOfDay
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Array(Book.shared.groups(level).enumerated()), id: \.element) { i, group in
                            tile(i, group)
                        }
                    }
                }
                .padding()
            }
            .background(canvas.ignoresSafeArea())
            .navigationTitle("واژه‌نامه رضا وفا")
        }
    }

    var hero: some View {
        let list = pool(level)
        let total = max(list.count, 1)
        let done = list.filter { store.known.contains($0.n) }.count
        let part = Double(done) / Double(total)
        return HStack(spacing: 18) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.25), lineWidth: 10)
                Circle().trim(from: 0, to: part)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(part * 100))٪").font(.headline)
            }
            .frame(width: 86, height: 86)
            VStack(alignment: .leading, spacing: 8) {
                Text("\(done) از \(total) لغت \(levels[level])").font(.title3.bold())
                Label("\(store.streak) روز پیاپی", systemImage: "flame.fill")
                Label("امروز \(store.today) تمرین", systemImage: "checkmark.seal.fill")
            }
            Spacer()
        }
        .foregroundColor(.white)
        .padding(20)
        .background(brandGradient)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    @ViewBuilder var wordOfDay: some View {
        let all = pool(level)
        if !all.isEmpty {
            let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
            let w = all[(day * 37) % all.count]
            NavigationLink {
                DetailView(word: w)
            } label: {
                HStack(spacing: 14) {
                    IconBadge(name: "sun.max.fill", color: .orange)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("لغت امروز").font(.caption).foregroundColor(.secondary)
                        German(text: w.title).font(.headline).foregroundColor(w.color)
                        Text(w.fa).foregroundColor(.primary)
                    }
                    Spacer()
                }
                .modifier(Panel())
            }
        }
    }

    func tile(_ i: Int, _ group: String) -> some View {
        let list = words(inGroup: group, level: level)
        let done = list.filter { store.known.contains($0.n) }.count
        let color = groupColors[i % groupColors.count]
        return NavigationLink {
            GroupView(group: group, level: level)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                IconBadge(name: icon(group), color: color)
                Text(group)
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)
                ProgressView(value: Double(done), total: Double(max(list.count, 1))).tint(color)
                Text("\(done) از \(list.count)").font(.caption).foregroundColor(.secondary)
            }
            .padding(14)
            .background(color.opacity(0.14))
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: color.opacity(0.18), radius: 8, y: 5)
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
                WordList(title: group, words: words(inGroup: group, level: level))
            } label: {
                Label("همه لغات این بخش", systemImage: "square.stack.3d.up.fill")
            }
            ForEach(ids, id: \.self) { i in
                NavigationLink {
                    WordList(title: cats[i].fa, words: Book.shared.words.filter { $0.c == i })
                } label: {
                    VStack(alignment: .leading) {
                        Text(cats[i].fa)
                        Text(cats[i].de).font(.caption).foregroundColor(.secondary)
                    }
                }
            }
        }
        .navigationTitle(group)
    }
}

enum Mode: String, Identifiable, CaseIterable {
    case cards, quiz, listen, article
    var id: String { rawValue }
    var title: String {
        switch self {
        case .cards: return "فلش‌کارت"
        case .quiz: return "کوییز معنی"
        case .listen: return "شنیدن و انتخاب"
        case .article: return "der، die یا das؟"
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
                        row("arrow.clockwise", brand, "مرور امروز", "\(store.dueWords.count) لغت آماده مرور")
                    }
                    .disabled(store.dueWords.isEmpty)
                    ForEach(Mode.allCases) { m in
                        Button { session = makeSession(m, pool(level)) } label: {
                            row(m.icon, m.color, m.title, "۲۰ سوال تصادفی")
                        }
                    }
                }
                .padding()
            }
            .background(canvas.ignoresSafeArea())
            .navigationTitle("تمرین")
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

struct VerbSections: View {
    let verb: Verb
    let persons = ["ich", "du", "er/sie/es", "wir", "ihr", "sie/Sie"]

    var body: some View {
        Section("زمان حال (Präsens)") {
            ForEach(0..<6, id: \.self) { i in
                if !verb.pres[i].isEmpty {
                    line(persons[i], verb.pres[i])
                }
            }
        }
        Section("گذشته ساده (Präteritum)") {
            ForEach(0..<6, id: \.self) { i in
                if !verb.past[i].isEmpty {
                    line(persons[i], verb.past[i])
                }
            }
        }
        if !verb.imp[0].isEmpty {
            Section("امر (Imperativ)") {
                line("du", verb.imp[0])
                line("ihr", verb.imp[1])
                line("Sie", verb.imp[2])
            }
        }
        if !verb.kasus.isEmpty {
            Section("حالت (Kasus)") { Text(verb.kasus).bold() }
        }
        Section("Konjunktiv I") {
            ForEach(0..<6, id: \.self) { i in
                if !verb.k1[i].isEmpty { line(persons[i], verb.k1[i]) }
            }
        }
        Section("Konjunktiv II") {
            ForEach(0..<6, id: \.self) { i in
                if !verb.k2[i].isEmpty { line(persons[i], verb.k2[i]) }
            }
        }
        Section("شکل‌های اصلی") {
            line("Infinitiv", verb.inf)
            line("Präteritum", verb.prat)
            line("Perfekt", verb.perf)
        }
    }

    func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundColor(.secondary)
            Spacer()
            Text(value).bold()
        }
        .environment(\.layoutDirection, .leftToRight)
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
                    button("هنوز نه", "xmark", .orange) { next(false) }
                    button("یاد دارم", "checkmark", brand) { next(true) }
                }
            } else {
                Spacer()
                Image(systemName: "star.circle.fill").font(.system(size: 80)).foregroundColor(.yellow)
                Text("تمام شد!").font(.largeTitle.bold())
                Button("بستن") { dismiss() }.buttonStyle(.borderedProminent)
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
                Text(w.fa).font(.title)
                if let v = w.verb {
                    Text(v.short).font(.subheadline).foregroundColor(brand)
                }
                Divider()
                Text(w.ex).font(.title3)
                Text(w.exfa).foregroundColor(.secondary)
            } else {
                Text("برای دیدن معنی بزنید").foregroundColor(.secondary)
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
                Button(i + 1 == deck.count ? "دیدن نتیجه" : "بعدی") { advance() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(picked == nil)
            } else {
                Spacer()
                Image(systemName: "trophy.fill").font(.system(size: 80)).foregroundColor(.yellow)
                Text("\(score) از \(deck.count) درست").font(.largeTitle.bold())
                Button("بستن") { dismiss() }.buttonStyle(.borderedProminent)
                Spacer()
            }
        }
        .padding()
        .onAppear { prepare() }
    }

    func correct(_ w: Word) -> String {
        if mode == .article { return String(w.de.prefix(3)) }
        return w.fa
    }

    func prepare() {
        guard i < deck.count else { return }
        let w = deck[i]
        picked = nil
        if mode == .article {
            options = ["der", "die", "das"]
        } else {
            let right = correct(w)
            let others = Set(Book.shared.words.filter { $0.lv == w.lv && $0.pos == w.pos }.map { $0.fa }).subtracting([right])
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
                Text("بشنوید و معنی درست را انتخاب کنید").foregroundColor(.secondary)
            } else {
                German(text: noun(w)).font(.title.bold())
            }
            if mode == .article { Text(w.fa).foregroundColor(.secondary) }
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
        var color = Color.gray.opacity(0.15)
        if picked != nil && isRight { color = Color.green.opacity(0.35) }
        if picked == option && !isRight { color = Color.red.opacity(0.35) }
        return Button {
            guard picked == nil else { return }
            picked = option
            if isRight { score += 1 }
            store.answer(w.n, correct: isRight)
        } label: {
            Text(option)
                .font(.headline)
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

struct ProfileView: View {
    @EnvironmentObject var store: Store
    @AppStorage("theme") private var theme = 0
    @AppStorage("slow") private var slow = false
    @State private var confirm = false

    var body: some View {
        let all = Book.shared.words
        let starred = all.filter { store.stars.contains($0.n) }
        let weak = all.filter { store.boxes[String($0.n)] == 0 }
        return NavigationStack {
            List {
                Section { StudentCard() }
                Section("آمار") {
                    stat("یاد گرفته", "checkmark.circle.fill", store.known.count)
                    stat("روز پیاپی", "flame.fill", store.streak)
                    stat("تمرین امروز", "calendar", store.today)
                }
                Section("پیشرفت در سطح‌ها") {
                    ForEach(0..<5, id: \.self) { i in
                        let list = pool(i)
                        let done = list.filter { store.known.contains($0.n) }.count
                        ProgressView(value: Double(done), total: Double(max(list.count, 1))) {
                            Text("\(levels[i]): \(done) از \(list.count)")
                        }
                        .tint(levelColors[i])
                    }
                }
                Section("لیست‌های من") {
                    NavigationLink {
                        WordList(title: "نشانی‌شده‌ها", words: starred)
                    } label: { stat("نشانی‌شده‌ها", "star.fill", starred.count) }
                    NavigationLink {
                        WordList(title: "لغات دشوار", words: weak)
                    } label: { stat("لغات دشوار", "exclamationmark.triangle.fill", weak.count) }
                }
                Section("تنظیمات") {
                    Picker("ظاهر", selection: $theme) {
                        Text("خودکار").tag(0)
                        Text("روشن").tag(1)
                        Text("تاریک").tag(2)
                    }
                    Toggle("تلفظ آهسته", isOn: $slow)
                    Button("پاک کردن پیشرفت", role: .destructive) { confirm = true }
                }
                Section("درباره") {
                    author
                    contact("تماس تلفنی", "+93 76 761 5028", "phone.fill", "tel:+93767615028")
                    contact("واتساپ", "+93 76 761 5028", "message.fill", "https://wa.me/93767615028")
                    contact("ایمیل", "rezawafa91@gmail.com", "envelope.fill", "mailto:rezawafa91@gmail.com")
                }
            }
            .navigationTitle("پروفایل دانش‌آموز")
            .confirmationDialog("همه پیشرفت پاک شود؟", isPresented: $confirm, titleVisibility: .visible) {
                Button("پاک کن", role: .destructive) { store.reset() }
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
            Text("رضا وفا").font(.title2.bold())
            Text("مؤلف واژه‌نامه آلمانی – دری").foregroundColor(.secondary)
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
            tag(word.pos, .gray)
        }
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
        Picker("سطح", selection: $level) {
            if all { Text("همه").tag(-1) }
            ForEach(0..<5, id: \.self) { Text(levels[$0]).tag($0) }
        }
        .pickerStyle(.segmented)
    }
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
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    German(text: word.title).font(.headline).foregroundColor(word.color)
                    if let v = word.verb {
                        German(text: v.short).font(.caption).foregroundColor(brand)
                    }
                    Text(word.fa).foregroundColor(.secondary)
                    Tags(word: word)
                }
                Spacer()
                if store.known.contains(word.n) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(brand)
                }
            }
        }
    }
}

struct DetailView: View {
    @EnvironmentObject var store: Store
    let word: Word

    func degree(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundColor(.secondary)
            Spacer()
            Text(value).bold()
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    var body: some View {
        List {
            Section {
                German(text: word.title).font(.largeTitle.bold()).foregroundColor(word.color)
                Tags(word: word)
                Text(word.fa).font(.title2)
                Button { store.say(word.title) } label: {
                    Label("تلفظ لغت", systemImage: "speaker.wave.2.fill")
                }
            }
            if let v = word.verb {
                VerbSections(verb: v)
            }
            Section("مثال") {
                German(text: word.ex).font(.title3)
                Text(word.exfa)
                Button { store.say(word.ex) } label: {
                    Label("تلفظ جمله", systemImage: "speaker.wave.2")
                }
            }
            if let komp = word.komp, let sup = word.sup {
                Section("درجه‌های صفت") {
                    degree("Positiv", word.de)
                    degree("Komparativ", komp)
                    degree("Superlativ", sup)
                }
            }
            if !word.syn.isEmpty {
                Section("مترادف") { German(text: word.syn) }
            }
            if !word.ant.isEmpty {
                Section("متضاد") { German(text: word.ant) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(canvas.ignoresSafeArea())
        .toolbar {
            Button { store.toggleStar(word.n) } label: {
                Image(systemName: store.stars.contains(word.n) ? "star.fill" : "star")
            }
        }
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
        return list.filter { fold($0.de).contains(q) || fold($0.fa).contains(q) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LevelPicker(level: $level, all: true)
                    Picker("نوع کلمه", selection: $pos) {
                        ForEach(kinds, id: \.self) { Text($0).tag($0) }
                    }
                }
                Section("\(results.count) لغت") {
                    ForEach(results) { WordRow(word: $0) }
                }
            }
            .navigationTitle("جستجو")
            .searchable(text: $query, prompt: "آلمانی یا دری")
            .autocorrectionDisabled()
        }
    }
}

struct Onboarding: View {
    @Binding var seen: Bool
    @State private var page = 0
    let pages = [("hand.wave.fill", "خوش آمدید", "واژه‌نامه آلمانی – دری از A1 تا C1، ساخته رضا وفا."),
                 ("square.grid.2x2.fill", "۵۰۰۰ لغت", "دسته‌بندی‌ها، جستجو، معنی، مثال، تلفظ و صرف فعل‌ها."),
                 ("bolt.fill", "تمرین هوشمند", "فلش‌کارت، کوییز، تمرین شنیداری و مرور فاصله‌دار."),
                 ("graduationcap.fill", "گرامر و پروفایل", "گرامر را گام به گام بیاموزید، امتیاز بگیرید و پیشرفت خود را ببینید.")]
    var body: some View {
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
                Text(page < 3 ? "بعدی" : "شروع").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large).padding()
        }
    }
}

let ranks = [(0, "🌱", "Anfänger"), (100, "📖", "Lernender"), (500, "💪", "Fortgeschritten"), (1500, "🏆", "Experte"), (4000, "🌟", "Meister")]

struct StudentCard: View {
    @EnvironmentObject var store: Store
    @AppStorage("name") private var name = ""
    var body: some View {
        let r = ranks.lastIndex { store.xp >= $0.0 } ?? 0
        let next = r < 4 ? ranks[r + 1].0 : max(store.xp, 1)
        return VStack(spacing: 12) {
            Text(ranks[r].1).font(.system(size: 60)).frame(width: 110, height: 110)
                .background(brand.opacity(0.1)).clipShape(Circle())
            TextField("نام خود را بنویسید", text: $name).font(.title2.bold()).multilineTextAlignment(.center)
            Text("\(ranks[r].2) · \(store.xp) XP").foregroundColor(brand)
            ProgressView(value: Double(min(store.xp, next)), total: Double(next))
            HStack {
                ForEach(0..<5, id: \.self) { i in
                    Text(ranks[i].1).font(.title2).opacity(i <= r ? 1 : 0.3).frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

struct Topic: Identifiable {
    let id: String
    let de: String
    let icon: String
    let color: Color
    let parts: [(String, String)]
}

let topics = [
    Topic(id: "حروف اضافه", de: "Präpositionen", icon: "arrow.left.arrow.right", color: .indigo, parts: [
        ("همیشه Akkusativ", "durch، für، gegen، ohne، um، bis\nDas ist für den Vater."),
        ("همیشه Dativ", "aus، bei، mit، nach، seit، von، zu، gegenüber\nIch fahre mit dem Bus."),
        ("دوگانه (Wechsel)", "an، auf، hinter، in، neben، über، unter، vor، zwischen\nکجا می‌رود؟ (wohin) Akk: Ich gehe in die Schule.\nکجا است؟ (wo) Dat: Ich bin in der Schule."),
        ("Genitiv", "während، wegen، trotz، statt\nwegen des Wetters")]),
    Topic(id: "صرف فعل", de: "Konjugation", icon: "arrow.triangle.branch", color: .blue, parts: [
        ("پسوندهای حال", "ich -e، du -st، er -t، wir -en، ihr -t، sie -en"),
        ("Konjunktiv I", "برای نقل قول غیرمستقیم: Er sagt, er sei krank."),
        ("Konjunktiv II", "آرزو، شرط و خواهش مؤدبانه: Wenn ich Zeit hätte, würde ich kommen.")]),
    Topic(id: "زمان گذشته", de: "Perfekt & Präteritum", icon: "clock.fill", color: .purple, parts: [
        ("Perfekt (بیشتر در گفتار)", "haben/sein + Partizip II\nIch habe gegessen. Ich bin gegangen."),
        ("sein چه وقت؟", "حرکت از جایی به جایی یا تغییر حالت: fahren، aufstehen؛ همچنین sein و bleiben."),
        ("Präteritum (بیشتر در نوشتار)", "Ich ging. Er machte. Ich war، ich hatte در گفتار هم رایج است.")]),
    Topic(id: "ضمایر", de: "Pronomen", icon: "person.fill", color: .teal, parts: [
        ("Nominativ", "ich، du، er، sie، es، wir، ihr، sie/Sie"),
        ("Akkusativ", "mich، dich، ihn، sie، es، uns، euch، sie/Sie"),
        ("Dativ", "mir، dir، ihm، ihr، ihm، uns، euch، ihnen/Ihnen")]),
    Topic(id: "صرف صفت", de: "Adjektivdeklination", icon: "paintpalette.fill", color: .orange, parts: [
        ("بعد از der/die/das", "Nom: der gute، die gute، das gute، die guten\nAkk: den guten، die gute، das gute، die guten\nDat: dem guten، der guten، dem guten، den guten"),
        ("بعد از ein/kein/mein", "Nom: ein guter، eine gute، ein gutes، keine guten\nAkk: einen guten، eine gute، ein gutes، keine guten\nDat: einem guten، einer guten، einem guten، keinen guten"),
        ("بدون حرف تعریف", "Nom: guter، gute، gutes، gute\nAkk: guten، gute، gutes، gute\nDat: gutem، guter، gutem، guten")]),
    Topic(id: "نکات گرامری", de: "Grammatik-Tipps", icon: "lightbulb.fill", color: .yellow, parts: [
        ("جای فعل", "در جمله خبری فعل در جای دوم است: Heute lerne ich Deutsch."),
        ("جمله فرعی", "بعد از weil، dass، wenn فعل در آخر می‌آید."),
        ("حرف تعریف", "-ung، -heit، -keit → die\n-chen، -lein → das")])
]

struct GrammarView: View {
    var body: some View {
        NavigationStack {
            List {
                ForEach(topics) { t in
                    NavigationLink {
                        List {
                            ForEach(t.parts, id: \.0) { p in
                                Section(p.0) { Text(p.1).lineSpacing(6) }
                            }
                        }
                        .navigationTitle(t.id)
                    } label: { label(t.id, t.de, t.icon, t.color) }
                }
                NavigationLink { VerbList(irregular: false) } label: { label("جدول‌های صرف", "Alle Verben", "tablecells", .green) }
                NavigationLink { VerbList(irregular: true) } label: { label("فعل‌های بی‌قاعده", "Unregelmäßige Verben", "list.clipboard.fill", .brown) }
                NavigationLink { Builder() } label: { label("جمله‌ساز", "Satzbauer", "hammer.fill", .pink) }
            }
            .navigationTitle("گرامر")
        }
    }
    func label(_ fa: String, _ de: String, _ icon: String, _ color: Color) -> some View {
        HStack(spacing: 14) {
            IconBadge(name: icon, color: color)
            VStack(alignment: .leading) {
                Text(fa).font(.headline)
                Text(de).font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 6)
    }
}

struct VerbList: View {
    let irregular: Bool
    @State private var query = ""
    var list: [Word] {
        Book.shared.words.filter { w in
            guard let v = w.verb else { return false }
            let first = v.past[2].split(separator: " ").first ?? ""
            if irregular && (first.hasSuffix("te") || first.isEmpty) { return false }
            return query.isEmpty || v.inf.localizedCaseInsensitiveContains(query)
        }
    }
    var body: some View {
        List(list) { WordRow(word: $0) }
            .searchable(text: $query)
            .navigationTitle(irregular ? "فعل‌های بی‌قاعده" : "جدول‌های صرف")
    }
}

struct Builder: View {
    @EnvironmentObject var store: Store
    @AppStorage("level") private var level = 0
    @State private var word: Word?
    @State private var parts: [String] = []
    @State private var picked: [Int] = []

    var body: some View {
        VStack(spacing: 20) {
            LevelPicker(level: $level)
            if let w = word {
                Text(w.exfa).font(.title3)
                Text(picked.map { parts[$0] }.joined(separator: " "))
                    .font(.title2).frame(maxWidth: .infinity, minHeight: 90).modifier(Panel())
                    .environment(\.layoutDirection, .leftToRight)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))]) {
                    ForEach(parts.indices, id: \.self) { i in
                        Button(parts[i]) { picked.append(i) }
                            .buttonStyle(.bordered).disabled(picked.contains(i))
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                if picked.count == parts.count {
                    let right = picked.map { parts[$0] } == w.ex.split(separator: " ").map(String.init)
                    Text(right ? "درست است ✅" : "جمله کتاب: \(w.ex)").foregroundColor(right ? .green : .red)
                }
                HStack {
                    Button("پاک کردن") { picked = [] }
                    Spacer()
                    Button("جمله بعدی") { load() }.buttonStyle(.borderedProminent)
                }
            }
            Spacer()
        }
        .padding()
        .navigationTitle("جمله‌ساز")
        .onAppear { load() }
        .onChange(of: level) { _ in load() }
    }

    func load() {
        picked = []
        word = pool(level).filter { $0.ex.split(separator: " ").count > 2 }.randomElement()
        parts = word?.ex.split(separator: " ").map(String.init).shuffled() ?? []
    }
}
