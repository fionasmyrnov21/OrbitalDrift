import XCTest

@testable import OrbitalDrift

final class OrbitalDriftTests: XCTestCase {
    let source = LevelGenerator.origin
    let dest = Planet(id: 1, center: .init(x: 30, y: 238), radius: 31, style: 1)

    func testTangentialLaunchAndCircularOrbit() {
        for sign in [-1.0, 1.0] {
            for i in 0..<72 {
                let state = OrbitSystem.state(.init(planet: 0, angle: Double(i) / 10, direction: sign), source)
                XCTAssertEqual((state.position - source.center).length, source.orbitRadius, accuracy: 0.00001)
                XCTAssertEqual((state.position - source.center).dot(state.velocity), 0, accuracy: 0.00001)
                XCTAssertEqual(state.velocity.length, 151, accuracy: 0.00001)
                XCTAssertEqual(OrbitSystem.capture(state, source).direction, sign)
            }
        }
    }

    func testGravityMassDistanceSingularityAndCaps() {
        let v = Vector(x: 30, y: 0)
        let a = PhysicsEngine.field(from: .zero, at: v, mass: 12000, range: 117)
        XCTAssertLessThan(a.x, 0)
        XCTAssertEqual(
            PhysicsEngine.field(from: .zero, at: v, mass: 24000, range: 117).length, 2 * a.length,
            accuracy: 1e-8)
        XCTAssertEqual(
            PhysicsEngine.field(from: .zero, at: v * 2, mass: 12000, range: 117).length, a.length / 4,
            accuracy: 1e-8)
        XCTAssertEqual(PhysicsEngine.field(from: .zero, at: .zero, mass: 1e16, range: 140), .zero)
        var f = Flight(position: .init(x: 19, y: 5), velocity: .zero, source: -1)
        _ = PhysicsEngine.advance(&f, planets: [source], hazards: [])
        XCTAssertLessThanOrEqual(f.velocity.length, PhysicsEngine.step * PhysicsEngine.maxAcceleration + 1e-10)
        f.velocity = Vector(x: 1e10, y: 2e10)
        _ = PhysicsEngine.advance(&f, planets: [], hazards: [])
        XCTAssertLessThanOrEqual(f.velocity.length, PhysicsEngine.maxSpeed + 1e-8)
    }

    func testAsteroidBlackHoleAndPlanetCollisions() {
        for hole in [false, true] {
            var f = Flight(position: .zero, velocity: .zero, source: 0)
            XCTAssertEqual(
                PhysicsEngine.advance(
                    &f, planets: [], hazards: [Hazard(center: .zero, radius: 14, isHole: hole)]),
                hole ? .singularity : .asteroid)
        }
        var f = Flight(position: .zero, velocity: .zero, source: 0)
        XCTAssertEqual(PhysicsEngine.advance(&f, planets: [source], hazards: []), .impact)
    }

    func testPredictionMatchesEveryLiveSample() throws {
        let path = try XCTUnwrap(LevelGenerator.route(from: source, to: dest, direction: 1, hazards: []))
        let p = try XCTUnwrap(path.points.first)
        let r = p - source.center
        var f = OrbitSystem.state(.init(planet: 0, angle: atan2(r.y, r.x), direction: 1), source)
        let forecast = TrajectoryPredictor.trace(
            f, planets: [source, dest], hazards: [], ticks: 360, stride: 1)
        var contact: Contact?
        for sample in forecast.points.dropFirst() {
            contact = PhysicsEngine.advance(&f, planets: [source, dest], hazards: [])
            XCTAssertEqual(sample, f.position)
        }
        XCTAssertEqual(forecast.contact, .capture(1))
        XCTAssertEqual(contact, forecast.contact)
    }

    func testFixedStepAndPauseGapClamp() {
        let config = RunConfig(mode: .endless, seed: 42)
        let a = GameEngine(config)
        let b = GameEngine(config)
        a.launch()
        b.launch()
        for _ in 0..<30 { a.advance(seconds: 1 / 60.0) }
        for _ in 0..<15 { b.advance(seconds: 1 / 30.0) }
        XCTAssertEqual(a.position, b.position)
        a.advance(seconds: 0.1)
        b.advance(seconds: 60)
        XCTAssertEqual(a.position, b.position)
    }

    func testSeededGenerationAndBothDirectionsAcross1000Segments() {
        var asteroidCount = 0
        var holeCount = 0
        for seed in 0..<40 {
            var a = LevelGenerator(seed: UInt64(seed))
            var b = LevelGenerator(seed: UInt64(seed))
            var p = source
            for _ in 0..<25 {
                let s = a.next(after: p)
                XCTAssertEqual(s, b.next(after: p))
                for direction in [-1.0, 1.0] {
                    XCTAssertNotNil(
                        LevelGenerator.route(from: p, to: s.planet, direction: direction, hazards: s.hazards))
                }
                asteroidCount += s.hazards.filter { !$0.isHole }.count
                holeCount += s.hazards.filter(\.isHole).count
                p = s.planet
            }
        }
        XCTAssertGreaterThan(asteroidCount, 0)
        XCTAssertGreaterThan(holeCount, 0)
    }

    func testDailyUTCAndStableMissionSeeds() {
        let midnight = Date(timeIntervalSince1970: 1_735_689_600)
        XCTAssertEqual(LevelGenerator.dailySeed(on: midnight), 20_250_101)
        XCTAssertEqual(LevelGenerator.dailySeed(on: midnight.addingTimeInterval(-1)), 20_241_231)
        XCTAssertEqual(
            RunConfig.make(.daily, date: midnight).seed,
            RunConfig.make(.daily, date: midnight.addingTimeInterval(86399)).seed)
        XCTAssertEqual(Set(Mission.all.map { RunConfig.make(.challenge, mission: $0).seed }).count, 15)
    }

    func pilot(_ e: GameEngine, transfers: Int? = nil) {
        for _ in 0..<20000 {
            if e.end != nil || transfers.map({ e.stats.transfers >= $0 }) == true { return }
            if let o = e.orbit, let a = e.planets.first(where: { $0.id == o.planet }),
                let b = e.planets.first(where: { $0.id == o.planet + 1 })
            {
                let delta = b.center - a.center
                let aligned = atan2(delta.y, delta.x) - o.direction * acos(a.orbitRadius / delta.length)
                if abs(atan2(sin(o.angle - aligned), cos(o.angle - aligned))) < 0.043 { e.launch() }
            }
            e.advance(seconds: 1 / 30.0)
            _ = e.drainEvents()
        }
        XCTFail("Flight did not reach its objective")
    }

    func testAllFifteenMissionsArePlayableAndRewardsAreUnique() {
        for mission in Mission.all {
            let e = GameEngine(.make(.challenge, mission: mission))
            pilot(e)
            XCTAssertEqual(e.end, .complete, mission.name)
            var p = Profile()
            let first = ProgressionSystem.record(e, in: &p)
            XCTAssertTrue(p.missions.contains(mission.id))
            let again = ProgressionSystem.record(e, in: &p)
            XCTAssertEqual(first - again, 8)
            XCTAssertEqual(p.bestScore, e.stats.score)
        }
    }

    func testDailyRewardAndTrainingRetry() {
        let training = GameEngine(.make(.training))
        training.finish(.lost)
        XCTAssertNil(training.end)
        XCTAssertNotNil(training.orbit)
        pilot(training)
        XCTAssertEqual(training.end, .complete)
        var p = Profile()
        ProgressionSystem.record(training, in: &p)
        XCTAssertTrue(p.trained)
        XCTAssertEqual(p.flights, 0)
        XCTAssertEqual(p.bank, 0)
        let e = GameEngine(.make(.daily, date: Date(timeIntervalSince1970: 1_735_689_600)))
        pilot(e)
        XCTAssertEqual(e.end, .complete)
        let first = ProgressionSystem.record(e, in: &p)
        let next = ProgressionSystem.record(e, in: &p)
        XCTAssertEqual(first - next, 20)
    }

    func testEndlessPrunesWorldAndScoresTransfers() {
        let e = GameEngine(.init(mode: .endless, seed: 745))
        pilot(e, transfers: 30)
        XCTAssertNil(e.end)
        XCTAssertEqual(e.stats.transfers, 30)
        XCTAssertGreaterThan(e.stats.distance, 6000)
        XCTAssertLessThanOrEqual(e.planets.count, 5)
        XCTAssertLessThanOrEqual(e.crystals.count, 10)
        XCTAssertLessThanOrEqual(e.hazards.count, 10)
        XCTAssertGreaterThan(e.stats.crystals, 0)
        XCTAssertGreaterThan(e.stats.bestCombo, 1)
        XCTAssertEqual(e.stats.score, e.stats.distance + 40 * e.stats.crystals + e.stats.transferPoints)
    }

    func testFuelDepletionAndLostSignal() {
        let e = GameEngine(.init(mode: .endless, seed: 13))
        for _ in 0..<1200 { e.advance(seconds: 0.1) }
        XCTAssertEqual(e.end, .fuel)
        XCTAssertEqual(e.fuel, 0)
        let away = GameEngine(.init(mode: .endless, seed: 13))
        for _ in 0..<37 { away.advance(seconds: 0.1) }
        away.launch()
        for _ in 0..<100 { away.advance(seconds: 0.1) }
        XCTAssertEqual(away.end, .lost)
    }

    func testCosmeticsAndScoreArithmetic() {
        var p = Profile()
        ProgressionSystem.equip(1, trail: false, profile: &p)
        XCTAssertEqual(p.ship, 0)
        XCTAssertEqual(p.owned, [0])
        p.bank = 30
        ProgressionSystem.equip(1, trail: false, profile: &p)
        ProgressionSystem.equip(1, trail: false, profile: &p)
        XCTAssertEqual(p.bank, 18)
        XCTAssertEqual(p.ship, 1)
        ProgressionSystem.equip(1, trail: true, profile: &p)
        XCTAssertEqual(p.bank, 8)
        XCTAssertEqual(p.trail, 1)
        XCTAssertEqual(
            RunStats(distance: 500, crystals: 3, transfers: 2, combo: 2, bestCombo: 2, transferPoints: 300)
                .score, 920)
    }

    func testLegacyPersistenceAndSwiftDataMigration() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let old = PersistenceService(file: url, useDatabase: false)
        var p = Profile()
        p.bank = 42
        p.owned = [0, 1]
        p.missions = [2]
        try old.save(p)
        XCTAssertEqual(old.load(), p)
        if #available(iOS 17, *) {
            let modern = PersistenceService(file: url, memoryOnly: true)
            XCTAssertEqual(modern.load(), p)
            XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
            p.bank = 55
            try modern.save(p)
            XCTAssertEqual(modern.load(), p)
        } else {
            try FileManager.default.removeItem(at: url)
        }
    }

    func testTrainingWellBendsFlightAndKeepsBothOrbitsReachable() throws {
        let engine = GameEngine(.make(.training))
        let second = engine.segments[2]
        let well = try XCTUnwrap(second.hazards.first(where: { $0.isHole }))
        let start = engine.segments[1].planet
        for direction in [-1.0, 1.0] {
            let path = try XCTUnwrap(
                LevelGenerator.route(from: start, to: second.planet, direction: direction, hazards: [well]))
            XCTAssertEqual(path.contact, .capture(second.planet.id))
        }
        let position = well.center + Vector(x: 36, y: 0)
        var flight = Flight(position: position, velocity: Vector(x: 0, y: 140), source: -1)
        for _ in 0..<18 { XCTAssertNil(PhysicsEngine.advance(&flight, planets: [], hazards: [well])) }
        XCTAssertLessThan(flight.velocity.x, -5)
        XCTAssertLessThan(flight.position.x, position.x)
    }

    func testHistoryRetainsTwentyMostRecentFlights() {
        var p = Profile()
        let engine = GameEngine(.init(mode: .endless, seed: 123))
        engine.advance(seconds: 0.1)
        engine.finish(.abort)
        for _ in 0..<24 { ProgressionSystem.record(engine, in: &p) }
        XCTAssertEqual(p.flights, 24)
        XCTAssertEqual(p.recent?.count, 20)
        XCTAssertEqual(Set((p.recent ?? []).map(\.id)).count, 20)
    }

    func testPhysicsAndPredictionThroughput() {
        let e = GameEngine(.init(mode: .endless, seed: 237))
        measure {
            var count = 0
            for _ in 0..<120 { count += e.prediction().points.count }
            XCTAssertGreaterThan(count, 120)
        }
    }
}
