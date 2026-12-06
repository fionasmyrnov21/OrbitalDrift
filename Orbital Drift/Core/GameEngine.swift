import Foundation

enum Mode: String, Codable { case endless, challenge, training, daily }
enum Goal: String { case transfers, crystals, distance, combo, score }
struct Mission: Identifiable {
    let id: Int
    let name: String
    let goal: Goal
    let target: Int
    static let all: [Mission] = [
        ("First contact", Goal.transfers, 1), ("Gemini", .crystals, 3), ("Long arc", .distance, 550),
        ("Double star", .combo, 2), ("Ion harvest", .crystals, 5), ("Blue shift", .score, 1800),
        ("Relay line", .transfers, 4), ("Deep signal", .distance, 1100), ("Resonance", .combo, 3),
        ("Stardust", .crystals, 8), ("Parsec run", .score, 3200), ("Gravity well", .transfers, 7),
        ("Event horizon", .distance, 1900), ("Harmonic flight", .combo, 5), ("Outer limits", .transfers, 10),
    ].enumerated().map { Mission(id: $0.offset, name: $0.element.0, goal: $0.element.1, target: $0.element.2) }
}
struct RunConfig {
    let mode: Mode
    let seed: UInt64
    var mission: Mission?
    static func make(_ mode: Mode, mission: Mission? = nil, date: Date = Date()) -> Self {
        let seed: UInt64
        switch mode {
        case .endless: seed = .random(in: 1...UInt64.max)
        case .daily: seed = LevelGenerator.dailySeed(on: date)
        case .training: seed = 724
        case .challenge: seed = 7001 + UInt64(mission?.id ?? 0) * 461
        }
        let daily = Mission(id: -1, name: "Daily challenge", goal: .transfers, target: 4 + Int(seed % 3))
        return .init(mode: mode, seed: seed, mission: mode == .daily ? daily : mission)
    }
}

struct RunStats: Equatable, Codable {
    var distance = 0
    var crystals = 0
    var transfers = 0
    var combo = 0
    var bestCombo = 0
    var transferPoints = 0
    var score: Int { distance + crystals * 40 + transferPoints }
    func value(_ goal: Goal) -> Int {
        switch goal {
        case .transfers: return transfers
        case .crystals: return crystals
        case .distance: return distance
        case .combo: return bestCombo
        case .score: return score
        }
    }
}

enum RunEnd: String {
    case fuel = "Fuel depleted"
    case asteroid = "Asteroid impact"
    case singularity = "Event horizon reached"
    case impact = "Surface impact"
    case lost = "Signal lost"
    case complete = "Objective complete"
    case abort = "Flight ended"
}
enum GameEvent { case launch, capture, crystal, retry, finish }

final class GameEngine {
    let config: RunConfig
    private var generator: LevelGenerator
    private(set) var segments = [Segment(planet: LevelGenerator.origin, hazards: [], crystals: [])]
    private(set) var planets = [LevelGenerator.origin]
    private(set) var hazards = [Hazard]()
    private(set) var crystals = [Crystal]()
    private(set) var stats = RunStats()
    private(set) var orbit: Orbit?
    private(set) var flight: Flight
    private(set) var fuel = 100.0
    private(set) var end: RunEnd?
    private(set) var events = [GameEvent]()
    private(set) var slowTime = 0.0
    private(set) var activeSeconds = 0.0
    private var accumulator = 0.0
    private var orbitTime = 0.0
    private var furthest = 0
    var position: Vector { flight.position }
    var isTraining: Bool { config.mode == .training }

    init(_ config: RunConfig) {
        self.config = config
        generator = LevelGenerator(seed: config.seed)
        let start = Orbit(planet: 0, angle: -0.5, direction: 1)
        orbit = start
        flight = OrbitSystem.state(start, LevelGenerator.origin)
        extend()
    }

    private func extend() {
        segments.removeAll { $0.planet.id < furthest - 1 }
        while segments.last!.planet.id < furthest + 3 {
            let s = generator.next(after: segments.last!.planet, training: isTraining)
            segments.append(s)
            crystals += s.crystals
        }
        planets = segments.map(\.planet)
        hazards = segments.flatMap(\.hazards)
        crystals.removeAll { $0.id / 2 < furthest - 1 }
    }

    func prediction() -> Forecast { TrajectoryPredictor.trace(flight, planets: planets, hazards: hazards) }

    func launch() {
        guard orbit != nil, end == nil else { return }
        orbit = nil
        fuel = max(0, fuel - (isTraining ? 0 : 4))
        events.append(.launch)
    }

    func advance(seconds: Double) {
        guard end == nil else { return }
        let frame = min(max(0, seconds), 0.1)
        activeSeconds += frame
        accumulator += frame * (slowTime > 0 ? 0.55 : 1)
        slowTime = max(0, slowTime - frame)
        while accumulator + 1e-12 >= PhysicsEngine.step && end == nil {
            tick()
            accumulator -= PhysicsEngine.step
        }
    }

    func drainEvents() -> [GameEvent] {
        let result = events
        events.removeAll(keepingCapacity: true)
        return result
    }

    private func tick() {
        let dt = PhysicsEngine.step
        if var o = orbit, let p = planets.first(where: { $0.id == o.planet }) {
            orbitTime += dt
            o.angle += o.direction * (isTraining ? 0.72 : 0.98 + min(0.35, Double(furthest) / 40)) * dt
            orbit = o
            flight = OrbitSystem.state(o, p)
        } else if let contact = PhysicsEngine.advance(&flight, planets: planets, hazards: hazards) {
            switch contact {
            case .capture(let id):
                guard let p = planets.first(where: { $0.id == id }) else { return }
                orbit = OrbitSystem.capture(flight, p)
                flight = OrbitSystem.state(orbit!, p)
                if id > furthest {
                    furthest = id
                    stats.transfers += 1
                    stats.combo = orbitTime <= 9 ? min(9, stats.combo + 1) : 1
                    stats.bestCombo = max(stats.bestCombo, stats.combo)
                    stats.transferPoints += 100 * stats.combo
                    fuel = min(100, fuel + 9)
                    slowTime = 0.38
                    extend()
                } else {
                    stats.combo = 0
                }
                orbitTime = 0
                events.append(.capture)
            case .asteroid: finish(.asteroid)
            case .singularity: finish(.singularity)
            case .impact: finish(.impact)
            }
        }
        guard end == nil else { return }
        stats.distance = max(stats.distance, max(0, Int(position.y - LevelGenerator.origin.orbitRadius)))
        for i in crystals.indices.reversed() where (position - crystals[i].center).length < 16 {
            crystals.remove(at: i)
            stats.crystals += 1
            fuel = min(100, fuel + 6)
            events.append(.crystal)
        }
        if !isTraining { fuel = max(0, fuel - dt * (orbit == nil ? 3.8 : 1.05)) }
        if let m = config.mission, stats.value(m.goal) >= m.target {
            finish(.complete)
        } else if isTraining && stats.transfers >= 2 {
            finish(.complete)
        } else if fuel == 0 {
            finish(.fuel)
        } else if abs(position.x) > 285 || flight.age > 6 || position.y < (planets.first?.center.y ?? 0) - 190 {
            finish(.lost)
        }
    }

    func finish(_ reason: RunEnd) {
        guard end == nil else { return }
        if isTraining && reason != .complete && reason != .abort,
            let p = planets.first(where: { $0.id == furthest })
        {
            orbit = .init(planet: p.id, angle: -0.4, direction: 1)
            flight = OrbitSystem.state(orbit!, p)
            orbitTime = 0
            events.append(.retry)
            return
        }
        end = reason
        events.append(.finish)
    }
}
