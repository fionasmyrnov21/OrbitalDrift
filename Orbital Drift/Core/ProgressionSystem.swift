import Foundation

struct Ship: Identifiable {
    let id: Int
    let name: String
    let price: Int
    static let fleet = [
        "Kestrel", "Wraith", "Solstice", "Mantis", "Spectre", "Pulsar", "Vesper", "Valkyrie", "Aurora",
    ].enumerated().map {
        Ship(id: $0.offset, name: $0.element, price: [0, 12, 22, 32, 45, 60, 78, 100, 130][$0.offset])
    }
}
struct FlightRecord: Identifiable, Codable, Equatable {
    let id: UUID
    let time: Date
    let mode: Mode
    let duration: Int
    let stats: RunStats
}
struct Profile: Codable, Equatable {
    var recent: [FlightRecord]?
    var bank = 0
    var bestDistance = 0
    var bestScore = 0
    var flights = 0
    var transfers = 0
    var crystals = 0
    var bestCombo = 0
    var totalDistance = 0
    var owned = [0]
    var ship = 0
    var trail = 0
    var trails = [0]
    var missions = Set<Int>()
    var dailyWins = Set<UInt64>()
    var trained = false
}
struct Medal: Identifiable {
    let id: String
    let title: String
    let icon: String
    let target: Int
    let progress: (Profile) -> Int
    static let all = [
        Medal(id: "transfer", title: "First orbit", icon: "link", target: 1, progress: { $0.transfers }),
        Medal(
            id: "distance", title: "Wayfarer", icon: "location.north.fill", target: 1000,
            progress: { $0.bestDistance }),
        Medal(id: "crystals", title: "Prospector", icon: "diamond.fill", target: 25, progress: { $0.crystals }),
        Medal(id: "combo", title: "In sync", icon: "bolt.fill", target: 4, progress: { $0.bestCombo }),
        Medal(
            id: "fleet", title: "Collector", icon: "square.stack.3d.up.fill", target: 4,
            progress: { $0.owned.count }),
        Medal(
            id: "daily", title: "Daybreak", icon: "sun.max.fill", target: 1, progress: { $0.dailyWins.count }),
        Medal(id: "missions", title: "Navigator", icon: "scope", target: 15, progress: { $0.missions.count }),
        Medal(id: "flights", title: "Veteran", icon: "flag.checkered", target: 30, progress: { $0.flights }),
    ]
}
enum ProgressionSystem {
    @discardableResult
    static func record(_ e: GameEngine, in p: inout Profile) -> Int {
        guard let end = e.end else { return 0 }
        if e.isTraining {
            if end == .complete { p.trained = true }
            return 0
        }
        let s = e.stats
        var history = p.recent ?? []
        history.insert(
            FlightRecord(
                id: UUID(), time: Date(), mode: e.config.mode, duration: Int(e.activeSeconds), stats: s), at: 0)
        p.recent = Array(history.prefix(20))
        p.flights += 1
        p.transfers += s.transfers
        p.crystals += s.crystals
        p.totalDistance += s.distance
        p.bestDistance = max(p.bestDistance, s.distance)
        p.bestScore = max(p.bestScore, s.score)
        p.bestCombo = max(p.bestCombo, s.bestCombo)
        var earned = s.crystals
        if end == .complete {
            if e.config.mode == .challenge, let id = e.config.mission?.id, p.missions.insert(id).inserted {
                earned += 8
            }
            if e.config.mode == .daily, p.dailyWins.insert(e.config.seed).inserted { earned += 20 }
        }
        p.bank += earned
        return earned
    }
    static func equip(_ id: Int, trail: Bool, profile p: inout Profile) {
        guard (trail ? 0..<4 : Ship.fleet.indices).contains(id) else { return }
        let cost = trail ? [0, 10, 20, 35][id] : Ship.fleet[id].price
        if !(trail ? p.trails : p.owned).contains(id) {
            guard p.bank >= cost else { return }
            p.bank -= cost
            if trail { p.trails.append(id) } else { p.owned.append(id) }
        }
        if trail { p.trail = id } else { p.ship = id }
    }
}
