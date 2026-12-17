import Foundation
import AVFoundation
import CFNetwork

#if TEST
let ru = Locale.preferredLanguages.first?.hasPrefix("ru") == true
#else
let ru = (UserDefaults.standard.string(forKey:"language") ?? Locale.preferredLanguages.first ?? "en").hasPrefix("ru")
#endif
func tr(_ russian: String, _ english: String) -> String { ru ? russian : english }
struct Failure: LocalizedError {
    let message: String
    init(_ text: String) { message = text }
    var errorDescription: String? { message }
}
func stamp(_ t: Int) -> String {
    String(format: "%02d:%02d.%03d", t / 60000, t / 1000 % 60, t % 1000)
}
func milliseconds(_ input: String) -> Int? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
    guard text.range(of: #"^(?:[0-9]{1,3}:)?[0-9]{1,4}(?:\.[0-9]{1,3})?$"#, options: .regularExpression) != nil else { return nil }
    let parts = text.components(separatedBy: ":")
    guard let seconds = Double(parts.last!) else { return nil }
    if parts.count == 2 && seconds >= 60 { return nil }
    return (parts.count == 2 ? Int(parts[0])! * 60000 : 0) + Int((seconds * 1000).rounded())
}

func sourceLink(_ input: String) throws -> URL {
    let bad = Failure(tr("Нужна ссылка на ролик YouTube, TikTok или трек SoundCloud.", "Enter a YouTube, TikTok or SoundCloud URL."))
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard text.rangeOfCharacter(from: .whitespacesAndNewlines) == nil, !text.contains("\\"),
          let url = URL(string: text.contains("://") ? text : "https://" + text),
          ["https","http"].contains(url.scheme?.lowercased()), url.user == nil, url.password == nil, url.port == nil,
          let host = url.host?.lowercased() else { throw bad }
    let path = url.pathComponents.dropFirst()
    let video = { (s: String?) in s?.range(of: #"^[a-zA-Z0-9_-]{11}$"#, options: .regularExpression) != nil }
    switch host {
    case "www.youtube.com","m.youtube.com","music.youtube.com","youtube.com":
        let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "v" })?.value
        if url.path == "/watch" && video(id) { return url }
        if path.count == 2 && ["shorts","embed","live"].contains(path.first!) && video(path.last) { return url }
    case "tiktok.com", "www.tiktok.com", "m.tiktok.com", "vm.tiktok.com", "vt.tiktok.com":
        let short = host == "vm.tiktok.com" || host == "vt.tiktok.com"
        let pattern = short ? #"^/[a-zA-Z0-9_]+/?$"# : #"^/(?:@[\w.-]+/video/[0-9]+|share/video/[0-9]+|t/[a-zA-Z0-9_]+)/?$"#
        guard let path = URLComponents(url:url,resolvingAgainstBaseURL:false)?.percentEncodedPath,
              path.range(of:pattern,options:.regularExpression) != nil,
              let clean = URL(string:"https://" + (short ? host : "www.tiktok.com") + path) else { throw bad }
        return clean
    case "youtu.be": if path.count == 1 && video(path.first) { return url }
    case "soundcloud.com","www.soundcloud.com","m.soundcloud.com","api.soundcloud.com","api-v2.soundcloud.com":
        if path.count >= 2 && path.dropFirst().first != "sets" { return url }
    case "on.soundcloud.com","snd.sc": if !path.isEmpty { return url }
    default: break
    }
    throw bad
}

func proxyURL() throws -> String {
    try proxyURL(settings:CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String:Any])
}
func proxyURL(settings: [String:Any]?) throws -> String {
    guard let settings, settings["HTTPEnable"] as? Int == 1, let host = settings["HTTPProxy"] as? String,
          host.range(of: #"^[a-zA-Z0-9.-]+$"#, options: .regularExpression) != nil,
          let port = settings["HTTPPort"] as? Int, (1...65535).contains(port) else {
        throw Failure(tr("Настройте HTTP-прокси в macOS или выключите его в настройках SampleGrab.", "Set up an HTTP proxy in macOS or turn it off in SampleGrab settings."))
    }
    return "http://\(host):\(port)"
}

private let fm = FileManager.default
let library = fm.urls(for: .musicDirectory, in: .userDomainMask)[0].appendingPathComponent("SampleGrab")
let tools = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers")
let demo = Bundle.main.url(forResource: "Neon Loop", withExtension: "wav")!

// A single background import or export. Cancellation also interrupts an active helper.
final class Job {
    private let lock = NSLock()
    private var running: Process?
    private var cancelled = false
    var report: (String, Double?) -> Void = { _,_ in }
    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        cancelled = true
        if let p = running, p.isRunning { p.terminate() }
    }
    func check() throws {
        lock.lock()
        defer { lock.unlock() }
        if cancelled { throw CancellationError() }
    }
    func run(_ tool: String, _ args: [String], in folder: URL) throws {
        let p = Process(), pipe = Pipe()
        p.executableURL = tool.hasPrefix("/") ? URL(fileURLWithPath:tool) : tools.appendingPathComponent(tool)
        p.arguments = args
        p.currentDirectoryURL = folder
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = FileHandle.nullDevice
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = tools.path + ":/usr/bin:/bin"
        env["DENO_NO_UPDATE_CHECK"] = "1"
        p.environment = env
        try check()
        try p.run()
        lock.lock()
        running = p
        if cancelled && p.isRunning { p.terminate() }
        lock.unlock()
        defer { lock.lock(); running = nil; lock.unlock() }
        var output = ""
        while true {
            let bytes = pipe.fileHandleForReading.availableData
            if bytes.isEmpty { break }
            let part = String(decoding: bytes, as: UTF8.self)
            output = String((output + part).suffix(2048))
            if tool == "yt-dlp", let match = part.range(of: #"[0-9]+(?:\.[0-9]+)?%"#, options: .regularExpression),
               let percent = Double(part[match].dropLast()) {
                report(tr("Загрузка аудио", "Downloading audio") + "  " + part[match], percent / 100)
            }
        }
        p.waitUntilExit()
        try check()
        guard p.terminationStatus == 0 else {
            throw Failure(output.split(separator: "\n").last.map(String.init) ?? tool + " " + String(p.terminationStatus))
        }
    }

    func open(_ input: URL, proxy: Bool = false) throws -> Track {
        let folder = fm.temporaryDirectory.appendingPathComponent("SampleGrab-" + UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        do {
            var file = input, title = input.deletingPathExtension().lastPathComponent
            if !input.isFileURL {
                let link = try sourceLink(input.absoluteString)
                report(tr("Подключение…", "Connecting…"), nil)
                // Use the video's own mix, including voiceovers, instead of a separate music asset.
                let tiktok = link.host?.hasSuffix(".tiktok.com") == true
                let extractors = tiktok ? ["--use-extractors","TikTok,vm.tiktok"] : []
                try run("yt-dlp", extractors + ["--ignore-config","--no-plugin-dirs","--no-playlist","--playlist-items","1","--no-cache-dir","--no-simulate","--newline","--progress",
                    "--progress-delta","0.3","--socket-timeout","20","--max-filesize","512M",
                    "--match-filter","!is_live & duration <=? 7200","--js-runtimes","deno:" + tools.appendingPathComponent("deno").path,
                    "--proxy",proxy ? try proxyURL() : "","--print-to-file","%(title)s","title.txt",
                    "-f",tiktok ? "b" : "ba/b","-o","input.%(ext)s","--",link.absoluteString], in: folder)
                let items = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                guard let downloaded = items.first(where: { $0.deletingPathExtension().lastPathComponent == "input" && $0.pathExtension != "part" }) else {
                    throw Failure(tr("Нет аудио. Проверьте ссылку и размер файла.", "No audio. Check the URL and file size."))
                }
                file = downloaded
                title = try String(contentsOf: folder.appendingPathComponent("title.txt"), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
                if title.isEmpty { title = link.lastPathComponent }
            }
            report(tr("Подготовка звуковой волны…", "Preparing waveform…"), nil)
            try run("ffmpeg", ["-nostdin","-v","error","-protocol_whitelist","file,crypto,data","-i",file.path,
                "-print_graphs_format","flat","-print_graphs_file","source.txt",
                "-map","0:a:0","-t","7201","-ac","2","-ar","44100","-c:a","pcm_s16le","audio.wav"], in: folder)
            if !input.isFileURL { try? fm.removeItem(at: file) }
            return try Track(folder: folder, title: title, job: self)
        } catch {
            try? fm.removeItem(at: folder)
            throw error
        }
    }

    func save(_ track: Track, _ range: Range<Int>, mp3: Bool, to directory: URL = library) throws -> URL {
        guard range.lowerBound >= 0, range.upperBound <= track.length, !range.isEmpty else { throw Failure("Invalid selection") }
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let ext = mp3 ? "mp3" : "wav"
        let tmp = directory.appendingPathComponent(".sg-" + UUID().uuidString + "." + ext)
        defer { try? fm.removeItem(at: tmp) }
        let codec = mp3 ? ["-codec:a","libmp3lame","-b:a","320k"] : ["-codec:a","pcm_s16le","-bitexact"]
        let args = ["-nostdin","-v","error","-ss",stamp(range.lowerBound),"-i",track.file.path,"-t",stamp(range.count)]
        try run("ffmpeg", args + codec + [tmp.path], in: track.folder)
        try check()
        let title = String(decoding:track.title.utf8.prefix(128),as:UTF8.self).replacingOccurrences(of: #"[/\p{C}:]"#, with: "_", options: .regularExpression)
        let times = "[\(stamp(range.lowerBound)) - \(stamp(range.upperBound))]".replacingOccurrences(of: ":", with: "-")
        let name = title + " " + times
        var n = 1
        while true {
            let suffix = n == 1 ? "" : " (\(n))"
            let dest = directory.appendingPathComponent(name + suffix + "." + ext)
            if !fm.fileExists(atPath: dest.path) {
                try fm.moveItem(at: tmp, to: dest)
                return dest
            }
            n += 1
        }
    }
}

final class Track {
    let folder, file: URL
    let title: String
    let length: Int
    let analysis: Analysis
    let peaks: [CGFloat]
    init(folder: URL, title: String, job: Job) throws {
        self.folder = folder
        self.title = title
        file = folder.appendingPathComponent("audio.wav")
        let audio = try AVAudioFile(forReading: file)
        length = Int((audio.length * 1000 + 44099) / 44100)
        guard (10...7200000).contains(length), let block = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 441 * 128) else {
            throw Failure(tr("Нужна запись от 10 мс до 2 часов.", "Choose a recording between 10 ms and 2 hours."))
        }
        var values = [CGFloat]()
        var envelope = [Double]()
        while audio.framePosition < audio.length {
            try job.check()
            try audio.read(into: block)
            guard block.frameLength > 0, let data = block.floatChannelData else { throw Failure("Invalid PCM") }
            for start in stride(from: 0, to: Int(block.frameLength), by: 441) {
                var value: Float = 0
                for i in start..<min(start + 441, Int(block.frameLength)) {
                    value = max(value, abs(data[0][i]), abs(data[1][i]))
                }
                if envelope.count < 12000 { envelope.append(Double(value)) }
                values.append(pow(CGFloat(value), 0.72))
            }
        }
        peaks = values
        analysis = Analysis(folder:folder,peaks:envelope)
        try job.check()
    }
    deinit { try? fm.removeItem(at: folder) }
}
