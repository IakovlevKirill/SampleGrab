#if TEST
import AppKit
import AVFoundation

extension App {
    func runTests() {
        do {
            try testEditor()
            print("OK \(ru ? "ru" : "en") · input, waveform, zoom, times, playback, export, cancellation")
            editor.wave.track = nil
            NSApp.terminate(nil)
        } catch {
            fputs("\(error)\n", stderr)
            exit(1)
        }
    }

    private func testEditor() throws {
        func check(_ ok: Bool, _ line: Int = #line) throws {
            if !ok { throw Failure("Test failed at line \(line)") }
        }
        func shot(_ name: String) throws {
            shell.layoutSubtreeIfNeeded()
            guard let rep = shell.bitmapImageRepForCachingDisplay(in:shell.bounds) else { throw Failure("No display") }
            shell.cacheDisplay(in:shell.bounds,to:rep)
            let path = name + (ru ? "-ru.png" : "-en.png")
            try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path))
        }
        try check(milliseconds("1:07.53") == 67530 && milliseconds("00:60") == nil && milliseconds("0,005") == 5)
        _ = try sourceLink("youtu.be/aqz-KE-bpKQ")
        _ = try sourceLink("https://soundcloud.com/artist/track")
        for link in ["https://www.tiktok.com/@artist.name/video/123456789?is_from_webapp=1", "https://vm.tiktok.com/ZTR45GpSF/", "https://vt.tiktok.com/ZSe4FqkKd", "https://tiktok.com/t/ZTRC5xgJp", "https://m.tiktok.com/share/video/1234"] {
            let clean = try sourceLink(link)
            try check(clean.query == nil && clean.host!.hasSuffix(".tiktok.com"))
        }
        for bad in ["https://www.tiktok.com/@artist", "https://www.tiktok.com/@abc/live", "https://vm.tiktok.com.evil.test/ABC", "https://www.tiktok.com/@a/video/123/extra", "https://evil@vm.tiktok.com/ABC", "https://tiktok.com/music/123", "https://vm.tiktok.com/a/b",
                    "https://soundcloud.com.example.org/a/b","file:///tmp/x","https://youtube.com@bad.test/watch?v=aqz-KE-bpKQ"] {
            try check((try? sourceLink(bad)) == nil)
        }
        let asset = Release.Asset(name:"SampleGrab-1.10.0-macOS-arm64.zip",digest:"sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",size:3)
        let release = Release(tag_name:"v1.10.0",assets:[asset])
        try check(try release.package(after:"1.9.9")?.name == asset.name)
        try check(try release.package(after:"1.10.0") == nil)
        try Release.verify(Data("abc".utf8),asset:asset)
        try check((try? Release.verify(Data("xyz".utf8),asset:asset)) == nil)
        if ProcessInfo.processInfo.environment["SAMPLEGRAB_TEST_UPDATE"] == "1" {
            let live = try Release.latest(proxy:false,job:Job())
            guard let package = try live.package(after:"0.0.0") else { throw Release.invalid }
            let staged = try live.prepare(package,proxy:false,job:Job())
            defer { try? FileManager.default.removeItem(at:staged.deletingLastPathComponent()) }
            let dummy = staged.deletingLastPathComponent().appendingPathComponent("Dummy.app")
            try FileManager.default.createDirectory(at:dummy,withIntermediateDirectories:false)
            try check(Release.swap(staged,dummy) && Release.swap(staged,dummy))
            print("Verified",package.name)
        }
        let suite = "SampleGrab.Tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        try check(Release.automatic(in:defaults))
        Release.suppress(false,in:defaults)
        try check(Release.automatic(in:UserDefaults(suiteName:suite)!))
        let alert = editor.updateAlert(release,asset,suppressed:false)
        try check(alert.suppressionButton?.state == .off && alert.showsSuppressionButton)
        alert.suppressionButton?.state = .on
        Release.suppress(alert.suppressionButton?.state == .on,in:defaults)
        let manual = editor.updateAlert(release,asset,suppressed:!Release.automatic(in:defaults))
        try check(manual.suppressionButton?.state == .on)
        try check(!Release.automatic(in:UserDefaults(suiteName:suite)!))
        try check(try release.package(after:"1.5.0") != nil)
        Release.suppress(false,in:defaults)
        try check(Release.automatic(in:defaults))
        try check((try? proxyURL(settings:[:])) == nil)
        try check((try? proxyURL(settings:["HTTPEnable":0,"HTTPProxy":"127.0.0.1","HTTPPort":8080])) == nil)
        try check(try proxyURL(settings:["HTTPEnable":1,"HTTPProxy":"127.0.0.1","HTTPPort":8080]) == "http://127.0.0.1:8080")
        let settings = Settings(defaults:defaults)
        let hint = settings.proxyHint
        settings.missingProxy = true
        try check(hint != settings.proxyHint && settings.proxyHint.contains("macOS"))
        try check(settings.automatic.state == .on)
        settings.automatic.state = .off
        settings.proxy.state = .on
        settings.intro.state = .off
        settings.language.selectItem(at:1)
        settings.save()
        let restored = Settings(defaults:defaults)
        try check(restored.automatic.state == .off && restored.proxy.state == .on && restored.intro.state == .off)
        try check(restored.language.indexOfSelectedItem == 1 && !Release.automatic(in:defaults))
        restored.automatic.state = .on
        restored.save()
        try check(Release.automatic(in:defaults))
        editor.history = History(defaults:defaults)
        for i in 1...23 { editor.history.remember(try sourceLink("vm.tiktok.com/ABC\(i)"),title:"Трек \(i)") }
        let recent = try sourceLink("vm.tiktok.com/ABC10")
        editor.history.remember(recent,title:"Updated")
        let reloaded = History(defaults:defaults).entries
        try check(reloaded.count == 20 && reloaded.first?.title == "Updated" && reloaded.filter { $0.input == recent }.count == 1)
        try check(HistoryPage(history:editor.history).items.first?.input == recent)
        editor.history.clear()
        try check(editor.history.entries.isEmpty)
        if let layer = opening {
            try check(layer.hitTest(.zero) == nil)
            RunLoop.current.run(until:Date(timeIntervalSinceNow:0.15))
            try check(layer.phase > 0 && layer.phase < 1)
            RunLoop.current.run(until:Date(timeIntervalSinceNow:1.5))
            try check(layer.superview == nil)
        }
        let preview = Opening(frame:shell.bounds)
        shell.addSubview(preview)
        preview.advance(0.48)
        try shot("opening")
        if ru && ProcessInfo.processInfo.environment["SAMPLEGRAB_PREVIEW"] == "1" {
            for i in 0..<45 {
                preview.advance(Double(i)/45)
                try autoreleasepool { try shot(String(format:"intro-%02d",i)) }
            }
        }
        preview.finish()
        try check(preview.superview == nil)
        try shot("empty")
        if let link = ProcessInfo.processInfo.environment["SAMPLEGRAB_TEST_TIKTOK"] {
            let video = try Job().open(sourceLink(link))
            try check(video.length > 0 && !video.peaks.isEmpty)
            print("TikTok OK",video.length)
        }
        let job = Job()
        if let file = ProcessInfo.processInfo.environment["SAMPLEGRAB_TEST_MONO_48K"] {
            let mono = try job.open(URL(fileURLWithPath:file))
            print(mono.analysis.summary)
            try check(mono.analysis.rate == 48000 && mono.analysis.channels == 1)
        }
        editor.demoKey.performClick(nil)
        let deadline = Date(timeIntervalSinceNow:20)
        while editor.job != nil && Date() < deadline {
            RunLoop.current.run(until: Date(timeIntervalSinceNow:0.025))
        }
        guard let track = editor.wave.track else { throw Failure(editor.status) }
        print(track.analysis.summary)
        try check(track.analysis.bpm == 120 && track.analysis.rate == 44100 && track.analysis.channels == 2)
        try check(Analysis.tempo(Array(repeating:0,count:600)) == nil && Analysis.tempo([1,0]) == nil)
        for bpm in [90,100,128,150,160] {
            var pulse = [Double](repeating:0,count:2000)
            for i in 1...25 { pulse[Int((Double(i)*6000/Double(bpm)).rounded())] = 1 }
            try check(abs((Analysis.tempo(pulse) ?? 0) - bpm) <= 2)
        }
        try check(track.length == 16000 && track.peaks.count == 1600)
        try check(editor.history.entries.isEmpty)
        try check(editor.demoKey.isHidden && editor.play.isEnabled && editor.handle.ready)
        let status = editor.status
        editor.mp3.performClick(nil)
        try check(editor.mp3.on && !editor.wav.on)
        editor.wav.performClick(nil)
        try check(editor.wav.on && !editor.mp3.on)
        editor.notify(status)
        editor.start.stringValue = "2"
        editor.end.stringValue = "6"
        editor.commit()
        try check(editor.wave.selection == 2000..<6000)
        editor.wave.zoom(0.5)
        try check(editor.wave.view.count == 8000)
        editor.navigate(.settings)
        try check(editor.section is Settings && editor.wave.isHidden)
        try shot("settings")
        editor.history.remember(try sourceLink("https://www.tiktok.com/@artist/video/123456789"),title:"Night Loop")
        editor.history.remember(try sourceLink("https://soundcloud.com/artist/track"),title:"Neon Loop")
        editor.navigate(.history)
        try check((editor.section as? HistoryPage)?.items.count == 2)
        try shot("history")
        editor.navigate(.editor)
        try check(editor.wave.track === track && !editor.wave.isHidden && editor.wave.selection == 2000..<6000 && editor.wave.view.count == 8000)
        editor.wave.zoom(2)
        editor.setVolume(80,persist:false)
        try shot("sample")
        window.setContentSize(window.minSize)
        try shot("small")
        editor.nudge(true,-1)
        try check(editor.wave.selection == 1999..<6000)
        editor.nudge(true,1)
        editor.setVolume(0,persist:false)
        editor.play.performClick(nil)
        RunLoop.current.run(until: Date(timeIntervalSinceNow:0.35))
        try check(editor.player.playing && editor.wave.position > 2000)
        editor.stopPlayback(reset:true)
        editor.select(2000..<2050)
        editor.play.performClick(nil)
        RunLoop.current.run(until: Date(timeIntervalSinceNow:0.22))
        try check(editor.player.playing && (2000..<2050).contains(editor.wave.position))
        editor.stopPlayback(reset:true)
        editor.select(2000..<6000)
        let range = editor.wave.selection
        let file = try job.save(track,range,mp3:false,to:track.folder)
        let wav = try Data(contentsOf:file), original = try Data(contentsOf:demo)
        try check(wav.count == 705644 && wav.dropFirst(44) == original[(44+2*176400)..<(44+6*176400)])
        let second = try job.save(track,range,mp3:false,to:track.folder)
        try check(file != second)
        let mp3 = try job.save(track,range,mp3:true,to:track.folder)
        let decoded = try job.open(mp3)
        try check(abs(decoded.length-4000)<30)
        job.cancel()
        do {
            _ = try job.save(track,range,mp3:false,to:track.folder)
            throw Failure("Cancellation failed")
        } catch is CancellationError {}
    }
}
#endif
