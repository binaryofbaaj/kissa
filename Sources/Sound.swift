#if canImport(AVFoundation)
import AVFoundation

// A soft rain made from filtered noise and the odd droplet. Nothing is recorded or downloaded.
final class RainSound {
    private let engine = AVAudioEngine()
    private var node: AVAudioSourceNode?
    private var level: Float = 0, target: Float = 0
    private var low: Float = 0, low2: Float = 0, drip: Float = 0, dripPitch: Float = 0, phase: Float = 0
    private var seed: UInt32 = 22222
    private(set) var playing = false

    private func random() -> Float { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return Float(seed) / Float(UInt32.max) * 2 - 1 }

    func set(intensity: Float) { target = intensity }

    func toggle() {
        if playing { engine.stop(); playing = false; return }
        if node == nil {
            let format = engine.outputNode.inputFormat(forBus: 0)
            let rate = Float(format.sampleRate)
            let n = AVAudioSourceNode { [unowned self] _, _, frames, buffers -> OSStatus in
                let list = UnsafeMutableAudioBufferListPointer(buffers)
                for f in 0..<Int(frames) {
                    level += (target - level) * 0.00005
                    let white = random()
                    low += (white - low) * 0.08          // gentle hiss
                    low2 += (low - low2) * 0.25
                    if random() > 0.9994 { drip = 0.25 + 0.2 * random(); dripPitch = 900 + 700 * random() }
                    phase += dripPitch / rate * 2 * .pi
                    drip *= 0.9985
                    let sample = (low2 * 0.55 + sin(phase) * drip * 0.12) * level * 0.5
                    for b in list { b.mData!.assumingMemoryBound(to: Float.self)[f] = sample }
                }
                return noErr
            }
            engine.attach(n)
            engine.connect(n, to: engine.mainMixerNode, format: AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 1))
            node = n
        }
        do { try engine.start(); playing = true } catch { playing = false }
    }
}
#else
// No AVFoundation here (Windows): the café stays quiet, and r does nothing.
final class RainSound {
    private(set) var playing = false
    func set(intensity: Float) {}
    func toggle() {}
}
#endif
