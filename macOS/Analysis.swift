import Foundation

struct Analysis {
    let bpm: Int?
    let rate, channels: Int?

    // The first filter sees the decoded source before FFmpeg converts it to editor PCM.
    init(folder: URL, peaks: [Double]) {
        let graph = (try? String(contentsOf:folder.appendingPathComponent("source.txt"),encoding:.utf8)) ?? ""
        let lines = graph.split(whereSeparator: { $0.isNewline })
        func field(_ name: String) -> Int? {
            let prefix = "graphs.graph.0.filters.filter.0.filter_inputs.filter_input.0." + name + "=\""
            for line in lines where line.hasPrefix(prefix) && line.hasSuffix("\"") {
                if let n = Int(line.dropFirst(prefix.count).dropLast()), n > 0 { return n }
            }
            return nil
        }
        rate = field("sample_rate")
        channels = field("channels")
        bpm = Self.tempo(peaks)
    }
    var summary: String {
        var parts = [bpm.map { "≈\($0) BPM" } ?? "— BPM"]
        if let rate { parts.append("\(rate) " + tr("Гц","Hz")) }
        if let channels {
            parts.append(channels == 1 ? tr("Моно","Mono") : channels == 2 ? tr("Стерео","Stereo") : "\(channels) " + tr("кан.","ch"))
        }
        return parts.joined(separator:"  ·  ")
    }

    // Positive changes of the 10 ms peak envelope emphasize attacks. Correlate
    // them at one and two beat intervals to favor a regular pulse over subdivisions.
    static func tempo(_ peaks: [Double]) -> Int? {
        guard peaks.count >= 400 else { return nil }
        var onset = [Double](repeating:0,count:peaks.count)
        for i in 1..<peaks.count { onset[i] = max(0,peaks[i]-peaks[i-1]) }
        let energy = onset.reduce(0) { $0 + $1*$1 }
        let threshold = 0.1 * sqrt(energy / Double(onset.count))
        guard energy > 0.0001, onset.lazy.filter({ $0 > threshold }).prefix(4).count == 4 else { return nil }
        var corr = [Double](repeating:0,count:190)
        for lag in 30..<190 {
            var sum = 0.0
            for i in lag..<onset.count { sum += onset[i]*onset[i-lag] }
            corr[lag] = sum/energy
        }
        func smooth(_ k: Int) -> Double { corr[k] + 0.5*(corr[k-1]+corr[k+1]) }
        func score(_ k: Int) -> Double {
            smooth(k) + 0.55 * max(smooth(2*k),smooth(2*k-1),smooth(2*k+1))
        }
        let lags = 32...92
        var lag = lags.max { score($0) < score($1) }!
        // A fractional beat period may correlate more strongly every other beat.
        if lag >= 64 {
            let half = score(lag/2) >= score((lag+1)/2) ? lag/2 : (lag+1)/2
            if score(half) > 0.83*score(lag) { lag = half }
        }
        let best = score(lag)
        let mean = lags.reduce(0.0) { $0 + score($1) } / Double(lags.count)
        guard best > 0.28, best > mean*1.65 else { return nil }
        let a = score(lag-1), b = score(lag+1)
        let shift = min(0.5,max(-0.5,0.5*(b-a)/max(1e-9,2*best-a-b)))
        return Int((6000/(Double(lag)+shift)).rounded())
    }
}
