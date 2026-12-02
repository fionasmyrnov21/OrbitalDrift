import Foundation

struct Forecast {
    var points = [Vector]()
    var contact: Contact?
}

enum TrajectoryPredictor {
    static func trace(
        _ initial: Flight, planets: [Planet], hazards: [Hazard], ticks: Int = 255, stride: Int = 9
    ) -> Forecast {
        var flight = initial
        var forecast = Forecast(points: [flight.position])
        for tick in 1...max(1, ticks) {
            forecast.contact = PhysicsEngine.advance(&flight, planets: planets, hazards: hazards)
            if tick.isMultiple(of: stride) || forecast.contact != nil {
                forecast.points.append(flight.position)
            }
            if forecast.contact != nil { break }
        }
        return forecast
    }
}
