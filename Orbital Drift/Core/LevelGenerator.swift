import Foundation

struct SeededRandom {
    var state: UInt64
    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 11) / 9_007_199_254_740_992
    }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + next() * (b - a) }
}

struct Crystal: Equatable {
    let id: Int
    let center: Vector
}

struct Segment: Equatable {
    var planet: Planet
    var hazards: [Hazard]
    var crystals: [Crystal]
}

struct LevelGenerator {
    var random: SeededRandom
    static let origin = Planet(id: 0, center: .zero, radius: 34, style: 0)
    init(seed: UInt64) { random = SeededRandom(state: seed) }

    static func route(
        from a: Planet, to b: Planet, direction: Double, hazards: [Hazard], angularOffset: Double = 0
    ) -> Forecast? {
        let delta = b.center - a.center
        let heading = atan2(delta.y, delta.x)
        let angle = heading - direction * (.pi / 2 - asin(min(0.9, a.orbitRadius / delta.length)))
        let launch = OrbitSystem.state(
            .init(planet: a.id, angle: angle + angularOffset, direction: direction), a)
        let path = TrajectoryPredictor.trace(launch, planets: [a, b], hazards: hazards, ticks: 360, stride: 6)
        return path.contact == .capture(b.id) ? path : nil
    }

    mutating func next(after a: Planet, training: Bool = false) -> Segment {
        let id = a.id + 1
        let difficulty = training ? 0 : min(1, Double(id) / 22)
        var b: Planet
        var route: Forecast?
        repeat {
            b = Planet(
                id: id,
                center: .init(
                    x: random.range(-85, 85), y: a.center.y + random.range(215, 250 + 44 * difficulty)),
                radius: random.range(25, 36) - difficulty * 4, style: id % 6)
            route = Self.route(from: a, to: b, direction: 1, hazards: [])
        } while route == nil || Self.route(from: a, to: b, direction: -1, hazards: []) == nil
        var hazards = [Hazard]()
        if id >= 2 && !training {
            let middle = (b.center + a.center) * 0.5
            for index in 0..<(id >= 7 ? 2 : 1) {
                let sign = (id + index).isMultiple(of: 2) ? -1.0 : 1.0
                let h = Hazard(
                    center: middle + Vector(x: sign * random.range(49, 105), y: random.range(-23, 23)),
                    radius: random.range(9, 15), isHole: id >= 4 && (id + index).isMultiple(of: 4))
                let proposed = hazards + [h]
                let safeWindow = [-1.0, 1.0].allSatisfy { direction in
                    [-0.10, 0, 0.10].allSatisfy { offset in
                        Self.route(
                            from: a, to: b, direction: direction, hazards: proposed, angularOffset: offset)
                            != nil
                    }
                }
                if safeWindow, let path = Self.route(from: a, to: b, direction: 1, hazards: proposed) {
                    hazards = proposed
                    route = path
                }
            }
        }
        if training && id == 2 {
            let delta = b.center - a.center
            let normal = Vector(x: -delta.y, y: delta.x) * (1 / delta.length)
            for offset in [45.0, -45.0, 60.0, -60.0] {
                let well = Hazard(
                    center: (a.center + b.center) * 0.5 + normal * offset, radius: 9, isHole: true)
                if let path = Self.route(from: a, to: b, direction: 1, hazards: [well]),
                    Self.route(from: a, to: b, direction: -1, hazards: [well]) != nil
                {
                    hazards = [well]
                    route = path
                    break
                }
            }
        }
        let points = route!.points
        return Segment(
            planet: b, hazards: hazards,
            crystals: [
                Crystal(id: id * 2, center: points[points.count / 2]),
                Crystal(id: id * 2 + 1, center: b.center + Vector(x: b.orbitRadius, y: 0)),
            ])
    }

    static func dailySeed(on date: Date) -> UInt64 {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return UInt64(c.year! * 10_000 + c.month! * 100 + c.day!)
    }
}
