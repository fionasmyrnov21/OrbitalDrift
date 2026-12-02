import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Ink {
    var r: Int
    var g: Int
    var b: Int
    init(_ rgb: Int) {
        r = rgb >> 16 & 255
        g = rgb >> 8 & 255
        b = rgb & 255
    }
    init(_ r: Int, _ g: Int, _ b: Int) {
        self.r = r
        self.g = g
        self.b = b
    }
    func mix(_ other: Ink, _ amount: Double) -> Ink {
        let a = max(0, min(1, amount))
        return Ink(
            Int(Double(r) + (Double(other.r - r)) * a), Int(Double(g) + (Double(other.g - g)) * a),
            Int(Double(b) + (Double(other.b - b)) * a))
    }
}
func hash(_ x: Int, _ y: Int, _ seed: Int = 0) -> Double {
    var n = UInt32(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ seed &* 263167)
    n = (n ^ (n >> 13)) &* 1_274_126_177
    return Double(n ^ (n >> 16)) / Double(UInt32.max)
}
func noise(_ x: Double, _ y: Double, _ s: Int) -> Double {
    let a = Int(floor(x))
    let b = Int(floor(y))
    var u = x - floor(x)
    var v = y - floor(y)
    u = u * u * (3 - 2 * u)
    v = v * v * (3 - 2 * v)
    let top = hash(a, b, s) * (1 - u) + hash(a + 1, b, s) * u
    let bottom = hash(a, b + 1, s) * (1 - u) + hash(a + 1, b + 1, s) * u
    return top * (1 - v) + bottom * v
}
struct Raster {
    let w: Int
    let h: Int
    var data: [UInt8]
    init(_ w: Int, _ h: Int) {
        self.w = w
        self.h = h
        data = Array(repeating: 0, count: w * h * 4)
    }
    mutating func put(_ x: Int, _ y: Int, _ c: Ink, _ alpha: Int = 255) {
        guard x >= 0, x < w, y >= 0, y < h else { return }
        let i = (y * w + x) * 4
        data[i] = UInt8(clamping: c.r)
        data[i + 1] = UInt8(clamping: c.g)
        data[i + 2] = UInt8(clamping: c.b)
        data[i + 3] = UInt8(clamping: alpha)
    }
    mutating func line(_ x: Int, _ y: Int, _ x2: Int, _ y2: Int, _ color: Ink) {
        let n = max(1, max(abs(x2 - x), abs(y2 - y)))
        for i in 0...n { put(x + (x2 - x) * i / n, y + (y2 - y) * i / n, color) }
    }
    mutating func poly(_ points: [(Int, Int)], _ c: Ink) {
        for y in (points.map { $0.1 }.min()!)...(points.map { $0.1 }.max()!) {
            var intersections = [Double]()
            for i in points.indices {
                let a = points[i]
                let b = points[(i + 1) % points.count]
                let scan = Double(y) + 0.5
                if (Double(a.1) > scan) != (Double(b.1) > scan) {
                    intersections.append(
                        Double(a.0) + (scan - Double(a.1)) * Double(b.0 - a.0) / Double(b.1 - a.1))
                }
            }
            intersections.sort()
            for i in stride(from: 0, to: intersections.count - 1, by: 2) {
                let l = Int(ceil(intersections[i]))
                let r = Int(floor(intersections[i + 1]))
                if l <= r { for x in l...r { put(x, y, c) } }
            }
        }
    }
    mutating func stamp(_ img: Raster, _ cx: Double, _ cy: Double, _ scale: Double, _ tilt: Double = 0) {
        let cs = cos(tilt)
        let sn = sin(tilt)
        let d = Int(hypot(Double(img.w), Double(img.h)) * scale / 2) + 1
        for y in max(0, Int(cy) - d)..<min(h, Int(cy) + d + 1) {
            for x in max(0, Int(cx) - d)..<min(w, Int(cx) + d + 1) {
                let dx = (Double(x) - cx) / scale
                let dy = (Double(y) - cy) / scale
                let xx = Int(floor(dx * cs + dy * sn + Double(img.w) / 2))
                let yy = Int(floor(-dx * sn + dy * cs + Double(img.h) / 2))
                guard xx >= 0, xx < img.w, yy >= 0, yy < img.h else { continue }
                let i = (yy * img.w + xx) * 4
                if img.data[i + 3] > 100 {
                    put(x, y, Ink(Int(img.data[i]), Int(img.data[i + 1]), Int(img.data[i + 2])))
                }
            }
        }
    }
    func save(_ path: String, opaque: Bool = false) {
        let provider = CGDataProvider(data: Data(data) as CFData)!
        let image = CGImage(
            width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: (opaque ? CGImageAlphaInfo.noneSkipLast : .last).rawValue),
            provider: provider, decode: nil,
            shouldInterpolate: false, intent: .defaultIntent)!
        let dest = CGImageDestinationCreateWithURL(
            URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }
}
let palettes = [
    [0x100e2f, 0x222253, 0x314d83, 0x347ba1, 0x48a8bf, 0x6ccbd3, 0xa0e5e0, 0xe6f8e6],
    [0x160f31, 0x302052, 0x523378, 0x80529f, 0xa274ba, 0xca92cc, 0xe8c2e0, 0xffe6ef],
    [0x211329, 0x482337, 0x79374b, 0xb35a61, 0xd58172, 0xf5b18a, 0xffdcad, 0xffedd7],
    [0x0e1731, 0x1d325e, 0x334a90, 0x526ab7, 0x638cca, 0x92bde7, 0xb8dcf3, 0xe1f5ff],
    [0x091b25, 0x14413d, 0x29605b, 0x40877b, 0x62a693, 0x88c8ae, 0xb6e5c4, 0xe5f5d2],
    [0x1d1029, 0x3f2044, 0x73335e, 0xa45085, 0xc5779f, 0xe8a1b7, 0xf6c7d0, 0xffe8dd],
].map { $0.map { Ink($0) } }
func globe(_ style: Int, _ ringed: Bool, _ radius: Int = 62) -> Raster {
    let p = palettes[style % 6]
    let r = Double(radius)
    let width = ringed ? radius * 4 : radius * 2 + 4
    var im = Raster(width, radius * 2 + 8)
    let cx = Double(im.w) / 2
    let cy = Double(im.h) / 2
    func ring(_ front: Bool, _ x: Double, _ y: Double) -> Ink? {
        let tilt = -0.30
        let u = x * cos(tilt) + y * sin(tilt)
        let v = -x * sin(tilt) + y * cos(tilt)
        guard (v > 0) == front else { return nil }
        let a = hypot(u, v / 0.225) / r
        guard a > 1.18, a < 1.91, !(1.46...1.49).contains(a), !(1.81...1.86).contains(a) else { return nil }
        let bright = 0.56 + 0.22 * sin(a * 89) + 0.11 * cos(a * 184) + (u < 0 ? 0.13 : -0.06)
        let val = max(0, min(6, Int(bright * 6)))
        let rings = [0x30264b, 0x544575, 0x83709c, 0xa397c1, 0xc6bcd6, 0xe5d7de, 0xffeddf].map { Ink($0) }
        return rings[val]
    }
    for y in 0..<im.h {
        for x in 0..<im.w {
            let dx = Double(x) - cx
            let dy = Double(y) - cy
            let nx = dx / r
            let ny = dy / r
            let rr = nx * nx + ny * ny
            if ringed, let c = ring(false, dx, dy) { im.put(x, y, c) }
            if rr <= 1 {
                let nz = sqrt(max(0, 1 - rr))
                let lon = atan2(nx, nz)
                let lat = asin(ny)
                let eddy =
                    noise(lon * 2 + 7, lat * 4 + 9, style) * 0.32 + noise(lon * 6, lat * 8, style + 14) * 0.11
                let v = lat + nx * 0.24 + (1 - nz) * 0.36 + eddy
                let stripes = sin(v * 21) + 0.54 * sin(v * 49 + 1) + 0.29 * sin(v * 88)
                let light = -nx * 0.43 - ny * 0.59 + nz * 0.54
                let dither = ((x + y) % 2 == 0 ? 0.11 : -0.11) + hash(x, y, style) * 0.11
                var value = 1.35 + light * 3.8 + stripes * 0.75 + dither
                if rr > 0.95 && nx + ny < -0.28 { value += 1.35 }
                if rr > 0.97 && nx + ny > 0.58 { value = max(value, 2) }
                im.put(x, y, p[max(0, min(7, Int(value.rounded())))])
            }
            if ringed, let c = ring(true, dx, dy) { im.put(x, y, c) }
        }
    }
    return im
}
let accents = [0xfb9275, 0xc28bff, 0xffc859, 0x87f3ad, 0xf578aa, 0x69c7ff, 0xb8a5ff, 0xef8753, 0x77f0e2].map {
    Ink($0)
}
func craft(_ id: Int) -> Raster {
    var im = Raster(88, 66)
    let dark = Ink(0x12182c)
    let shadow = Ink(0x343959)
    let mid = Ink(0x687494)
    let metal = Ink(0xa6b7c8)
    let white = Ink(0xe4f0e5)
    let accent = accents[id]
    let tip = 82 - id % 3 * 3
    let tail = 12 + id % 3 * 2
    for side in [-1, 1] {
        func p(_ x: Int, _ y: Int) -> (Int, Int) { (x, 33 + side * y) }
        let wing = 27 - id % 4 * 2
        let sweep = 11 + (id * 7) % 23
        im.poly([p(62, 3), p(48, 10), p(sweep, wing), p(6, wing + 1), p(14, 14), p(tail, 6)], dark)
        im.poly(
            [p(56, 5), p(42, 12), p(sweep, wing - 2), p(9, wing - 1), p(17, 14), p(29, 8)],
            side < 0 ? metal : mid)
        im.poly([p(44, 11), p(sweep, wing - 3), p(11, wing - 2), p(16, wing - 7)], white)
        im.poly([p(38, 12), p(32, 16), p(16, wing - 5), p(19, wing - 9)], accent)
        im.poly([p(26, 8), p(23, 16), p(5, 18), p(3, 13), p(8, 10)], shadow)
        im.poly([p(27, 8), p(20, 12), p(5, 14), p(7, 11)], metal)
        im.line(3, 33 + side * 13, 3, 33 + side * 16, Ink(0xffbb8b))
        im.poly([p(tip, 0), p(61, 5), p(36, 9), p(11, 8), p(8, 3), p(13, 0)], side < 0 ? white : mid)
        im.poly([p(68, 1), p(56, 4), p(35, 7), p(19, 7), p(24, 5), p(52, 2)], side < 0 ? metal : shadow)
    }
    im.poly([(40, 30), (52, 28), (65, 31), (61, 34), (44, 35), (36, 33)], dark)
    im.poly([(43, 30), (52, 29), (60, 31), (50, 32), (39, 33)], Ink(0x51b5c7))
    im.line(45, 30, 53, 29, Ink(0xb7f8e3))
    im.poly([(12, 29), (29, 27), (43, 30), (36, 32), (15, 33)], accent)
    im.poly([(13, 33), (28, 33), (22, 37), (10, 37)], shadow)
    im.line(12, 31, 20, 30, white)
    im.line(10, 32, 10, 35, Ink(0xfbb36e))
    return im
}
func space(_ w: Int, _ h: Int, _ seed: Int) -> Raster {
    var im = Raster(w, h)
    for y in 0..<h {
        for x in 0..<w {
            let xx = Double(x) / Double(w)
            let yy = Double(y) / Double(h)
            let cloud =
                noise(xx * 3.5, yy * 4, seed) * 0.59 + noise(xx * 8, yy * 11, seed + 7) * 0.30 + noise(
                    xx * 19, yy * 26, seed + 3) * 0.11
            let band = max(0, 1 - abs(yy - (0.84 - xx * 0.57)) * 2.4)
            let dust = max(0, (cloud - 0.31) * band)
            let grain = hash(x, y, seed + 7) * 0.024
            let seamless = seed == 71 ? min(1, min(yy, 1 - yy) * 8) : 1
            let density = min(1, dust + grain)
            var c = Ink(0x080c1c).mix(Ink(0x24274b), yy * 0.61 * seamless).mix(
                Ink(0x654078), density * 1.12 * seamless)
            if hash(x, y, seed) > 0.995 { c = c.mix(Ink(0xe0daea), hash(x + 9, y, seed) * 0.76 + 0.14) }
            im.put(x, y, c)
        }
    }
    for i in 0..<max(4, w / 18) {
        let x = Int(hash(i, 3, seed) * Double(w))
        let y = Int(hash(i, 9, seed) * Double(h))
        let s = i % 3 == 0 ? 3 : 1
        let hi = Ink(i % 3 == 0 ? 0xc3e5e2 : 0xaaa2c9)
        im.line(x - s, y, x + s, y, Ink(0x635e83))
        im.line(x, y - s, x, y + s, Ink(0x746e94))
        im.put(x, y, hi)
    }
    return im
}
func mountains(_ im: inout Raster, _ baseline: Double, _ amplitude: Double, _ layer: Int) {
    let tones = [
        [0x34305c, 0x453c73, 0x5d5287, 0x787093], [0x212443, 0x303451, 0x50456c, 0x796080],
        [0x101524, 0x1c2034, 0x30283f, 0x514258],
    ][layer].map { Ink($0) }
    var peaks = [(Int, Int)]()
    var x = -24
    while x < im.w + 35 {
        let n = peaks.count
        let y = Int(baseline - amplitude * (hash(n, 4, layer) * 0.54 + (n % 2 == 0 ? 0.45 : 0)))
        peaks.append((x, y))
        x += 9 + Int(hash(n, 8, layer) * 28)
    }
    for i in 0..<(peaks.count - 1) {
        let a = peaks[i]
        let b = peaks[i + 1]
        for x in max(0, a.0)..<max(max(0, a.0), min(im.w, b.0)) {
            let u = Double(x - a.0) / Double(b.0 - a.0)
            let edge = Int(Double(a.1) + Double(b.1 - a.1) * u + (noise(Double(x) * 0.4, 1, layer) - 0.5) * 3)
            for y in min(im.h, max(0, edge))..<im.h {
                let depth = Double(y - edge)
                let vein = noise(Double(x) * 0.14 + depth * 0.23, depth * 0.09, layer)
                let lit = b.1 < a.1
                let level = (lit ? 1.15 : 0.22) + vein * 0.95 - depth / 38 + ((lit && depth < 2) ? 1.4 : 0)
                im.put(x, y, tones[max(0, min(3, Int(level.rounded())))])
            }
        }
    }
}
let catalog = "Orbital Drift/Assets.xcassets"
func publish(_ im: Raster, _ name: String) {
    let dir = catalog + "/" + name + ".imageset"
    try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    im.save(dir + "/art.png")
    try! #"{"images":[{"filename":"art.png","idiom":"universal"}],"info":{"author":"xcode","version":1}}"#
        .write(toFile: dir + "/Contents.json", atomically: true, encoding: .utf8)
}
var hero = space(320, 270, 27)
hero.stamp(globe(1, false, 10), 166, 51, 0.65)
hero.stamp(globe(0, true, 50), 236, 84, 0.92)
mountains(&hero, 250, 51, 0)
mountains(&hero, 268, 42, 1)
mountains(&hero, 286, 38, 2)
let heading = -0.42
for i in 0..<108 {
    let t = Double(i) / 108
    let x = 124 - Double(i) * cos(heading)
    let y = 171 - Double(i) * sin(heading)
    let width = Int((1 - t) * 3.1)
    if i < 66 || i % 6 < 3 {
        for j in -width...width {
            hero.put(
                Int(x), Int(y) + j,
                Ink(0xffe1ae).mix(Ink(0xfa856d), t * 2 + Double(abs(j)) * 0.2).mix(Ink(0x584166), t * t))
        }
    }
}
hero.stamp(craft(0), 151, 159, 0.96, heading)
publish(hero, "sectorHero")
for i in 0..<6 { publish(globe(i, false), "planet" + String(i)) }
for i in 0..<9 { publish(craft(i), "ship" + String(i)) }
for i in 0..<4 {
    var im = space(190, 95, 13 + i * 19)
    if i == 0 { im.stamp(globe(0, true, 30), 119, 45, 1.08) }
    if i == 1 {
        im.stamp(globe(1, false, 26), 115, 43, 1)
        im.stamp(globe(2, false, 12), 152, 61, 1)
    }
    if i == 2 {
        im.stamp(globe(2, false, 37), 136, 80, 1.3)
        im.stamp(craft(0), 96, 35, 0.50, -0.45)
    }
    if i == 3 { im.stamp(globe(3, true, 30), 125, 47, 1.1) }
    publish(im, "mode" + String(i))
}
publish(space(256, 416, 71), "deepSpace")
var icon = space(256, 256, 7)
icon.stamp(globe(0, true, 57), 174, 74, 0.96)
icon.stamp(craft(0), 117, 148, 2.1, -0.65)
var big = Raster(1024, 1024)
big.stamp(icon, 512, 512, 4)
let appIcon = catalog + "/AppIcon.appiconset"
big.save(appIcon + "/Icon.png", opaque: true)
try!
    #"{"images":[{"filename":"Icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}"#
    .write(toFile: appIcon + "/Contents.json", atomically: true, encoding: .utf8)
