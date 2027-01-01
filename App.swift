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
            .navigationTitle("Einfach Deutsch")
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
                Section("دستاوردها") { Achievements() }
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
            if let k = word.verb?.kasus ?? word.kasus, !k.isEmpty {
                tag(short(k), .teal)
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
                Section("توضیح") { Text(intro).lineSpacing(6) }
            }
            Section("مثال‌ها") {
                ForEach(pairs(text), id: \.self) { p in SayRow(de: p[0], fa: p[1], color: color) }
            }
        }
        .navigationTitle(title)
    }
}

let akkText = """
durch – Wir gehen durch den Park.|از میان پارک می‌رویم.
für – Das Geschenk ist für meinen Vater.|تحفه برای پدرم است.
gegen – Er ist gegen den Plan.|او مخالف پلان است.
ohne – Ich trinke Tee ohne Zucker.|چای بدون بوره می‌نوشم.
um – Wir sitzen um den Tisch.|دور میز می‌نشینیم.
bis – Ich bleibe bis nächsten Montag.|تا دوشنبه آینده می‌مانم.
entlang – Wir gehen den Fluss entlang.|در امتداد دریا می‌رویم.
für – Ich kaufe Obst für die Kinder.|برای اطفال میوه می‌خرم.
"""
let datText = """
aus – Er kommt aus der Schule.|او از مکتب می‌آید.
bei – Ich wohne bei meinen Eltern.|نزد والدینم زندگی می‌کنم.
mit – Ich fahre mit dem Bus.|با بس می‌روم.
nach – Nach dem Essen lerne ich.|بعد از غذا درس می‌خوانم.
seit – Ich lerne seit einem Jahr Deutsch.|یک سال است آلمانی یاد می‌گیرم.
von – Das ist ein Brief von meinem Freund.|این نامه از دوستم است.
zu – Ich gehe zum Arzt.|نزد داکتر می‌روم.
gegenüber – Die Bank ist gegenüber dem Bahnhof.|بانک روبروی ستیشن است.
"""
let wechselText = """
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

struct PrepView: View {
    var body: some View {
        List {
            Section("آنچه خواهید آموخت") {
                Text("حرف اضافه حالتِ اسمِ بعد از خود را تعیین می‌کند. بعضی همیشه Akkusativ، بعضی همیشه Dativ می‌خواهند. گروه دوگانه: برای حرکت به سوی جایی (Wohin?) Akkusativ و برای ماندن در جایی (Wo?) Dativ.").lineSpacing(6)
            }
            link("حروف اضافه Akkusativ", "durch، für، gegen، ohne، um، bis، entlang (بعد از اسم)", akkText, .orange)
            link("حروف اضافه Dativ", "aus، bei، mit، nach، seit، von، zu، gegenüber", datText, .purple)
            link("Wechselpräpositionen", "an، auf، hinter، in، neben، über، unter، vor، zwischen", wechselText, .indigo)
            NavigationLink { PrepQuiz() } label: {
                Label("آزمون حروف اضافه", systemImage: "questionmark.circle.fill").foregroundColor(.green)
            }
        }
        .navigationTitle("حروف اضافه")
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
    @State private var items = pairs(quizText).shuffled()
    @State private var i = 0
    @State private var score = 0
    @State private var options: [String] = []
    @State private var picked: String?
    var body: some View {
        VStack(spacing: 16) {
            if i < items.count {
                Text("\(i + 1) / \(items.count)").foregroundColor(.secondary)
                German(text: items[i][0]).font(.title2.bold()).modifier(Panel())
                ForEach(options, id: \.self) { o in
                    Button {
                        if picked == nil { picked = o; if o == items[i][1] { score += 1 } }
                    } label: {
                        Text(o).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(picked == nil ? brand : o == items[i][1] ? .green : o == picked ? .red : .gray)
                }
                Button("بعدی") { i += 1; load() }.disabled(picked == nil)
            } else {
                Text("\(score) از \(items.count) درست").font(.largeTitle.bold())
                Button("دوباره") { items.shuffle(); i = 0; score = 0; load() }
            }
            Spacer()
        }
        .padding()
        .navigationTitle("آزمون")
        .onAppear { load() }
    }
    func load() {
        picked = nil
        if i < items.count { options = Array(items[i][1...3]).shuffled() }
    }
}

struct PronounView: View {
    @State private var tab = 0
    var body: some View {
        List {
            Picker("", selection: $tab) {
                Text("جدول‌ها").tag(0)
                Text("جملات").tag(1)
            }
            .pickerStyle(.segmented)
            if tab == 0 {
                table("Nominativ (فاعل: کی؟)", "ich|من\ndu|تو (غیررسمی)\ner|او (مرد)\nsie|او (زن)\nes|آن\nwir|ما\nihr|شما (جمع)\nsie|آن‌ها\nSie|شما (رسمی)", .teal)
                table("Akkusativ (مفعول مستقیم: کی را؟)", "mich|من را\ndich|تو را\nihn|او را (مرد)\nsie|او را (زن)\nes|آن را\nuns|ما را\neuch|شما را\nsie|آن‌ها را\nSie|شما را", .orange)
                table("Dativ (به کی؟)", "mir|به من\ndir|به تو\nihm|به او (مرد)\nihr|به او (زن)\nihm|به آن\nuns|به ما\neuch|به شما\nihnen|به آن‌ها\nIhnen|به شما", .purple)
                table("ملکیت", "mein|از من\ndein|از تو\nsein|از او (مرد)\nihr|از او (زن)\nunser|از ما\neuer|از شما\nihr|از آن‌ها", .blue)
            } else {
                table("مثال‌ها", "Ich sehe dich.|من تو را می‌بینم.\nEr hilft mir.|او به من کمک می‌کند.\nWir besuchen ihn.|ما به دیدن او می‌رویم.\nSie gibt ihm das Buch.|او کتاب را به او می‌دهد.\nKönnen Sie uns helfen?|می‌توانید به ما کمک کنید؟\nDas gehört ihnen.|این از آن‌ها است.", .teal)
            }
        }
        .navigationTitle("ضمایر")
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
    let genders = ["مذکر", "مؤنث", "خنثی", "جمع"]
    let tips = ["فاعل جمله: Der gute Mann kommt.", "مفعول مستقیم؛ فقط مذکر تغییر می‌کند: Ich sehe den guten Mann.",
                "تقریباً همیشه -en با حرف تعریف: mit dem guten Mann", "ملکیت: das Auto des guten Mannes"]
    var body: some View {
        List {
            Section("توضیح") {
                Text("صفتی که پیش از اسم بیاید پسوند می‌گیرد. پسوند به جنس، حالت و نوع حرف تعریف بستگی دارد. بعد از sein پسوند ندارد: Der Mann ist gut.").lineSpacing(6)
            }
            Picker("", selection: $kase) {
                ForEach(0..<4, id: \.self) { Text(names[$0]).tag($0) }
            }
            .pickerStyle(.segmented)
            Section(names[kase]) {
                line(["جنس", "der/die", "ein/kein", "بدون"])
                ForEach(0..<4, id: \.self) { g in
                    line([genders[g]] + tables[kase][g].split(separator: " ").map { "-\($0)" })
                }
                Text(tips[kase]).font(.footnote).foregroundColor(.orange)
            }
            Section("صفت‌های پرکاربرد") {
                ForEach(pairs("gut|خوب\nschlecht|بد\ngroß|بزرگ\nklein|کوچک\nalt|کهنه / پیر\nneu|نو\njung|جوان\nschön|زیبا\nschnell|سریع"), id: \.self) { p in
                    SayRow(de: p[0], fa: p[1], color: .orange)
                }
            }
        }
        .navigationTitle("صرف صفت")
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

let tipList: [Tip] = pairs("""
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
""").map { Tip(level: $0[0], title: $0[1], body: $0[2], example: $0[3]) }

struct TipsView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        return List {
            Section("نکته روز") { card(tipList[day % tipList.count]) }
                .listRowBackground(Color.yellow.opacity(0.18))
            ForEach(tipList, id: \.self) { t in
                Section(t.level) { card(t) }
            }
        }
        .navigationTitle("نکات گرامری")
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
            Section("\(items.count) فعل") {
                ForEach(items) { w in
                    NavigationLink { DetailView(word: w) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            German(text: w.title.uppercased()).font(.title3.bold())
                            Text(w.fa).foregroundColor(.secondary)
                            German(text: "ich: \(w.verb?.pres[0] ?? "")  |  \(w.verb?.perf ?? "")").font(.footnote).foregroundColor(brand)
                            Tags(word: w)
                        }
                    }
                }
            }
        }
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
    @State private var checked = false
    @State private var score = 0
    @State private var count = 1

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                LevelPicker(level: $level)
                HStack {
                    Text("امتیاز: \(score)").bold()
                    Spacer()
                    Text("جمله \(count)").foregroundColor(.secondary)
                }
                if let w = word { game(w) }
            }
            .padding()
        }
        .navigationTitle("جمله‌ساز")
        .onAppear { if word == nil { load() } }
        .onChange(of: level) { _ in load() }
    }

    @ViewBuilder func game(_ w: Word) -> some View {
        let right = picked.map { parts[$0] } == w.ex.split(separator: " ").map(String.init)
        VStack(alignment: .leading, spacing: 8) {
            Text("به آلمانی ترجمه کنید:").foregroundColor(.secondary)
            Text(w.exfa).font(.title2.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(Panel())
        Text(picked.isEmpty ? "روی کلمات زیر بزنید" : picked.map { parts[$0] }.joined(separator: " "))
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
            Text(right ? "درست است ✅" : "جواب: \(w.ex)").foregroundColor(right ? .green : .red)
        }
        HStack {
            Button("راهنمایی") { hint(w) }
            Button("پاک") { picked = []; checked = false }
            Button("رد کردن") { count += 1; load() }
            Spacer()
            Button(checked ? "بعدی" : "بررسی") {
                if checked { count += 1; load() } else { checked = true; if right { score += 1 } }
            }
            .buttonStyle(.borderedProminent)
            .disabled(picked.count < parts.count)
        }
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

let idiomText = """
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

let countryText = """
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

struct CountryView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List(pairs(countryText), id: \.self) { c in
            SayRow(de: "\(c[0]) – \(c[2])", fa: c[1], color: .green)
        }
        .navigationTitle("کشورها و پایتخت‌ها")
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
                Picker("درجه", selection: $mode) {
                    Text("آسان").tag(0); Text("متوسط").tag(1); Text("سخت").tag(2)
                }
                .pickerStyle(.segmented)
                HStack {
                    Text("سؤال \(round) از \(total)")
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
                    Text(picked == answer ? "آفرین! درست است ✅" : "درست: \(answer)").font(.headline)
                    Button { store.say(answer) } label: { Label("تلفظ", systemImage: "speaker.wave.2.fill") }
                    if round == total { Text("نتیجه: \(score) از \(total)").font(.title3.bold()) }
                    Button(round == total ? "بازی دوباره" : "سؤال بعدی") { next() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                }
            }
            .padding()
        }
        .background(canvas.ignoresSafeArea())
        .navigationTitle("بازی ساعت")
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
                Section("گرامر را گام به گام بیاموزید") {
                    NavigationLink { PrepView().lesson(prepLesson) } label: { label("حروف اضافه", "Präpositionen", "arrow.left.arrow.right", .indigo) }
                    NavigationLink { VerbList(irregular: false).lesson(konjLesson) } label: { label("صرف فعل‌ها", "Konjugation", "arrow.triangle.branch", .blue) }
                    NavigationLink {
                        LessonView(title: "زمان گذشته", text: pastLesson)
                    } label: { label("زمان گذشته", "Perfekt & Präteritum", "clock.fill", .purple) }
                    NavigationLink { PronounView().lesson(pronLesson) } label: { label("ضمایر", "Pronomen", "person.fill", .teal) }
                    NavigationLink { AdjView().lesson(adjLesson) } label: { label("صفت‌ها", "Adjektivdeklination", "paintpalette.fill", .orange) }
                    NavigationLink { Builder().lesson(satzLesson) } label: { label("جمله‌ساز", "Satzbauer", "hammer.fill", .pink) }
                    NavigationLink { TipsView().lesson(tipLesson) } label: { label("نکات گرامری", "Grammatik-Tipps", "lightbulb.fill", .yellow) }
                    NavigationLink { VerbList(irregular: true).lesson(irrLesson) } label: { label("فعل‌های بی‌قاعده", "Unregelmäßige Verben", "list.clipboard.fill", .brown) }
                }
                Section("بخش‌های ویژه") {
                    NavigationLink { SayList(title: "اصطلاحات روزمره", intro: "", text: idiomText, color: .orange) } label: { label("اصطلاحات روزمره", "Redewendungen", "bubble.left.and.bubble.right.fill", .orange) }
                    NavigationLink { ClockGame() } label: { label("بازی ساعت", "Die Uhr", "clock.fill", .indigo) }
                    NavigationLink { CountryView() } label: { label("کشورها و پایتخت‌ها", "Länder und Hauptstädte", "globe", .green) }
                }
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

struct Achievements: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let items: [(String, String, String, Bool)] = [
            ("اولین کلمه", "اولین لغت را یاد بگیرید", "book.fill", store.known.count >= 1),
            ("استاد کلمات", "۵۰ لغت یاد بگیرید", "graduationcap.fill", store.known.count >= 50),
            ("ثابت‌قدم", "۳ روز پیاپی", "flame.fill", store.streak >= 3),
            ("متعهد", "۷ روز پیاپی", "star.fill", store.streak >= 7),
            ("ستاره نو", "۱۰۰ XP", "trophy.fill", store.xp >= 100),
            ("موفق", "۵۰۰ XP", "medal.fill", store.xp >= 500)
        ]
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ForEach(items, id: \.0) { item in
                VStack(spacing: 6) {
                    Image(systemName: item.2).font(.title2)
                        .foregroundColor(.white)
                        .frame(width: 52, height: 52)
                        .background(item.3 ? Color.orange : Color.gray.opacity(0.4))
                        .clipShape(Circle())
                    Text(item.0).font(.caption.bold())
                    Text(item.1).font(.caption2).foregroundColor(.secondary)
                }
                .multilineTextAlignment(.center)
                .opacity(item.3 ? 1 : 0.6)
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
            NavigationLink("شرح کامل") { LessonView(title: "شرح کامل", text: text) }
        }
    }
}

let prepLesson = """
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

let konjLesson = """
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

let pastLesson = """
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

let pronLesson = """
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

let adjLesson = """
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

let satzLesson = """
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

let tipLesson = """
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

let irrLesson = """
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
