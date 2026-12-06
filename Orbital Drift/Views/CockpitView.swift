import SpriteKit
import SwiftUI

struct FlightSurface: UIViewRepresentable {
    let scene: GameScene
    func makeUIView(context: Context) -> SKView {
        let v = SKView(frame: .zero)
        v.backgroundColor = .black
        v.presentScene(scene)
        return v
    }
    func updateUIView(_ uiView: SKView, context: Context) {
        if uiView.scene !== scene { uiView.presentScene(scene) }
    }
}

struct CockpitView: View {
    @EnvironmentObject var deck: FlightDeck
    var body: some View {
        if let scene = deck.scene, let e = deck.game {
            let hud = deck.hud
            ZStack {
                FlightSurface(scene: scene).ignoresSafeArea().accessibilityIdentifier("space")
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [Palette.bg.opacity(0.9), Palette.bg.opacity(0)], startPoint: .top,
                        endPoint: .bottom
                    ).frame(height: 150)
                    Spacer()
                    LinearGradient(
                        colors: [Palette.bg.opacity(0), Palette.bg.opacity(0.85)], startPoint: .top,
                        endPoint: .bottom
                    ).frame(height: 135)
                }.ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing: 0) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 7) {
                                Rectangle().fill(Palette.mint).frame(width: 12, height: 2)
                                Tag(modeName(e.config.mode), Palette.mint, 10)
                            }
                            HStack(alignment: .lastTextBaseline, spacing: 5) {
                                Text("\(hud.stats.distance)").font(mono(34, .bold)).monospacedDigit()
                                Tag("m", Palette.muted, 12)
                            }
                        }.allowsHitTesting(false)
                        Spacer()
                        Button {
                            deck.pause()
                        } label: {
                            Image(systemName: "pause.fill").font(.system(size: 15)).frame(width: 46, height: 46)
                                .plate(Palette.panel.opacity(0.9), 9).contentShape(Rectangle())
                        }
                        .accessibilityLabel(tr("Pause")).accessibilityIdentifier("pause")
                    }.padding(.horizontal, 21)
                    HStack(spacing: 12) {
                        HStack(spacing: 5) {
                            Image(systemName: "diamond.fill").foregroundColor(Palette.gold)
                            Text("\(hud.stats.crystals)").monospacedDigit()
                        }
                        Rectangle().fill(Palette.edge).frame(width: 1, height: 12)
                        Text(String(format: tr("%d pts"), hud.stats.score)).monospacedDigit()
                        if hud.stats.combo > 1 { Text("×\(hud.stats.combo)").foregroundColor(Palette.iris) }
                        Spacer()
                        Tag(String(format: tr("Sector %02d"), hud.sector), Palette.dim, 8)
                    }.font(mono(11)).padding(.horizontal, 22).padding(.top, 9).allowsHitTesting(false)
                    if e.isTraining {
                        let first = hud.stats.transfers == 0
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Tag(tr(first ? "Tangent launch" : "Gravity assist"), Palette.iris, 9)
                                Spacer()
                                Tag(first ? "01 / 02" : "02 / 02", Palette.muted, 9)
                            }
                            Text(
                                tr(
                                    first
                                        ? "Your ship leaves along the dotted path. Release when it reaches the next orbit."
                                        : "Aim beside the violet well. Its gravity bends your flight toward the next orbit."
                                )
                            ).font(.system(size: 13)).foregroundColor(Palette.white).fixedSize(
                                horizontal: false, vertical: true)
                        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).plate(
                            Palette.panel.opacity(0.9), 8
                        ).padding(.horizontal, 18).padding(.top, 13).allowsHitTesting(false)
                    }
                    if let m = e.config.mission {
                        HStack(spacing: 9) {
                            Image(systemName: "scope").foregroundColor(Palette.iris)
                            Text(goalText(m.goal, m.target)).font(.system(size: 12, weight: .medium))
                            Spacer()
                            Tag("\(min(m.target,hud.stats.value(m.goal)))/\(m.target)", Palette.iris, 9)
                        }.padding(10).plate(Palette.panel.opacity(0.85), 7).padding(.horizontal, 20).padding(
                            .top, 12
                        ).allowsHitTesting(false)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 11) {
                        HStack {
                            HStack(spacing: 6) {
                                Image(systemName: "fuelpump.fill")
                                Tag(tr("Fuel"), Palette.muted, 8)
                            }.foregroundColor(Palette.muted)
                            GeometryReader { g in
                                HStack(spacing: 3) {
                                    ForEach(0..<16) { i in
                                        Rectangle().fill(
                                            i * 100 < 16 * hud.fuel
                                                ? (hud.fuel <= 25 ? Palette.gold : Palette.mint) : Palette.edge)
                                    }
                                }.frame(width: g.size.width, height: 4)
                            }.frame(height: 4)
                            Text("\(hud.fuel)%").font(mono(10, .semibold)).foregroundColor(Palette.mint).frame(
                                width: 36, alignment: .trailing)
                        }.allowsHitTesting(false)
                        Button {
                            scene.releaseShip()
                        } label: {
                            HStack(spacing: 13) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 7).fill(
                                        (hud.aligned ? Palette.mint : Palette.iris).opacity(0.11))
                                    Image(systemName: hud.orbit ? "scope" : "arrow.up.right").font(
                                        .system(size: 20)
                                    ).foregroundColor(hud.aligned ? Palette.mint : Palette.iris)
                                }.frame(width: 42, height: 42)
                                VStack(alignment: .leading, spacing: 5) {
                                    Tag(
                                        tr(hud.orbit ? "Stable orbit" : "Free flight"),
                                        hud.aligned ? Palette.mint : Palette.iris, 8)
                                    Text(instruction(e, hud)).font(titleFont(15)).fixedSize(
                                        horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                                if hud.orbit {
                                    Image(systemName: "hand.tap").font(.system(size: 17)).foregroundColor(
                                        Palette.muted)
                                }
                            }.padding(12).frame(maxWidth: .infinity, alignment: .leading).plate(
                                Palette.panel.opacity(0.93), 9)
                        }.buttonStyle(FastPress()).accessibilityIdentifier("release").accessibilityValue(
                            hud.aligned ? "aligned" : hud.orbit ? "orbit" : "flight")
                    }.padding(.horizontal, 18).padding(.bottom, 5)
                }
                .allowsHitTesting(deck.page == .game).accessibilityHidden(deck.page == .pause)
                if deck.page == .pause {
                    Color.black.opacity(0.68).ignoresSafeArea()
                    VStack(alignment: .leading, spacing: 19) {
                        HStack {
                            PixelMark(color: Palette.iris).frame(width: 18, height: 17)
                            Tag(modeName(e.config.mode), Palette.iris)
                            Spacer()
                        }
                        Text(tr("Flight paused")).font(titleFont(34))
                        HStack {
                            Tag(tr("Distance"))
                            Spacer()
                            Text("\(e.stats.distance) m").font(mono(14))
                        }
                        Divider().background(Palette.edge)
                        ActionButton(text: tr("Resume flight"), icon: "play.fill") { deck.resume() }
                            .accessibilityIdentifier("resume")
                        Button {
                            deck.quit()
                        } label: {
                            Text(tr("End flight")).font(titleFont(16)).foregroundColor(Palette.muted).frame(
                                maxWidth: .infinity
                            ).frame(height: 38)
                        }.accessibilityIdentifier("endFlight")
                    }.padding(21).plate(Palette.panel, 14).padding(.horizontal, 24)
                }
            }.foregroundColor(Palette.white).buttonStyle(.plain)
        }
    }
    private func instruction(_ e: GameEngine, _ h: HUD) -> String {
        if !h.orbit { return tr(e.isTraining ? "Gravity will catch your ship." : "Coasting on trajectory") }
        if h.aligned { return tr("Aligned · Tap to launch") }
        if e.isTraining {
            if deck.retryCoach { return tr("Try again when the path turns mint.") }
            return tr(h.stats.transfers == 0 ? "Wait for the path to turn mint." : "Line up one more transfer.")
        }
        return tr("Tap to release from orbit")
    }
}

struct ResultView: View {
    @EnvironmentObject var deck: FlightDeck
    var body: some View {
        if let e = deck.game {
            VStack(spacing: 0) {
                HStack {
                    PixelMark().frame(width: 20, height: 20)
                    Tag(tr("Flight report"), Palette.muted)
                    Spacer()
                    Wallet(value: deck.profile.bank)
                }.padding(.horizontal, 21).frame(height: 48)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 15) {
                        ZStack(alignment: .bottomLeading) {
                            PixelArt("sectorHero").scaledToFill().frame(maxWidth: .infinity).frame(height: 161)
                                .clipped()
                            LinearGradient(
                                colors: [.clear, Palette.bg.opacity(0.93)], startPoint: .top, endPoint: .bottom)
                            VStack(alignment: .leading, spacing: 6) {
                                Tag(modeName(e.config.mode), Palette.mint)
                                Text(tr(e.end == .complete ? "Mission complete" : "Flight complete")).font(
                                    titleFont(34)
                                ).tracking(-1)
                            }
                            .padding(15)
                        }.frame(height: 161).clipShape(RoundedRectangle(cornerRadius: 9))
                        HStack {
                            Image(
                                systemName: e.end == .complete
                                    ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right"
                            ).foregroundColor(Palette.iris)
                            Text(tr(e.end?.rawValue ?? "Flight ended")).font(.system(size: 14, weight: .medium))
                            Spacer()
                        }.padding(.vertical, 3)
                        HStack(spacing: 9) {
                            StatBlock(
                                title: tr("Distance"), value: "\(e.stats.distance) m",
                                icon: "location.north.fill")
                            StatBlock(
                                title: tr("Score"), value: "\(e.stats.score)", color: Palette.iris,
                                icon: "flag.checkered")
                        }
                        VStack(spacing: 13) {
                            row("Transfers", "link", "\(e.stats.transfers)", Palette.mint)
                            row("Best combo", "bolt.fill", "×\(e.stats.bestCombo)", Palette.iris)
                            row("Crystals earned", "diamond.fill", "+\(deck.earned)", Palette.gold)
                        }.padding(16).plate()
                        ActionButton(text: tr("Fly again"), icon: "arrow.clockwise") {
                            if e.config.mode == .endless || e.config.mode == .daily {
                                deck.start(e.config.mode)
                            } else {
                                deck.start(e.config)
                            }
                        }.accessibilityIdentifier("again")
                        Button {
                            deck.home()
                        } label: {
                            Text(tr("Return to flight deck")).font(titleFont(16)).frame(maxWidth: .infinity)
                                .frame(height: 45).plate()
                        }.accessibilityIdentifier("returnHome")
                    }.padding(.horizontal, 20).padding(.top, 7).padding(.bottom, 15)
                }
            }.foregroundColor(Palette.white)
        }
    }
    private func row(_ key: String, _ icon: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).frame(width: 18).foregroundColor(color)
            Text(tr(key)).font(.system(size: 14)).foregroundColor(Palette.muted)
            Spacer()
            Text(verbatim: value).font(mono(15, .bold))
        }
    }
}
