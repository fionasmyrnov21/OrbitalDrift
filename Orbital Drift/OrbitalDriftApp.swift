import SpriteKit
import SwiftUI

func tr(_ key: String) -> String {
    let language = UserDefaults.standard.string(forKey: "language") ?? "en"
    guard language == "ru", let path = Bundle.main.path(forResource: language, ofType: "lproj"),
        let bundle = Bundle(path: path)
    else { return key }
    return bundle.localizedString(forKey: key, value: key, table: nil)
}
func modeName(_ mode: Mode) -> String {
    switch mode {
    case .endless: return tr("Endless")
    case .challenge: return tr("Challenges")
    case .training: return tr("Training")
    case .daily: return tr("Daily challenge")
    }
}
func goalText(_ goal: Goal, _ target: Int) -> String {
    let key: String
    switch goal {
    case .transfers: key = "Complete %d transfers"
    case .crystals: key = "Collect %d crystals"
    case .distance: key = "Travel %d m"
    case .combo: key = "Reach a ×%d combo"
    case .score: key = "Score %d points"
    }
    if goal == .transfers && target == 1 { return tr("Complete one transfer") }
    return String(format: tr(key), target)
}

enum Page { case home, modes, missions, hangar, log, settings, game, pause, result }
struct HUD: Equatable {
    var stats = RunStats()
    var fuel = 100
    var orbit = true
    var aligned = false
    var sector = 1
}
final class FlightDeck: ObservableObject {
    @Published var page: Page = .home
    @Published var profile: Profile
    @Published var hud = HUD()
    @Published var notice: String?
    var game: GameEngine?
    var scene: GameScene?
    var earned = 0
    var retryCoach = false
    let storage = PersistenceService()
    let audio = AudioService()
    let haptic = HapticService()
    init() { profile = storage.load() }
    func save() {
        do { try storage.save(profile) } catch {
            notice = tr("Progress could not be saved. Check free space and retry.")
        }
    }
    func navigate(_ target: Page) {
        audio.play("tap")
        page = target
    }
    func start(_ mode: Mode, mission: Mission? = nil) {
        start(.make(mode, mission: mission))
    }
    func start(_ config: RunConfig) {
        audio.play("tap")
        let engine = GameEngine(config)
        let s = GameScene(engine: engine, shipID: profile.ship, trailID: profile.trail)
        s.forecastEnabled = UserDefaults.standard.object(forKey: "forecast") as? Bool ?? true
        hud = HUD()
        earned = 0
        retryCoach = false
        s.onHUD = { [weak self, weak engine] path in
            guard let self, let e = engine else { return }
            var aligned = false
            if case .capture(let id) = path.contact { aligned = id > e.flight.source }
            let h = HUD(
                stats: e.stats, fuel: Int(ceil(e.fuel)), orbit: e.orbit != nil, aligned: aligned,
                sector: (e.orbit?.planet ?? e.flight.source) + 1)
            if self.hud != h { self.hud = h }
        }
        s.onEvents = { [weak self] events in
            guard let self else { return }
            for event in events {
                switch event {
                case .launch:
                    self.audio.play("launch")
                    self.haptic.pulse()
                    self.retryCoach = false
                case .capture:
                    self.audio.play("capture")
                    self.haptic.pulse(strong: true)
                case .crystal:
                    self.audio.play("crystal")
                    self.haptic.pulse()
                case .retry: self.retryCoach = true
                case .finish: self.finalize()
                }
            }
        }
        game = engine
        scene = s
        page = .game
    }
    func pause() {
        guard page == .game else { return }
        scene?.running = false
        page = .pause
    }
    func resume() {
        guard page == .pause else { return }
        page = .game
        scene?.running = true
    }
    func quit() {
        game?.finish(.abort)
        finalize()
    }
    func finalize() {
        guard let e = game, e.end != nil, page == .game || page == .pause else { return }
        scene?.running = false
        earned = ProgressionSystem.record(e, in: &profile)
        save()
        audio.play("finish")
        haptic.pulse(strong: true)
        page = .result
    }
    func home() {
        scene?.running = false
        scene = nil
        game = nil
        navigate(.home)
    }
    func equip(_ id: Int, trail: Bool) {
        ProgressionSystem.equip(id, trail: trail, profile: &profile)
        save()
        haptic.pulse()
        audio.play("capture")
    }
}

@MainActor
final class OrientationDelegate: NSObject, UIApplicationDelegate, ObservableObject {
    private var allowed: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        allowed
    }

    func setBrowserVisible(_ visible: Bool) {
        allowed = visible ? .allButUpsideDown : .portrait
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            guard let root = scene.keyWindow?.rootViewController else { continue }
            var controller: UIViewController? = root
            while let current = controller {
                current.setNeedsUpdateOfSupportedInterfaceOrientations()
                controller = current.presentedViewController
            }
            if !visible {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
            }
        }
    }
}

@main
struct OrbitalDriftApp: App {
    @UIApplicationDelegateAdaptor(OrientationDelegate.self) private var orientation
    @StateObject private var startup = StartupViewModel.live()
    @StateObject private var deck = FlightDeck()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Group {
                switch startup.route {
                case .loading: LaunchSequence()
                case .content(let address):
                    if let url = URL(string: address) {
                        BrowserScreen(url: url, manual: false, exit: startup.openGame)
                    }
                case .game: RootView().environmentObject(deck)
                }
            }
                .task { await startup.start() }
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .onChange(of: phase) { state in
                    if state == .background { ContentSession.shared.saveForBackground() }
                    if state != .active {
                        deck.pause()
                        deck.audio.suspend()
                        deck.haptic.suspend()
                    }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var deck: FlightDeck
    @AppStorage("language") var language = "en"
    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            switch deck.page {
            case .home: HomeView()
            case .modes: ModesView()
            case .missions: MissionsView()
            case .hangar: HangarView()
            case .log: FlightLogView()
            case .settings: SettingsView()
            case .game, .pause: CockpitView()
            case .result: ResultView()
            }
        }
        .environment(\.locale, Locale(identifier: language)).id(language)
        .alert(
            tr("Storage"),
            isPresented: Binding(get: { deck.notice != nil }, set: { if !$0 { deck.notice = nil } })
        ) {
            Button(tr("Retry")) { deck.save() }
        } message: {
            Text(verbatim: deck.notice ?? "")
        }
    }
}
