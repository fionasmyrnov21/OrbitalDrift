import SwiftUI

extension Color {
    init(hex: Int) {
        self.init(
            red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
            blue: Double(hex & 255) / 255)
    }
}
enum Palette {
    static let bg = Color(hex: 0x090d19), panel = Color(hex: 0x121827), raised = Color(hex: 0x192132)
    static let edge = Color(hex: 0x293044), muted = Color(hex: 0xa2abc1), dim = Color(hex: 0x717e97)
    static let white = Color(hex: 0xf0f1f3), mint = Color(hex: 0x86efd2), iris = Color(hex: 0xc5a5ef),
        gold = Color(hex: 0xf2bd84)
}
func titleFont(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
    .system(size: size, weight: weight, design: .monospaced)
}

struct Tag: View {
    var text: String
    var color: Color = Palette.muted
    var size: CGFloat = 10
    init(_ text: String, _ color: Color = Palette.muted, _ size: CGFloat = 10) {
        self.text = text
        self.color = color
        self.size = size
    }
    var body: some View {
        Text(verbatim: text.uppercased()).font(mono(size, .semibold)).tracking(1.35).foregroundColor(color)
    }
}
struct PixelArt: View {
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View { Image(name).interpolation(.none).resizable().accessibilityHidden(true) }
}
struct Plate: ViewModifier {
    var fill: Color
    var radius: CGFloat
    func body(content: Content) -> some View {
        content.background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(
                    Palette.edge, lineWidth: 1))
    }
}
extension View {
    func plate(_ fill: Color = Palette.panel, _ radius: CGFloat = 10) -> some View {
        modifier(Plate(fill: fill, radius: radius))
    }
}
struct FastPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.78 : 1).scaleEffect(
            configuration.isPressed ? 0.984 : 1)
    }
}
struct PixelMark: View {
    var color = Palette.mint
    var body: some View {
        Canvas { ctx, size in
            let rows = ["00011000", "00111100", "01100110", "11000011", "01100110", "00111100", "00011000"]
            let k = min(size.width / 8, size.height / 7)
            for (y, r) in rows.enumerated() {
                for (x, c) in r.enumerated() where c == "1" {
                    ctx.fill(
                        Path(CGRect(x: CGFloat(x) * k, y: CGFloat(y) * k, width: k, height: k)),
                        with: .color(color))
                }
            }
        }.accessibilityHidden(true)
    }
}
struct Wallet: View {
    let value: Int
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "diamond.fill").font(.system(size: 10))
            Text(verbatim: "\(value)").font(mono(13, .bold))
        }.foregroundColor(Palette.gold).padding(.horizontal, 11).frame(height: 29).background(
            Capsule().fill(Palette.gold.opacity(0.08))
        ).overlay(Capsule().strokeBorder(Palette.gold.opacity(0.25))).accessibilityLabel(
            tr("Crystals") + " \(value)")
    }
}
struct TopBar: View {
    @EnvironmentObject var deck: FlightDeck
    var back: Page? = .home
    var name: String
    var body: some View {
        HStack(spacing: 11) {
            if let back {
                Button {
                    deck.navigate(back)
                } label: {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).frame(
                        width: 36, height: 36
                    ).plate(Palette.panel, 9)
                }
                .accessibilityLabel(tr("Back")).accessibilityIdentifier("back")
            } else {
                PixelMark().frame(width: 21, height: 20)
            }
            Tag(name, back == nil ? Palette.white : Palette.muted, 10)
            Spacer()
            Wallet(value: deck.profile.bank)
        }.foregroundColor(Palette.white).padding(.horizontal, 22).frame(height: 46)
    }
}
struct ActionButton: View {
    let text: String
    var icon: String = "arrow.up.right"
    var color: Color = Palette.mint
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: icon).font(.system(size: 18, weight: .bold))
                Text(verbatim: text).font(titleFont(20))
                Spacer()
                Image(systemName: "arrow.right").font(.system(size: 17, weight: .bold))
            }.padding(.horizontal, 20).frame(minHeight: 56).foregroundColor(Palette.bg).background(
                RoundedRectangle(cornerRadius: 9).fill(color))
        }
        .buttonStyle(FastPress())
    }
}
struct ScreenHeading: View {
    var title: String
    var detail: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(verbatim: title).font(titleFont(39)).tracking(-1.6).foregroundColor(Palette.white)
            if let detail { Text(verbatim: detail).font(.system(size: 14)).foregroundColor(Palette.muted) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct Wordmark: View {
    let letters: String
    let color: Color
    private static let glyphs: [Character: [String]] = [
        "O": ["01110", "11011", "11011", "11011", "11011", "11011", "01110"],
        "R": ["11110", "11011", "11011", "11110", "11100", "11010", "11011"],
        "B": ["11110", "11011", "11011", "11110", "11011", "11011", "11110"],
        "I": ["111", "111", "111", "111", "111", "111", "111"],
        "T": ["11111", "11111", "01110", "01110", "01110", "01110", "01110"],
        "A": ["01110", "11011", "11011", "11111", "11011", "11011", "11011"],
        "L": ["11000", "11000", "11000", "11000", "11000", "11111", "11111"],
        "D": ["11110", "11011", "11011", "11011", "11011", "11011", "11110"],
        "F": ["11111", "11111", "11000", "11110", "11000", "11000", "11000"],
    ]
    var body: some View {
        Canvas { ctx, size in
            let chars = letters.compactMap { Self.glyphs[$0] }
            let columns = chars.reduce(0) { $0 + $1[0].count + 1 } - 1
            let w = (size.width - 9) / CGFloat(columns)
            let h = size.height / 7
            var offset: CGFloat = 0
            for g in chars {
                for (y, row) in g.enumerated() {
                    for (x, c) in row.enumerated() where c == "1" {
                        let xx = offset + CGFloat(x) * w + CGFloat(6 - y) * 1.17
                        let yy = CGFloat(y) * h
                        var p = Path()
                        p.move(to: CGPoint(x: xx + 1.17, y: yy))
                        p.addLine(to: CGPoint(x: xx + w + 1.17, y: yy))
                        p.addLine(to: CGPoint(x: xx + w + 0.12, y: yy + h + 0.15))
                        p.addLine(to: CGPoint(x: xx, y: yy + h + 0.15))
                        p.closeSubpath()
                        ctx.fill(p, with: .color(color))
                    }
                }
                offset += CGFloat(g[0].count + 1) * w
            }
        }.accessibilityHidden(true)
    }
}
struct Brackets: View {
    var color: Color
    var body: some View {
        Canvas { ctx, s in
            for x in [CGFloat(0), s.width] {
                for y in [CGFloat(0), s.height] {
                    let dx: CGFloat = x == 0 ? 1 : -1
                    let dy: CGFloat = y == 0 ? 1 : -1
                    var p = Path()
                    p.move(to: CGPoint(x: x + dx * 9, y: y + dy))
                    p.addLine(to: CGPoint(x: x + dx, y: y + dy))
                    p.addLine(to: CGPoint(x: x + dx, y: y + dy * 9))
                    ctx.stroke(p, with: .color(color), lineWidth: 1)
                }
            }
        }.allowsHitTesting(false)
    }
}

struct LaunchSequence: View {
    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            VStack(spacing: 16) {
                PixelArt("ship0").scaledToFit().frame(width: 84, height: 64)
                    .offset(x: arrived ? 0 : -64).opacity(arrived ? 1 : 0)
                Tag("Orbital Drift", Palette.mint, 13)
            }
        }.onAppear { withAnimation(.easeOut(duration: reduceMotion ? 0 : 0.55)) { arrived = true } }
    }
}
