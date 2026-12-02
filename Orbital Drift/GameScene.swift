import SpriteKit
import UIKit

extension Vector {
    fileprivate var point: CGPoint { CGPoint(x: x, y: y) }
}
extension UIColor {
    fileprivate convenience init(rgb: Int, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
    }
}

final class GameScene: SKScene {
    let simulation: GameEngine
    var onHUD: ((Forecast) -> Void)?
    var onEvents: (([GameEvent]) -> Void)?
    var forecastEnabled = true
    let world = SKNode()
    private let ship: SKSpriteNode
    private let path = SKShapeNode()
    private let exhaust = SKEmitterNode()
    private let tail = SKShapeNode()
    private var tailPoints = [CGPoint]()
    private var tiles = [SKSpriteNode]()
    private var bodies = [Int: SKNode]()
    private var gems = [Int: SKNode]()
    private var dust = [(SKNode, CGFloat, CGFloat)]()
    private var wells = [Vector]()
    private var lastTime: Double?
    private var lastHUD = -1.0
    private var elapsed = 0.0
    private var frameCount = 0
    private var frames = [Double]()
    private let measure = ProcessInfo.processInfo.arguments.contains("-measure-frames")
    private var cameraY = 0.0
    private var cameraX = 0.0
    private var forecast = Forecast()
    private var traceColor: UIColor
    private var lastTrailTime = 0.0
    var running = true {
        didSet {
            lastTime = nil
            isPaused = !running
            view?.isPaused = !running
        }
    }

    init(engine: GameEngine, shipID: Int, trailID: Int) {
        simulation = engine
        let texture = SKTexture(imageNamed: "ship" + String(shipID))
        texture.filteringMode = .nearest
        ship = SKSpriteNode(texture: texture, size: CGSize(width: 31, height: 23.25))
        traceColor = UIColor(rgb: [0x74f4d0, 0xba9aff, 0xffaf75, 0x79cfff][trailID])
        super.init(size: CGSize(width: 428, height: 926))
        scaleMode = .resizeFill
        backgroundColor = UIColor(rgb: 0x090d1c)
    }
    required init?(coder: NSCoder) { nil }

    override func didMove(to view: SKView) {
        guard world.parent == nil else { return }
        view.preferredFramesPerSecond = 60
        view.ignoresSiblingOrder = true
        for _ in 0..<3 {
            let node = SKSpriteNode(imageNamed: "deepSpace")
            node.texture?.filteringMode = .nearest
            node.anchorPoint = .zero
            node.zPosition = -10
            addChild(node)
            tiles.append(node)
        }
        var rng = SeededRandom(state: 101)
        for i in 0..<38 {
            let n = SKSpriteNode(
                color: UIColor(rgb: i % 4 == 0 ? 0xb9add9 : 0x7d99b3, alpha: 0.6),
                size: CGSize(width: i % 4 == 0 ? 2 : 1, height: 1))
            n.zPosition = -5
            addChild(n)
            dust.append((n, rng.next(), rng.next()))
        }
        addChild(world)
        path.lineWidth = 1.6
        path.zPosition = 3
        world.addChild(path)
        tail.strokeColor = traceColor.withAlphaComponent(0.65)
        tail.lineWidth = 2.4
        tail.zPosition = 4
        world.addChild(tail)
        ship.zPosition = 7
        world.addChild(ship)
        exhaust.particleBirthRate = 36
        exhaust.particleLifetime = 0.48
        exhaust.particleScale = 1
        exhaust.particleSize = CGSize(width: 2.5, height: 2.5)
        exhaust.particleScaleSpeed = -1.4
        exhaust.particleAlphaSpeed = -1.8
        exhaust.particleColor = traceColor
        exhaust.particleColorBlendFactor = 1
        exhaust.emissionAngle = .pi
        exhaust.emissionAngleRange = 0.36
        exhaust.particleSpeed = 24
        exhaust.particleSpeedRange = 14
        exhaust.targetNode = world
        exhaust.position.x = -11
        ship.addChild(exhaust)
        syncWorld()
        cameraY = simulation.position.y
        render(0)
    }

    private func ring(_ r: Double, _ color: UIColor, _ width: CGFloat, dashed: Bool = false) -> SKShapeNode {
        let p = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r), transform: nil)
        let n = SKShapeNode(path: dashed ? p.copy(dashingWithPhase: 0, lengths: [2, 5]) : p)
        n.strokeColor = color
        n.lineWidth = width
        n.isAntialiased = true
        return n
    }

    private func createBody(_ s: Segment) -> SKNode {
        let n = SKNode()
        let p = s.planet
        n.position = p.center.point
        let color = UIColor(rgb: [0x78dfd7, 0xc799e8, 0xf5ab85, 0x8dbaff, 0x88d7b1, 0xef95c5][p.style])
        let aura = ring(p.radius + 1, color.withAlphaComponent(0.28), 1)
        aura.glowWidth = 4
        n.addChild(aura)
        let body = SKSpriteNode(imageNamed: "planet" + String(p.style))
        body.texture?.filteringMode = .nearest
        body.size = CGSize(width: p.radius * 2.08, height: p.radius * 2.14)
        n.addChild(body)
        n.addChild(ring(p.orbitRadius, color.withAlphaComponent(0.65), 0.85))
        n.addChild(ring(p.orbitRadius + 4.5, color.withAlphaComponent(0.39), 0.7, dashed: true))
        for i in 0..<4 {
            let dot = SKSpriteNode(color: color, size: CGSize(width: 3, height: 3))
            let angle = Double(i) * Double.pi / 2
            dot.position = CGPoint(x: cos(angle) * p.orbitRadius, y: sin(angle) * p.orbitRadius)
            n.addChild(dot)
        }
        let label = SKLabelNode(fontNamed: "Menlo")
        let names = ["LYRA", "VEYRA", "SOL", "CIRRUS", "ARCADIA", "NIX"]
        label.text = String(format: "%02d", p.id + 1) + " / " + names[p.style]
        label.fontSize = 7.5
        label.fontColor = color.withAlphaComponent(0.85)
        label.position = CGPoint(x: 0, y: -p.orbitRadius - 18)
        n.addChild(label)
        for (i, h) in s.hazards.enumerated() {
            let hnode = SKNode()
            hnode.position = (h.center - p.center).point
            if h.isHole {
                for j in 0..<4 {
                    let spiral = CGMutablePath()
                    for k in 0...45 {
                        let t = Double(k) / 45
                        let a = t * 3.4 + Double(j) * Double.pi / 2
                        let r = h.radius * (1 + t * 1.7)
                        let pt = CGPoint(x: cos(a) * r, y: sin(a) * r * 0.72)
                        if k == 0 { spiral.move(to: pt) } else { spiral.addLine(to: pt) }
                    }
                    let l = SKShapeNode(path: spiral)
                    l.strokeColor = UIColor(rgb: 0xbb78ef, alpha: 0.65)
                    l.lineWidth = 1.5
                    l.glowWidth = 1.1
                    hnode.addChild(l)
                }
                let hole = SKShapeNode(circleOfRadius: h.radius)
                hole.fillColor = .black
                hole.strokeColor = UIColor(rgb: 0xf2a7fa)
                hnode.addChild(hole)
                hnode.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 7)))
            } else {
                let rock = CGMutablePath()
                for j in 0..<10 {
                    let a = Double(j) * Double.pi / 5
                    let r = h.radius * (j.isMultiple(of: 2) ? 1 : 0.79)
                    let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
                    if j == 0 { rock.move(to: pt) } else { rock.addLine(to: pt) }
                }
                rock.closeSubpath()
                let node = SKShapeNode(path: rock)
                node.fillColor = UIColor(rgb: 0x59415b)
                node.strokeColor = UIColor(rgb: 0xc39799)
                node.lineWidth = 1.4
                let chip = SKShapeNode(ellipseOf: CGSize(width: h.radius * 0.66, height: h.radius * 0.43))
                chip.position = CGPoint(x: -2, y: 3)
                chip.fillColor = UIColor(rgb: 0x362b45)
                chip.strokeColor = UIColor(rgb: 0x826173)
                node.addChild(chip)
                hnode.addChild(node)
                hnode.run(.repeatForever(.rotate(byAngle: i == 0 ? .pi : -.pi, duration: 6.5)))
            }
            n.addChild(hnode)
        }
        return n
    }

    private func syncWorld() {
        wells = simulation.hazards.filter(\.isHole).map(\.center)
        for id in Array(bodies.keys) where !simulation.planets.contains(where: { $0.id == id }) {
            bodies.removeValue(forKey: id)?.removeFromParent()
        }
        for s in simulation.segments where bodies[s.planet.id] == nil {
            let node = createBody(s)
            bodies[s.planet.id] = node
            world.addChild(node)
        }
        for id in Array(gems.keys) where !simulation.crystals.contains(where: { $0.id == id }) {
            gems.removeValue(forKey: id)?.removeFromParent()
        }
        for g in simulation.crystals where gems[g.id] == nil {
            let diamond = CGMutablePath()
            diamond.move(to: CGPoint(x: 0, y: 8))
            diamond.addLine(to: CGPoint(x: 4.7, y: 0))
            diamond.addLine(to: CGPoint(x: 0, y: -8))
            diamond.addLine(to: CGPoint(x: -4.7, y: 0))
            diamond.closeSubpath()
            let n = SKShapeNode(path: diamond)
            n.fillColor = UIColor(rgb: 0xf4ad71)
            n.strokeColor = UIColor(rgb: 0xffe6a8)
            n.lineWidth = 1
            n.glowWidth = 1.6
            n.position = g.center.point
            n.zPosition = 2
            let shine = SKSpriteNode(color: UIColor(rgb: 0xfff2c8), size: CGSize(width: 1, height: 7))
            shine.position.x = -1
            n.addChild(shine)
            n.run(
                .repeatForever(
                    .sequence([.fadeAlpha(to: 0.65, duration: 0.75), .fadeAlpha(to: 1, duration: 0.75)])))
            world.addChild(n)
            gems[g.id] = n
        }
    }

    func releaseShip() {
        guard running else { return }
        simulation.launch()
        lastHUD = -1
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { releaseShip() }
    override func update(_ currentTime: TimeInterval) {
        guard running, simulation.end == nil else {
            lastTime = nil
            return
        }
        let dt = lastTime.map { currentTime - $0 } ?? 0
        lastTime = currentTime
        elapsed += min(dt, 0.1)
        simulation.advance(seconds: dt)
        let events = simulation.drainEvents()
        if !events.isEmpty {
            syncWorld()
            if events.contains(.crystal) || events.contains(.capture) {
                let spark = SKEmitterNode()
                spark.position = simulation.position.point
                spark.zPosition = 6
                spark.particleBirthRate = 150
                spark.numParticlesToEmit = 15
                spark.particleLifetime = 0.45
                spark.particleSize = CGSize(width: 2.8, height: 2.8)
                spark.particleColor = UIColor(rgb: events.contains(.crystal) ? 0xffca83 : 0x8af6ca)
                spark.emissionAngleRange = .pi * 2
                spark.particleSpeed = 39
                spark.particleSpeedRange = 24
                spark.particleAlphaSpeed = -2
                world.addChild(spark)
                spark.run(.sequence([.wait(forDuration: 0.65), .removeFromParent()]))
            }
            lastHUD = -1
            onEvents?(events)
        }
        render(dt)
        if measure && dt > 0 {
            frameCount += 1
            if frameCount > 60 && frames.count < 300 {
                frames.append(dt)
                if frames.count == 300 {
                    let values = frames.sorted()
                    func countNodes(_ node: SKNode) -> Int {
                        1 + node.children.reduce(0) { $0 + countNodes($1) }
                    }
                    let report: [String: Any] = [
                        "frames": 300, "fps": 300 / frames.reduce(0, +), "medianMs": values[150] * 1000,
                        "p95Ms": values[284] * 1000, "maxMs": values.last! * 1000,
                        "sceneNodeCount": countNodes(self), "seed": String(simulation.config.seed),
                    ]
                    if let data = try? JSONSerialization.data(withJSONObject: report) {
                        try? data.write(
                            to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(
                                "orbital-frames.json"))
                    }
                }
            }
        }
    }
    private func render(_ dt: Double) {
        let p = simulation.position
        let smooth = 1 - exp(-max(0, dt) * 4)
        let orbitCenter = simulation.orbit.flatMap { orbit in
            simulation.planets.first { $0.id == orbit.planet }?.center
        }
        let focusY = orbitCenter.map { $0.y + (p.y - $0.y) * 0.16 } ?? p.y
        cameraY += (focusY - cameraY) * smooth
        cameraX += (p.x * 0.28 - cameraX) * smooth
        let scale = size.width / 373
        world.setScale(scale)
        world.position = CGPoint(x: size.width * 0.5 - cameraX * scale, y: size.height * 0.32 - cameraY * scale)
        let height = size.width * 1.625
        let offset = (cameraY * 0.11).truncatingRemainder(dividingBy: height)
        for (i, t) in tiles.enumerated() {
            t.size = CGSize(width: size.width, height: height + 1)
            t.position = CGPoint(x: 0, y: CGFloat(i) * height - offset - (offset < 0 ? height : 0))
        }
        let lensCenters = wells.map {
            CGPoint(x: $0.x * scale + world.position.x, y: $0.y * scale + world.position.y)
        }
        for (i, star) in dust.enumerated() {
            let v = star.2 * size.height - cameraY * (i % 2 == 0 ? 0.25 : 0.43)
            var apparent = CGPoint(
                x: star.1 * size.width - cameraX * 0.15,
                y: (v.truncatingRemainder(dividingBy: size.height) + size.height).truncatingRemainder(
                    dividingBy: size.height))
            var stretch = 1.0
            var angle = 0.0
            for lens in lensCenters {
                let dx = apparent.x - lens.x
                let dy = apparent.y - lens.y
                let distance = hypot(dx, dy)
                let reach = 88 * scale
                if distance > 0.1 && distance < reach {
                    let bend = pow(1 - distance / reach, 2)
                    apparent.x += (dx - dy * 0.55) * bend
                    apparent.y += (dy + dx * 0.55) * bend
                    stretch = 1 + 6 * bend
                    angle = atan2(dy, dx) + .pi / 2
                }
            }
            star.0.position = apparent
            star.0.xScale = stretch
            star.0.zRotation = angle
        }
        ship.position = p.point
        ship.zRotation = atan2(simulation.flight.velocity.y, simulation.flight.velocity.x)
        if elapsed - lastTrailTime > 0.032 {
            if let last = tailPoints.last, hypot(last.x - p.x, last.y - p.y) > 30 { tailPoints.removeAll() }
            tailPoints.append(p.point)
            if tailPoints.count > 18 { tailPoints.removeFirst() }
            let line = CGMutablePath()
            line.addLines(between: tailPoints)
            tail.path = line
            lastTrailTime = elapsed
        }
        if elapsed - lastHUD > 0.075 || lastHUD < 0 {
            lastHUD = elapsed
            forecast = simulation.prediction()
            let aligned: Bool
            if case .capture(let id) = forecast.contact {
                aligned = id > simulation.flight.source
            } else {
                aligned = false
            }
            path.strokeColor = UIColor(rgb: aligned ? 0x7effcc : 0xb5b7df, alpha: aligned ? 0.92 : 0.57)
            let bez = CGMutablePath()
            bez.addLines(between: forecast.points.map(\.point))
            path.path = bez.copy(dashingWithPhase: 0, lengths: [2.2, 6.6])
            path.isHidden = !forecastEnabled && !simulation.isTraining
            onHUD?(forecast)
        }
    }
}
