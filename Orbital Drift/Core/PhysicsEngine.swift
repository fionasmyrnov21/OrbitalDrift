import Foundation

struct Vector: Equatable, Hashable {
    var x: Double
    var y: Double
    static let zero = Vector(x: 0, y: 0)
    static func + (l: Self, r: Self) -> Self { .init(x: l.x + r.x, y: l.y + r.y) }
    static func - (l: Self, r: Self) -> Self { .init(x: l.x - r.x, y: l.y - r.y) }
    static func * (v: Self, s: Double) -> Self { .init(x: v.x * s, y: v.y * s) }
    var length: Double { hypot(x, y) }
    func limited(_ limit: Double) -> Self { length > limit ? self * (limit / max(0.0001, length)) : self }
    func dot(_ v: Self) -> Double { x * v.x + y * v.y }
}

struct Planet: Equatable {
    let id: Int
    let center: Vector
    let radius: Double
    let style: Int
    var orbitRadius: Double { radius + 25 }
    var mass: Double { radius * radius * 185 }
}

struct Hazard: Equatable {
    let center: Vector
    let radius: Double
    let isHole: Bool
}

struct Flight: Equatable {
    var position: Vector
    var velocity: Vector
    var source: Int
    var age = 0.0
}

enum Contact: Equatable {
    case capture(Int)
    case asteroid, singularity, impact
}

enum PhysicsEngine {
    static let step = 1.0 / 120
    static let maxSpeed = 215.0
    static let maxAcceleration = 98.0

    static func field(from center: Vector, at position: Vector, mass: Double, range: Double) -> Vector {
        let d = center - position
        let r = d.length
        guard r > 0.001, r < range else { return .zero }
        let taper = min(1, (range - r) / 28)
        return d * (mass * taper / (max(380, r * r) * r))
    }

    static func advance(_ f: inout Flight, planets: [Planet], hazards: [Hazard]) -> Contact? {
        var force = Vector.zero
        for p in planets where p.id != f.source || f.age > 1.6 {
            force = force + field(from: p.center, at: f.position, mass: p.mass, range: 117)
        }
        for h in hazards where h.isHole {
            force = force + field(from: h.center, at: f.position, mass: 130_000, range: 91)
        }
        f.velocity = (f.velocity + force.limited(maxAcceleration) * step).limited(maxSpeed)
        f.position = f.position + f.velocity * step
        f.age += step
        for h in hazards where (f.position - h.center).length < h.radius + 3 {
            return h.isHole ? .singularity : .asteroid
        }
        for p in planets {
            let offset = f.position - p.center
            let distance = offset.length
            if distance < p.radius + 2 { return .impact }
            if (p.id != f.source || f.age > 1.6) && distance <= p.orbitRadius && offset.dot(f.velocity) < 0
                && f.velocity.length < maxSpeed
            {
                return .capture(p.id)
            }
        }
        return nil
    }
}
