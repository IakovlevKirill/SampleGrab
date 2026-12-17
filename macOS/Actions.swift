import AppKit

extension Editor {
    func notify(_ text: String, error: Bool = false) {
        status = text
        self.error = error
        toolTip = text
        needsDisplay = true
    }
    func failure(_ e: Error) {
        if e is CancellationError { notify(tr("Отменено","Cancelled")) }
        else { notify(e.localizedDescription,error:true) }
    }
    func refresh() {
        let idle = job == nil, ready = idle && wave.track != nil
        (superview as? Shell)?.select(page)
        for item in [wave,volume,handle,url,start,end,paste,load,browse,minus,plus,fit,mute,play,stop,loop,wav,mp3,save] as [NSView] {
            item.isHidden = page != .editor
        }
        if let form = section as? Settings {
            for control in [form.update,form.language,form.automatic,form.proxy,form.intro] as [NSControl] { control.isEnabled = idle }
            form.automatic.state = Release.automatic() ? .on : .off
        }
        for key in [paste,browse,proxy] { key.isEnabled = idle }
        for key in [minus,plus,fit,play,stop,loop,save,wav,mp3] { key.isEnabled = ready }
        url.isEnabled = idle
        start.isEnabled = ready
        end.isEnabled = ready
        demoKey.isHidden = page != .editor || !idle || wave.track != nil
        wave.locked = !ready
        handle.ready = ready
        load.title = idle ? tr("Найти","Find") : tr("Отмена","Cancel")
        load.toolTip = load.title
        load.setAccessibilityLabel(load.title)
        let missing = useProxy && (try? proxyURL()) == nil
        proxy.title = missing ? tr("Прокси не задан","Proxy not set") : useProxy ? tr("Прокси · вкл.","Proxy · on") : tr("Прокси · выкл.","Proxy · off")
        (section as? Settings)?.missingProxy = missing
        window?.invalidateCursorRects(for:wave)
        window?.invalidateCursorRects(for:handle)
        needsDisplay = true
    }
    func choose() {
        guard job == nil else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let file = panel.url { open(file) }
    }
    func find() {
        if let job { job.cancel(); return }
        do { open(try sourceLink(url.stringValue)) } catch { failure(error) }
    }
    func run<T>(_ task: @escaping (Job) throws -> T, completion: @escaping (T) -> Void) {
        let current = Job()
        job = current
        stopPlayback()
        refresh()
        current.report = { [weak self,weak current] text,percent in
            DispatchQueue.main.async {
                guard let self, let current, self.job === current else { return }
                self.wave.percent = percent
                self.wave.stage = text
                self.notify(text)
            }
        }
        DispatchQueue.global(qos:.userInitiated).async {
            let result = Result { try task(current) }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.job === current else { return }
                self.job = nil
                self.handle.saving = false
                self.wave.stage = nil
                self.wave.percent = nil
                self.refresh()
                do { completion(try result.get()) } catch { self.failure(error) }
                if (NSApp.delegate as? App)?.quitting == true { NSApp.reply(toApplicationShouldTerminate:true) }
            }
        }
    }
    func open(_ input: URL) {
        guard job == nil else { return }
        if page != .editor { navigate(.editor) }
        window?.makeFirstResponder(nil)
        let proxy = useProxy
        wave.stage = tr("Открываем запись…","Opening track…")
        run({ try $0.open(input,proxy:proxy) }) { [weak self] track in
            if input.isFileURL { self?.url.stringValue = "" }
            self?.history.remember(input,title:track.title)
            self?.install(track)
        }
    }
    func install(_ track: Track) {
        wave.track = track
        full()
        refresh()
        notify(tr("Пробел — слушать выделение. Тяните за края, чтобы уточнить границы.","Space to play. Drag the handles to trim."))
    }
    func select(_ range: Range<Int>) {
        guard job == nil, let track = wave.track, range.lowerBound >= 0, range.upperBound <= track.length, !range.isEmpty else { return }
        stopPlayback()
        cached = nil
        wave.selection = range
        wave.position = range.lowerBound
        start.stringValue = stamp(range.lowerBound)
        end.stringValue = stamp(range.upperBound)
        window?.invalidateCursorRects(for:wave)
        needsDisplay = true
    }
    func full() {
        guard let track = wave.track else { return }
        wave.view = 0..<track.length
        select(wave.view)
    }
    func nudge(_ first: Bool, _ delta: Int) {
        guard let track = wave.track else { return }
        window?.makeFirstResponder(nil)
        let a = wave.selection.lowerBound, b = wave.selection.upperBound
        if first { select(max(0,min(b-1,a+delta))..<b) }
        else { select(a..<min(track.length,max(a+1,b+delta))) }
    }
    func commit() {
        guard let track = wave.track, job == nil else { return }
        if let a = milliseconds(start.stringValue), let b = milliseconds(end.stringValue), a < b && b <= track.length {
            if a..<b != wave.selection { select(a..<b) }
        } else {
            notify(tr("Проверьте границы выделения.","Check the selection."),error:true)
        }
        start.stringValue = stamp(wave.selection.lowerBound)
        end.stringValue = stamp(wave.selection.upperBound)
    }
    @objc func submit(_ sender: Field) {
        window?.makeFirstResponder(nil)
        if sender == url && job == nil { find() }
    }
    func controlTextDidBeginEditing(_ obj: Notification) { needsDisplay = true }
    func controlTextDidEndEditing(_ obj: Notification) {
        if obj.object as? Field !== url { commit() }
        needsDisplay = true
    }
    func format(_ compressed: Bool) {
        if compressed != mp3.on { cached = nil }
        mp3.on = compressed
        wav.on = !compressed
        notify(compressed ? "MP3   ·   320 kbps" : "WAV   ·   44.1 kHz   ·   16 bit   ·   Stereo")
    }
    func export(drag: Bool) {
        window?.makeFirstResponder(nil)
        guard job == nil, let track = wave.track else { return }
        func deliver(_ file: URL) {
            cached = file
            notify(tr("Сохранено   ·   ","Saved   ·   ") + file.path)
            if drag && !handle.drag(file) { notify(tr("Файл готов. Перетащите панель ещё раз.","File ready. Drag the bar again.")) }
        }
        if let cached, FileManager.default.fileExists(atPath:cached.path) { deliver(cached); return }
        handle.saving = true
        notify(drag ? tr("Удерживайте кнопку мыши до готовности файла…","Hold the mouse button until the file is ready…") : tr("Сохраняем…","Saving…"))
        let range = wave.selection, compressed = mp3.on
        run({ try $0.save(track, range, mp3:compressed) }, completion:deliver)
    }
    func setVolume(_ value: Int, persist: Bool = true) {
        let v = min(100,max(0,value))
        if v > 0 { lastVolume = v }
        volume.value = v
        player.volume = Float(v)/100
        mute.glyph = v == 0 ? "speaker.slash" : v < 34 ? "speaker.wave.1" : v < 67 ? "speaker.wave.2" : "speaker.wave.3"
        mute.needsDisplay = true
        if persist { UserDefaults.standard.set(v, forKey:"volume") }
        needsDisplay = true
    }
    func stopPlayback(reset: Bool = false) {
        timer?.invalidate()
        timer = nil
        if player.playing { player.stop() }
        play.glyph = "play.fill"
        play.needsDisplay = true
        if reset { wave.position = wave.selection.lowerBound }
        needsDisplay = true
    }
    func seek(_ t: Int) {
        guard let track = wave.track else { return }
        let playing = player.playing
        stopPlayback()
        if !wave.selection.contains(t) { full() }
        wave.position = min(t,track.length-1)
        if playing { toggle() }
        needsDisplay = true
    }
    func toggle() {
        guard job == nil, let track = wave.track else { return }
        if player.playing { stopPlayback(); return }
        do {
            try player.start(track, range:wave.selection, from:wave.position, loop:loop.on)
            play.glyph = "pause.fill"
            play.needsDisplay = true
            let tick = Timer(timeInterval:0.025,repeats:true) { [weak self] _ in
                guard let self else { return }
                guard let time = self.player.position() else { self.stopPlayback(reset:true); return }
                self.wave.position = time
                self.needsDisplay = true
            }
            timer = tick
            RunLoop.main.add(tick,forMode:.common)
        } catch { failure(error) }
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if job != nil || sender.draggingSource as? ExportHandle === handle { return [] }
        return sender.draggingPasteboard.canReadObject(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) ? .copy : []
    }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard job == nil, let file = sender.draggingPasteboard.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true])?.first as? URL else { return false }
        open(file)
        return true
    }
}
