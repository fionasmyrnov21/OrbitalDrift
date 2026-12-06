import AVFoundation
import CoreHaptics
import UIKit

final class AudioService {
    private var players = [String: AVAudioPlayer]()
    private var active = false
    func play(_ name: String) {
        guard UserDefaults.standard.object(forKey: "sound") as? Bool ?? true else { return }
        if !active {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, options: [.mixWithOthers])
            try? session.setActive(true)
            active = true
        }
        if players[name] == nil {
            let notes: [Double]
            switch name {
            case "capture": notes = [440, 660, 880]
            case "crystal": notes = [1046, 1568]
            case "finish": notes = [260, 195, 130]
            case "launch": notes = [260, 380, 550]
            default: notes = [640]
            }
            players[name] = try? AVAudioPlayer(data: tone(notes))
            players[name]?.volume = 0.30
            players[name]?.prepareToPlay()
        }
        players[name]?.currentTime = 0
        players[name]?.play()
    }
    func suspend() {
        for p in players.values { p.stop() }
        if active {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            active = false
        }
    }
    private func tone(_ notes: [Double]) -> Data {
        let rate = 22050
        let n = 1400
        let length = notes.count * n * 2
        var data = Data()
        func ascii(_ s: String) { data.append(contentsOf: s.utf8) }
        func num<T: FixedWidthInteger>(_ x: T) {
            var v = x.littleEndian
            withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
        }
        ascii("RIFF")
        num(UInt32(length + 36))
        ascii("WAVEfmt ")
        num(UInt32(16))
        num(UInt16(1))
        num(UInt16(1))
        num(UInt32(rate))
        num(UInt32(rate * 2))
        num(UInt16(2))
        num(UInt16(16))
        ascii("data")
        num(UInt32(length))
        for note in notes {
            for i in 0..<n {
                let t = Double(i) / Double(rate)
                let env = min(1, Double(i) / 65) * pow(1 - Double(i) / Double(n), 1.6)
                num(Int16((sin(t * note * 2 * .pi) + 0.13 * sin(t * note * 4 * .pi)) * env * 15500))
            }
        }
        return data
    }
}

final class HapticService {
    private var engine: CHHapticEngine?
    func pulse(strong: Bool = false) {
        guard UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true else { return }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            do {
                if engine == nil { engine = try CHHapticEngine() }
                try engine?.start()
                let parameters = [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: strong ? 0.8 : 0.33),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.54),
                ]
                let pattern = try CHHapticPattern(
                    events: [
                        CHHapticEvent(eventType: .hapticTransient, parameters: parameters, relativeTime: 0)
                    ], parameters: [])
                try engine?.makePlayer(with: pattern).start(atTime: 0)
                return
            } catch { engine = nil }
        }
        UIImpactFeedbackGenerator(style: strong ? .medium : .light).impactOccurred()
    }
    func suspend() { engine?.stop(completionHandler: nil) }
}
