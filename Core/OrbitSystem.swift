import Foundation

struct Orbit: Equatable {
    var planet: Int
    var angle: Double
    var direction: Double
}

enum OrbitSystem {
    static func state(_ o: Orbit, _ p: Planet) -> Flight {
        let radial = Vector(x: cos(o.angle), y: sin(o.angle))
        let tangent = Vector(x: -radial.y, y: radial.x) * o.direction
        return Flight(position: p.center + radial * p.orbitRadius, velocity: tangent * 151, source: p.id)
    }

    static func capture(_ f: Flight, _ p: Planet) -> Orbit {
        let r = f.position - p.center
        return Orbit(
            planet: p.id, angle: atan2(r.y, r.x),
            direction: r.x * f.velocity.y - r.y * f.velocity.x >= 0 ? 1 : -1)
    }
}
