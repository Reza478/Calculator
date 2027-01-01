import SwiftUI
import AVFoundation

struct Word: Codable, Identifiable, Hashable {
    let n: Int
    let c: Int
    let de: String
    let ex: String
    let fa: String
    let exfa: String
    let op: String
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
    var groups: [String] {
        var out: [String] = []
        for c in categories where !out.contains(c.group) { out.append(c.group) }
        return out
    }
}

final class Store: ObservableObject {
    @Published var known: Set<Int> { didSet { save(known, "known") } }
    @Published var stars: Set<Int> { didSet { save(stars, "stars") } }
    private let voice = AVSpeechSynthesizer()

    init() {
        known = Set(UserDefaults.standard.array(forKey: "known") as? [Int] ?? [])
        stars = Set(UserDefaults.standard.array(forKey: "stars") as? [Int] ?? [])
        try? AVAudioSession.sharedInstance().setCategory(.playback)
    }
    private func save(_ set: Set<Int>, _ key: String) {
        UserDefaults.standard.set(Array(set), forKey: key)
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
        speech.rate = 0.42
        voice.speak(speech)
    }
}

let brand = Color(red: 0.07, green: 0.36, blue: 0.42)

@main
struct WortApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView().tabItem { Label("دسته‌ها", systemImage: "square.grid.2x2") }
                SearchView().tabItem { Label("جستجو", systemImage: "magnifyingglass") }
                ReviewView().tabItem { Label("مرور من", systemImage: "star") }
            }
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .tint(brand)
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    let book = Book.shared

    var body: some View {
        NavigationStack {
            List {
                Section { header }
                ForEach(book.groups, id: \.self) { group in
                    Section(group) {
                        ForEach(indices(group), id: \.self) { i in row(i) }
                    }
                }
            }
            .navigationTitle("واژه‌نامه A1")
        }
    }

    var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(store.known.count) از \(book.words.count) لغت یاد گرفته شده")
                .font(.headline)
            ProgressView(value: Double(store.known.count), total: Double(max(book.words.count, 1)))
                .tint(.white)
            Text("رضا وفا").font(.footnote).opacity(0.8)
        }
        .foregroundColor(.white)
        .padding(.vertical, 8)
        .listRowBackground(brand)
    }

    func indices(_ group: String) -> [Int] {
        book.categories.indices.filter { book.categories[$0].group == group }
    }

    func row(_ i: Int) -> some View {
        let words = book.words.filter { $0.c == i }
        let done = words.filter { store.known.contains($0.n) }.count
        return NavigationLink {
            WordList(title: book.categories[i].fa, words: words)
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    Text(book.categories[i].fa)
                    Text(book.categories[i].de).font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Text("\(done)/\(words.count)").font(.caption).foregroundColor(.secondary)
            }
        }
    }
}

struct WordList: View {
    let title: String
    let words: [Word]
    @State private var cards = false

    var body: some View {
        List(words) { WordRow(word: $0) }
            .navigationTitle(title)
            .toolbar {
                Button { cards = true } label: {
                    Label("فلش‌کارت", systemImage: "rectangle.on.rectangle.angled")
                }
                .disabled(words.isEmpty)
            }
            .sheet(isPresented: $cards) {
                CardsView(deck: words.shuffled())
                    .environment(\.layoutDirection, .rightToLeft)
            }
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
                    German(text: word.de).font(.headline).foregroundColor(word.color)
                    Text(word.fa).foregroundColor(.secondary)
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

    var body: some View {
        List {
            Section {
                German(text: word.de).font(.largeTitle.bold()).foregroundColor(word.color)
                Text(word.fa).font(.title2)
                Button { store.say(word.de) } label: {
                    Label("تلفظ لغت", systemImage: "speaker.wave.2.fill")
                }
            }
            Section("مثال") {
                German(text: word.ex).font(.title3)
                Text(word.exfa)
                Button { store.say(word.ex) } label: {
                    Label("تلفظ جمله", systemImage: "speaker.wave.2")
                }
            }
            if !word.op.isEmpty {
                Section("متضاد") { German(text: word.op) }
            }
        }
        .toolbar {
            Button { store.toggleStar(word.n) } label: {
                Image(systemName: store.stars.contains(word.n) ? "star.fill" : "star")
            }
        }
    }
}

struct CardsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let deck: [Word]
    @State private var i = 0
    @State private var flipped = false

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Button("بستن") { dismiss() }
                Spacer()
                Text("\(min(i + 1, deck.count)) / \(deck.count)").foregroundColor(.secondary)
            }
            if i < deck.count {
                card(deck[i])
                HStack(spacing: 12) {
                    answer("هنوز نه", .orange) { store.known.remove(deck[i].n) }
                    answer("یاد دارم", brand) { store.known.insert(deck[i].n) }
                }
            } else {
                Spacer()
                Text("تمام شد!").font(.largeTitle.bold())
                Button("دوباره") { i = 0; flipped = false }
                    .buttonStyle(.borderedProminent)
                Spacer()
            }
        }
        .padding()
    }

    func card(_ w: Word) -> some View {
        VStack(spacing: 18) {
            German(text: w.de)
                .font(.largeTitle.bold())
                .foregroundColor(w.color)
            if flipped {
                Text(w.fa).font(.title)
                Divider()
                German(text: w.ex).font(.title3)
                Text(w.exfa).foregroundColor(.secondary)
            } else {
                Text("برای دیدن معنی بزنید").foregroundColor(.secondary)
            }
            Button { store.say(w.de) } label: {
                Image(systemName: "speaker.wave.2.fill").font(.title2)
            }
        }
        .multilineTextAlignment(.center)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gray.opacity(0.12))
        .cornerRadius(28)
        .onTapGesture { withAnimation { flipped.toggle() } }
    }

    func answer(_ title: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button {
            action()
            flipped = false
            i += 1
        } label: {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(color)
                .foregroundColor(.white)
                .cornerRadius(16)
        }
    }
}

struct SearchView: View {
    @State private var query = ""

    func fold(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{200c}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "ي", with: "ی")
            .replacingOccurrences(of: "ك", with: "ک")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    var results: [Word] {
        let q = fold(query)
        if q.isEmpty { return Book.shared.words }
        return Book.shared.words.filter { fold($0.de).contains(q) || fold($0.fa).contains(q) }
    }

    var body: some View {
        NavigationStack {
            List(results) { WordRow(word: $0) }
                .navigationTitle("جستجو")
                .searchable(text: $query, prompt: "آلمانی یا دری")
                .autocorrectionDisabled()
        }
    }
}

struct ReviewView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let starred = Book.shared.words.filter { store.stars.contains($0.n) }
        let unknown = Book.shared.words.filter { !store.known.contains($0.n) }
        return NavigationStack {
            List {
                NavigationLink("نشانی‌شده‌ها (\(starred.count))") {
                    WordList(title: "نشانی‌شده‌ها", words: starred)
                }
                NavigationLink("۲۰ لغت تصادفی برای امروز") {
                    Daily(words: Array(unknown.shuffled().prefix(20)))
                }
            }
            .navigationTitle("مرور من")
        }
    }
}

struct Daily: View {
    @State var words: [Word]
    var body: some View { WordList(title: "تمرین امروز", words: words) }
}
