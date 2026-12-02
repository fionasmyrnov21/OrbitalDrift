import SwiftUI

struct SwitchTabs: View {
    var labels: [String]
    @Binding var selected: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(labels.indices, id: \.self) { i in
                Button {
                    selected = i
                } label: {
                    Text(tr(labels[i])).font(.system(size: 14, weight: .semibold)).foregroundColor(
                        selected == i ? Palette.white : Palette.muted
                    ).frame(maxWidth: .infinity).frame(height: 36).background(
                        RoundedRectangle(cornerRadius: 6).fill(selected == i ? Palette.raised : .clear))
                }
            }
        }.padding(4).plate(Palette.bg, 9).buttonStyle(.plain)
    }
}
struct ShipBlueprint: View {
    var id: Int
    var trail: Int?
    let colors = [Palette.mint, Palette.iris, Palette.gold, Color(hex: 0x79cfff)]
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Palette.panel
                Canvas { ctx, s in
                    let center = CGPoint(x: s.width * 0.52, y: s.height * 0.50)
                    for x in stride(from: 8, to: Int(s.width), by: 15) {
                        for y in stride(from: 8, to: Int(s.height), by: 15) {
                            ctx.fill(
                                Path(CGRect(x: x, y: y, width: 1, height: 1)),
                                with: .color(Palette.dim.opacity(0.42)))
                        }
                    }
                    for r in [s.height * 0.31, s.height * 0.405] {
                        ctx.stroke(
                            Path(
                                ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                            ), with: .color(Palette.iris.opacity(0.25)),
                            style: StrokeStyle(lineWidth: 0.8, dash: [3, 4]))
                    }
                    var axis = Path()
                    axis.move(to: CGPoint(x: 18, y: center.y))
                    axis.addLine(to: CGPoint(x: s.width - 18, y: center.y))
                    ctx.stroke(axis, with: .color(Palette.dim.opacity(0.23)), lineWidth: 1)
                    if let trail {
                        for i in 0..<38 {
                            let t = Double(i) / 38
                            let x = center.x - 58 - t * s.width * 0.37
                            let y = center.y + 20 + t * s.width * 0.113
                            ctx.fill(
                                Path(CGRect(x: x, y: y, width: 7 * (1 - t) + 1, height: 5 * (1 - t) + 1)),
                                with: .color(colors[trail].opacity(1 - t)))
                        }
                    }
                }
                PixelArt("ship" + String(id)).scaledToFit().frame(width: geo.size.width * 0.62).rotationEffect(
                    .degrees(-18))
                VStack {
                    HStack {
                        Tag("OD / " + String(format: "%03d", id + 1), Palette.iris, 9)
                        Spacer()
                        Image(systemName: "viewfinder").font(.system(size: 15)).foregroundColor(Palette.dim)
                    }
                    Spacer()
                    HStack {
                        HStack(spacing: 3) {
                            ForEach(0..<9) { i in
                                Rectangle().fill(i == id ? Palette.iris : Palette.edge).frame(
                                    width: i == id ? 12 : 5, height: 3)
                            }
                        }
                        Spacer()
                        Tag(tr("Top view"), Palette.muted, 8)
                    }
                }.padding(16)
            }.clipShape(RoundedRectangle(cornerRadius: 9)).overlay(
                Brackets(color: Palette.iris.opacity(0.65)).padding(5)
            ).plate()
        }
    }
}
struct HangarView: View {
    @EnvironmentObject var deck: FlightDeck
    @State var tab = 0
    @State var id = 0
    @State var trail = 0
    let trailNames = ["Ion mint", "Ultraviolet", "Solar flare", "Glacier"]
    var body: some View {
        let isTrail = tab == 1
        let owned = isTrail ? deck.profile.trails.contains(trail) : deck.profile.owned.contains(id)
        let equipped = isTrail ? deck.profile.trail == trail : deck.profile.ship == id
        let price = isTrail ? [0, 10, 20, 35][trail] : Ship.fleet[id].price
        VStack(spacing: 0) {
            TopBar(name: tr("Flight deck"))
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 15) {
                    ScreenHeading(title: tr("Hangar")).padding(.top, 9)
                    SwitchTabs(labels: ["Ships", "Engine trails"], selected: $tab)
                    ShipBlueprint(id: isTrail ? deck.profile.ship : id, trail: isTrail ? trail : nil).frame(
                        height: 214)
                    HStack {
                        Text(isTrail ? tr(trailNames[trail]) : Ship.fleet[id].name).font(titleFont(26))
                            .tracking(-0.9)
                        Spacer()
                        Tag(
                            String(
                                format: tr("%d of %d owned"),
                                isTrail ? deck.profile.trails.count : deck.profile.owned.count, isTrail ? 4 : 9),
                            Palette.muted, 9)
                    }
                    if isTrail {
                        HStack(spacing: 8) {
                            ForEach(0..<4) { i in
                                Button {
                                    trail = i
                                } label: {
                                    VStack(spacing: 8) {
                                        RoundedRectangle(cornerRadius: 3).fill(
                                            [Palette.mint, Palette.iris, Palette.gold, Color.blue][i]
                                        ).frame(width: 29, height: 5).rotationEffect(.degrees(-16))
                                        Tag(String(format: "%02d", i + 1), Palette.muted, 8)
                                    }
                                    .frame(maxWidth: .infinity).frame(height: 56).plate(
                                        trail == i ? Palette.raised : Palette.panel, 7
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7).strokeBorder(
                                            trail == i ? Palette.iris : .clear))
                                }.accessibilityLabel(tr(trailNames[i]))
                            }
                        }
                    } else {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 3), spacing: 7
                        ) {
                            ForEach(Ship.fleet) { ship in
                                Button {
                                    id = ship.id
                                } label: {
                                    ZStack {
                                        PixelArt("ship" + String(ship.id)).scaledToFit().frame(
                                            width: 52, height: 39)
                                        HStack(alignment: .bottom) {
                                            Text(String(format: "%02d", ship.id + 1)).font(mono(8))
                                                .foregroundColor(Palette.dim)
                                            Spacer()
                                            if !deck.profile.owned.contains(ship.id) {
                                                Image(systemName: "lock.fill").font(.system(size: 7))
                                                    .foregroundColor(Palette.dim)
                                            }
                                        }.padding(6).frame(maxHeight: .infinity, alignment: .bottom)
                                    }.frame(maxWidth: .infinity).frame(height: 47).plate(
                                        id == ship.id ? Palette.raised : Palette.panel, 6
                                    ).overlay(
                                        RoundedRectangle(cornerRadius: 6).strokeBorder(
                                            id == ship.id ? Palette.iris : .clear))
                                }
                                .accessibilityLabel(ship.name).accessibilityIdentifier("ship-\(ship.id)")
                            }
                        }
                    }
                    let canEquip = !equipped && (owned || deck.profile.bank >= price)
                    Button {
                        deck.equip(isTrail ? trail : id, trail: isTrail)
                    } label: {
                        HStack(spacing: 9) {
                            Image(
                                systemName: equipped
                                    ? "checkmark.circle.fill" : owned ? "checkmark" : "diamond.fill")
                            Text(
                                equipped
                                    ? tr("Equipped")
                                    : owned ? tr("Equip") : String(format: tr("Unlock for %d crystals"), price)
                            ).font(titleFont(16))
                        }
                        .frame(maxWidth: .infinity).frame(height: 47).foregroundColor(
                            canEquip ? Palette.bg : equipped ? Palette.mint : Palette.gold
                        ).plate(canEquip ? Palette.mint : Palette.panel)
                    }.disabled(!canEquip)
                }.padding(.horizontal, 20).padding(.bottom, 15)
            }
        }.buttonStyle(.plain).foregroundColor(Palette.white).onAppear {
            id = deck.profile.ship
            trail = deck.profile.trail
        }
    }
}
struct StatBlock: View {
    var title: String
    var value: String
    var color: Color = Palette.mint
    var icon: String
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.system(size: 16, weight: .medium)).foregroundColor(color)
            Text(verbatim: value).font(mono(26, .bold)).foregroundColor(Palette.white).minimumScaleFactor(0.65)
            Tag(title, Palette.muted, 8)
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).plate()
    }
}
struct FlightLogView: View {
    @EnvironmentObject var deck: FlightDeck
    @State var tab = 0
    var body: some View {
        let p = deck.profile
        VStack(spacing: 0) {
            TopBar(name: tr("Flight deck"))
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeading(title: tr("Flight log"), detail: tr("Your personal flight record.")).padding(
                        .top, 10)
                    SwitchTabs(labels: ["Overview", "Recent flights"], selected: $tab)
                    if tab == 1 {
                        if (p.recent ?? []).isEmpty {
                            Text(tr("Completed flights will appear here.")).foregroundColor(Palette.muted)
                                .padding(.vertical, 12)
                        }
                        ForEach(p.recent ?? []) { record in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(modeName(record.mode)).font(titleFont(17))
                                    Spacer()
                                    Text(record.time, style: .date).font(mono(10)).foregroundColor(
                                        Palette.muted)
                                }
                                HStack {
                                    Image(systemName: "location.north.fill").foregroundColor(Palette.mint)
                                    Text("\(record.stats.distance) m")
                                    Spacer()
                                    Text(String(format: tr("%d pts"), record.stats.score))
                                    Spacer()
                                    Image(systemName: "clock")
                                    Text(String(format: "%d:%02d", record.duration / 60, record.duration % 60))
                                }.font(mono(12))
                            }.padding(14).plate()
                        }
                    } else {
                        HStack(spacing: 9) {
                            StatBlock(
                                title: tr("Best distance"), value: "\(p.bestDistance) m",
                                icon: "location.north.fill")
                            StatBlock(
                                title: tr("High score"), value: "\(p.bestScore)", color: Palette.iris,
                                icon: "flag.checkered")
                        }
                        HStack {
                            smallStat(p.flights, "Flights")
                            smallStat(p.transfers, "Transfers")
                            smallStat(p.bestCombo, "Best combo")
                        }.padding(.vertical, 13).plate()
                        HStack {
                            Text(tr("Achievements")).font(titleFont(23))
                            Spacer()
                            Tag(
                                "\(Medal.all.filter{$0.progress(p)>=$0.target}.count) / \(Medal.all.count)",
                                Palette.iris)
                        }.padding(.top, 6)
                        ForEach(Medal.all) { m in
                            let progress = min(m.target, m.progress(p))
                            let done = progress >= m.target
                            let color = done ? Palette.mint : Palette.iris
                            HStack(spacing: 12) {
                                ZStack {
                                    Image(systemName: "hexagon.fill").font(.system(size: 37)).foregroundColor(
                                        color.opacity(0.12))
                                    Image(systemName: m.icon).font(.system(size: 15)).foregroundColor(color)
                                }.frame(width: 41)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(tr(m.title)).font(titleFont(15))
                                    Text(
                                        tr(
                                            [
                                                "transfer": "Complete a transfer",
                                                "distance": "Travel 1,000 m in one flight",
                                                "crystals": "Collect 25 crystals", "combo": "Reach a ×4 combo",
                                                "fleet": "Own four ships", "daily": "Finish a daily challenge",
                                                "missions": "Complete all 15 challenges",
                                                "flights": "Log 30 flights",
                                            ][m.id]!)
                                    ).font(.system(size: 12)).foregroundColor(Palette.muted)
                                }
                                Spacer()
                                Text(done ? "✓" : "\(progress)/\(m.target)").font(mono(10)).foregroundColor(
                                    color)
                            }.padding(.horizontal, 11).frame(minHeight: 57).plate()
                        }
                    }
                }.padding(.horizontal, 20).padding(.bottom, 16)
            }
        }.foregroundColor(Palette.white)
    }
    private func smallStat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 5) {
            Text("\(value)").font(mono(17, .bold))
            Tag(tr(label), Palette.muted, 8)
        }.frame(maxWidth: .infinity)
    }
}
struct SettingsView: View {
    @EnvironmentObject var deck: FlightDeck
    @AppStorage("sound") var sound = true
    @AppStorage("haptics") var haptics = true
    @AppStorage("forecast") var forecast = true
    @AppStorage("language") var language = "en"
    var body: some View {
        VStack(spacing: 0) {
            TopBar(name: tr("Flight deck"))
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    ScreenHeading(title: tr("Settings")).padding(.vertical, 12)
                    Tag(tr("Feedback"), Palette.mint)
                    option("Sound effects", "speaker.wave.2", isOn: $sound)
                    option("Haptics", "waveform", isOn: $haptics)
                    Tag(tr("Navigation"), Palette.iris).padding(.top, 13)
                    option(
                        "Trajectory forecast", "point.topleft.down.to.point.bottomright.curvepath",
                        isOn: $forecast)
                    Text(tr("Training always shows the predicted flight path.")).font(.footnote)
                        .foregroundColor(Palette.muted)
                    Tag(tr("Language"), Palette.gold).padding(.top, 13)
                    ForEach(["en", "ru"], id: \.self) { lang in
                        Button {
                            language = lang
                        } label: {
                            HStack {
                                Text(verbatim: lang == "en" ? "English" : "Русский").font(titleFont(16))
                                Spacer()
                                Image(systemName: language == lang ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(language == lang ? Palette.mint : Palette.dim)
                            }.padding(16).plate()
                        }
                        .accessibilityIdentifier("language-" + lang)
                    }
                }.padding(.horizontal, 20)
            }
        }.buttonStyle(.plain).foregroundColor(Palette.white)
    }
    private func option(_ title: String, _ icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 13) {
                Image(systemName: icon).foregroundColor(Palette.iris).frame(width: 24)
                Text(tr(title)).font(titleFont(16))
            }
        }.tint(Palette.mint).padding(15).plate()
    }
}
