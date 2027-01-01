import SwiftUI

@main
struct CalcApp: App {
    var body: some Scene { WindowGroup { CalcView() } }
}

struct CalcView: View {
    @State private var cur = "0"
    @State private var prev: Double? = nil
    @State private var op: String? = nil
    @State private var fresh = false

    let rows = [["C","±","%","÷"], ["7","8","9","×"], ["4","5","6","−"],
                ["1","2","3","+"], ["0",".","⌫","="]]

    var body: some View {
        VStack(spacing: 10) {
            Spacer()
            Text(cur)
                .font(.system(size: 64, weight: .light))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .frame(maxWidth: .infinity, alignment: .trailing)
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        Button { press(key) } label: {
                            Text(key)
                                .font(.title)
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .background("÷×−+=".contains(key) ? Color.teal : Color.gray.opacity(0.25))
                                .foregroundColor(.primary)
                                .cornerRadius(22)
                        }
                    }
                }
            }
        }
        .padding()
        .environment(\.layoutDirection, .leftToRight)
    }

    func format(_ n: Double) -> String {
        n.isFinite ? String(format: "%.12g", n) : "Error"
    }

    func calc(_ a: Double, _ o: String, _ b: Double) -> Double {
        switch o {
        case "+": return a + b
        case "−": return a - b
        case "×": return a * b
        default: return b == 0 ? .nan : a / b
        }
    }

    func press(_ k: String) {
        if cur == "Error" && k != "C" { press("C") }
        let value = Double(cur) ?? 0
        switch k {
        case "0"..."9":
            if fresh || cur == "0" { cur = k } else if cur.count < 15 { cur += k }
            fresh = false
        case ".":
            if fresh { cur = "0."; fresh = false } else if !cur.contains(".") { cur += "." }
        case "C":
            cur = "0"; prev = nil; op = nil; fresh = false
        case "⌫":
            if !fresh {
                cur.removeLast()
                if cur.isEmpty || cur == "-" { cur = "0" }
            }
        case "±":
            if cur != "0" { cur = cur.hasPrefix("-") ? String(cur.dropFirst()) : "-" + cur }
            fresh = false
        case "%":
            var v = value / 100
            if let p = prev, op == "+" || op == "−" { v *= p }
            cur = format(v); fresh = false
        case "=":
            if let p = prev, let o = op {
                cur = format(calc(p, o, value)); prev = nil; op = nil; fresh = true
            }
        default:
            if let p = prev, let o = op, !fresh { cur = format(calc(p, o, value)) }
            prev = Double(cur); op = k; fresh = true
        }
    }
}
