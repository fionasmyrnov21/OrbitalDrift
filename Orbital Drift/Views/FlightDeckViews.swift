import SwiftUI

struct HeroPoster: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var entered = false
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment: .topLeading) {
                PixelArt("sectorHero").scaledToFill().frame(width: w, height: h).clipped()
                TimelineView(.animation(minimumInterval: 0.15, paused: reduceMotion)) { time in
                    Canvas { ctx, s in
                        let t = time.date.timeIntervalSinceReferenceDate
                        for i in 0..<13 {
                            let x = CGFloat((i * 73 + 37) % 307) / 320 * s.width
                            let y = CGFloat((i * 41 + 8) % 178) / 270 * s.height
                            let a = max(0, sin(t * 1.1 + Double(i) * 2.3))
                            ctx.fill(
                                Path(CGRect(x: x, y: y, width: 1.6, height: 1.6)),
                                with: .color(.white.opacity(a * 0.8)))
                            if a > 0.94 {
                                ctx.fill(
                                    Path(CGRect(x: x - 1.6, y: y + 0.5, width: 4.8, height: 0.6)),
                                    with: .color(Palette.mint.opacity(a)))
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 6) {
                        Rectangle().fill(Palette.mint).frame(width: 15, height: 2)
                        Tag(tr("Gravity arcade"), Palette.mint, 8)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Wordmark(letters: "ORBITAL", color: Palette.white).frame(
                            width: w * 0.60, height: w * 0.087)
                        Wordmark(letters: "DRIFT", color: Palette.mint).frame(
                            width: w * 0.435, height: w * 0.087)
                    }.accessibilityElement(children: .ignore).accessibilityLabel("Orbital Drift")
                }.padding(.leading, 19).padding(.top, 22).offset(y: entered ? 0 : 6).opacity(entered ? 1 : 0)
                VStack {
                    Spacer()
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "scope").font(.system(size: 10))
                            Tag(tr("Lyra sector"), Palette.white, 8)
                        }
                        .foregroundColor(Palette.mint).padding(.vertical, 6).padding(.horizontal, 8).background(
                            Color(hex: 0x101324).opacity(0.82))
                        Spacer()
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(0..<4) { n in
                                Rectangle().fill(Palette.mint.opacity(0.9)).frame(
                                    width: 2, height: CGFloat(3 + n * 2))
                            }
                        }
                    }.padding(12)
                }
            }.frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 7)).overlay(
                RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.edge))
        }.onAppear { withAnimation(.easeOut(duration: reduceMotion ? 0 : 0.6)) { entered = true } }
    }
}
struct HomeView: View {
    @EnvironmentObject var deck: FlightDeck
    @AppStorage("sound") var sound = true
    @State private var policyPresented = false
    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    TopBar(back: nil, name: "Orbital Drift")
                    HeroPoster().frame(height: min(geo.size.width * 0.94, max(245, geo.size.height * 0.475)))
                        .padding(.horizontal, 16).padding(.top, 7)
                    VStack(spacing: 12) {
                        HStack(alignment: .lastTextBaseline) {
                            Text(tr("Flight deck")).font(titleFont(26)).tracking(-0.9)
                            Spacer()
                            Image(systemName: "flag.checkered").font(.system(size: 10)).foregroundColor(
                                Palette.dim)
                            Tag(tr("Best") + "  " + String(deck.profile.bestDistance) + " M", Palette.muted, 9)
                        }.padding(.bottom, 1)
                        ActionButton(text: tr("Launch flight"), icon: "play.fill") { deck.navigate(.modes) }
                            .accessibilityIdentifier("launchFlight")
                        HStack(spacing: 10) {
                            deckCard("Hangar", "airplane", Palette.iris, .hangar)
                            deckCard("Flight log", "chart.bar.xaxis", Palette.mint, .log)
                        }
                        Button {
                            deck.start(.daily)
                        } label: {
                            HStack(spacing: 13) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 7).fill(Palette.gold.opacity(0.1))
                                    Image(systemName: "sun.horizon.fill").font(.system(size: 21))
                                        .foregroundColor(Palette.gold)
                                }.frame(width: 42, height: 42)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(tr("Daily challenge")).font(titleFont(16))
                                    TimelineView(.periodic(from: .now, by: 60)) { c in
                                        let sec = 86400 - Int(c.date.timeIntervalSince1970) % 86400
                                        Tag(
                                            String(
                                                format: tr("Resets in %02dh %02dm"), sec / 3600, sec / 60 % 60),
                                            Palette.muted, 8)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                                    .foregroundColor(Palette.gold)
                            }.padding(12).frame(maxWidth: .infinity).plate()
                        }.buttonStyle(FastPress()).accessibilityIdentifier("daily")
                    }.padding(.horizontal, 20).padding(.top, 19)
                    Spacer(minLength: 12)
                    HStack {
                        Button {
                            deck.navigate(.settings)
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "slider.horizontal.3")
                                Text(tr("Settings")).font(.system(size: 13, weight: .medium))
                            }.frame(height: 38)
                        }
                        .accessibilityIdentifier("settings")
                        Spacer()
                        Button {
                            sound.toggle()
                            if sound { deck.audio.play("tap") }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: sound ? "speaker.wave.2.fill" : "speaker.slash.fill").font(
                                    .system(size: 11))
                                Tag(tr(sound ? "Audio on" : "Audio off"), Palette.muted, 8)
                            }.frame(height: 38)
                        }
                    }.foregroundColor(Palette.muted).padding(.horizontal, 24)
                }.frame(minHeight: geo.size.height, alignment: .top)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button { policyPresented = true } label: {
                Label(tr("Privacy Policy"), systemImage: "doc.text")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .foregroundColor(Palette.mint)
            .background(Palette.bg)
            .accessibilityIdentifier("privacyPolicy")
        }
        .fullScreenCover(isPresented: $policyPresented) {
            BrowserScreen(url: BrowserScreen.privacyURL, manual: true) { policyPresented = false }
        }
        .foregroundColor(Palette.white)
    }
    private func deckCard(_ key: String, _ icon: String, _ accent: Color, _ page: Page) -> some View {
        Button {
            deck.navigate(page)
        } label: {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Image(systemName: icon).font(.system(size: 20, weight: .medium)).foregroundColor(accent)
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .medium))
                        .foregroundColor(Palette.dim)
                }
                Text(tr(key)).font(titleFont(16))
            }.padding(.horizontal, 15).padding(.vertical, 16).frame(maxWidth: .infinity, alignment: .leading)
                .plate()
        }.buttonStyle(FastPress()).accessibilityIdentifier(page == .hangar ? "hangar" : "log")
    }
}

struct ModesView: View {
    @EnvironmentObject var deck: FlightDeck
    var body: some View {
        VStack(spacing: 0) {
            TopBar(name: tr("Flight deck"))
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeading(title: tr("Flight modes"), detail: tr("Choose your route through the belt."))
                        .padding(.vertical, 10)
                    ForEach(Array([Mode.endless, .challenge, .training, .daily].enumerated()), id: \.offset) {
                        idx, mode in
                        let color = [Palette.mint, .init(hex: 0xc9a5ef), Palette.gold, .init(hex: 0x9abff8)][
                            idx]
                        Button {
                            if mode == .challenge { deck.navigate(.missions) } else { deck.start(mode) }
                        } label: {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    PixelArt("mode" + String(idx)).scaledToFill().frame(
                                        width: geo.size.width * 0.68, height: geo.size.height
                                    ).clipped().frame(maxWidth: .infinity, alignment: .trailing)
                                    LinearGradient(
                                        stops: [
                                            .init(color: Palette.panel, location: 0),
                                            .init(color: Palette.panel, location: 0.31),
                                            .init(color: Palette.panel.opacity(0.88), location: 0.46),
                                            .init(color: Palette.panel.opacity(0), location: 0.83),
                                        ], startPoint: .leading, endPoint: .trailing)
                                    VStack(alignment: .leading, spacing: 7) {
                                        HStack(spacing: 6) {
                                            Circle().fill(color).frame(width: 5, height: 5)
                                            Tag(
                                                tr(
                                                    [
                                                        "Open space", "15 missions", "Flight school",
                                                        "UTC rotation",
                                                    ][idx]), color, 8)
                                        }
                                        Text(modeName(mode)).font(titleFont(25)).tracking(-0.7)
                                        Text(
                                            tr(
                                                [
                                                    "Fly as far as you can.", "Master a set objective.",
                                                    "Learn orbital transfers.", "One shared route per day.",
                                                ][idx])
                                        ).font(.system(size: 12)).foregroundColor(Palette.muted)
                                    }.padding(.leading, 16)
                                    VStack {
                                        Spacer()
                                        HStack {
                                            Spacer()
                                            Image(systemName: "arrow.up.right").font(
                                                .system(size: 12, weight: .bold)
                                            ).foregroundColor(color).padding(10)
                                        }
                                    }.padding(4)
                                }.clipShape(RoundedRectangle(cornerRadius: 10)).overlay(
                                    RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.edge))
                            }.frame(height: 124)
                        }.buttonStyle(FastPress()).accessibilityIdentifier("mode-" + mode.rawValue)
                    }
                }.padding(.horizontal, 20).padding(.bottom, 15)
            }
        }.foregroundColor(Palette.white)
    }
}

struct MissionsView: View {
    @EnvironmentObject var deck: FlightDeck
    var body: some View {
        VStack(spacing: 0) {
            TopBar(back: .modes, name: tr("Flight modes"))
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ScreenHeading(
                        title: tr("Challenges"),
                        detail: "\(deck.profile.missions.count) / 15 " + tr("missions complete")
                    ).padding(.vertical, 10)
                    ForEach(Mission.all) { m in
                        let completed = deck.profile.missions.contains(m.id)
                        Button {
                            deck.start(.challenge, mission: m)
                        } label: {
                            HStack(spacing: 13) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8).fill(Palette.iris.opacity(0.10))
                                    Text(String(format: "%02d", m.id + 1)).font(mono(17, .bold))
                                        .foregroundColor(Palette.iris)
                                }.frame(width: 44, height: 47)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(tr(m.name)).font(titleFont(17))
                                    Text(goalText(m.goal, m.target)).font(.system(size: 13)).foregroundColor(
                                        Palette.muted)
                                }
                                Spacer()
                                Image(systemName: completed ? "checkmark.circle.fill" : "arrow.up.right")
                                    .foregroundColor(completed ? Palette.mint : Palette.dim)
                            }.padding(13).plate()
                        }.buttonStyle(FastPress()).accessibilityIdentifier("mission-\(m.id)")
                    }
                }.padding(.horizontal, 20).padding(.bottom, 16)
            }
        }.foregroundColor(Palette.white)
    }
}
