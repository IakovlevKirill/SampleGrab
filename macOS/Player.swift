import AVFoundation

// The preview mixer never touches the PCM used for export.
final class Player {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private var file: AVAudioFile?
    private var generation = 0
    private var region = 0..<0
    private var first = 0
    private var looping = true
    private var repeatSegments = false
    var playing: Bool { file != nil }
    var volume: Float = 0.8 { didSet { node.volume = volume } }
    init() { engine.attach(node) }
    func stop() {
        generation += 1
        node.stop()
        engine.stop()
        file = nil
    }
    func start(_ track: Track, range: Range<Int>, from position: Int, loop: Bool) throws {
        stop()
        let audio = try AVAudioFile(forReading: track.file)
        region = range
        first = range.contains(position) ? position : range.lowerBound
        looping = loop
        repeatSegments = loop
        // Very short loops can finish within a single render quantum.
        // Schedule those as one repeating buffer to keep them gapless.
        var shortLoop: AVAudioPCMBuffer?
        if loop && range.count <= 1000 {
            audio.framePosition = Int64(range.lowerBound)*44100/1000
            let count = min(audio.length,Int64(range.upperBound)*44100/1000) - audio.framePosition
            guard let buffer = AVAudioPCMBuffer(pcmFormat:audio.processingFormat,frameCapacity:AVAudioFrameCount(count)) else {
                throw Failure("Invalid PCM")
            }
            try audio.read(into:buffer)
            shortLoop = buffer
        }
        engine.connect(node,to:engine.mainMixerNode,format:audio.processingFormat)
        try engine.start()
        file = audio
        node.volume = volume
        if let shortLoop {
            repeatSegments = false
            if first != range.lowerBound { enqueue(from:first) }
            node.scheduleBuffer(shortLoop,at:nil,options:.loops)
        } else {
            enqueue(from:first)
            if loop { enqueue(from:range.lowerBound) }
        }
        node.play()
    }
    private func enqueue(from ms: Int) {
        guard let file else { return }
        let start = Int64(ms)*44100/1000, end = min(file.length,Int64(region.upperBound)*44100/1000)
        let id = generation
        node.scheduleSegment(file, startingFrame:start, frameCount:AVAudioFrameCount(end-start), at:nil,
                             completionCallbackType:.dataRendered) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.generation == id, self.repeatSegments else { return }
                self.enqueue(from:self.region.lowerBound)
            }
        }
    }
    func position() -> Int? {
        guard let render = node.lastRenderTime, let t = node.playerTime(forNodeTime:render) else { return first }
        let ms = first + Int(Double(t.sampleTime)*1000/t.sampleRate)
        if ms < region.upperBound { return ms }
        return looping ? region.lowerBound + (ms-region.upperBound)%region.count : nil
    }
}
