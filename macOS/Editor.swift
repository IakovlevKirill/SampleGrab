import AppKit

final class Editor: NSView, NSTextFieldDelegate {
    let wave = Wave(), volume = Volume(), handle = ExportHandle(), player = Player()
    let url = Field(), start = Field(), end = Field()
    let pin = Key(), folder = Key(), paste = Key(), load = Key(), browse = Key(), demoKey = Key()
    let minus = Key(), plus = Key(), fit = Key(), mute = Key(), play = Key(), stop = Key(), loop = Key()
    let wav = Key(), mp3 = Key(), save = Key(), proxy = Key()
    let recent = Key(), update = Key()
    var history = History(defaults:.standard)
    var startupCheck: Job?
    var job: Job?
    var cached: URL?
    var lastVolume = 80
    var useProxy = UserDefaults.standard.bool(forKey:"proxy")
    var timer: Timer?
    var status = tr("Откройте трек или видео, которое разрешено скачивать.","Open a track or video you have permission to download.")
    var error = false
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(nil)
        if convert(event.locationInWindow,from:nil).y < 68 {
            if event.clickCount == 2 { window?.zoom(nil) } else { window?.performDrag(with:event) }
        }
    }
    func configure() {
        registerForDraggedTypes([.fileURL])
        for item in [wave,volume,handle] as [NSView] { addSubview(item) }
        for f in [url,start,end] {
            f.isBordered = false
            f.drawsBackground = false
            f.focusRingType = .none
            f.textColor = white
            f.font = f == url ? .systemFont(ofSize:14) : .monospacedSystemFont(ofSize:17,weight:.medium)
            f.cell?.usesSingleLineMode = true
            f.cell?.isScrollable = true
            f.delegate = self
            f.target = self
            f.action = #selector(submit(_:))
            addSubview(f)
        }
        let hint = tr("Ссылка на YouTube, TikTok или SoundCloud","YouTube, TikTok or SoundCloud link")
        url.placeholderAttributedString = NSAttributedString(string:hint, attributes:[.foregroundColor:soft])
        url.setAccessibilityLabel(hint)
        start.setAccessibilityLabel(tr("Начало","Start"))
        end.setAccessibilityLabel(tr("Конец","End"))
        start.stringValue = stamp(0)
        end.stringValue = stamp(0)
        start.adjust = { [weak self] in self?.nudge(true,$0) }
        end.adjust = { [weak self] in self?.nudge(false,$0) }
        wave.select = { [weak self] in self?.select($0) }
        wave.seek = { [weak self] in self?.seek($0) }
        volume.change = { [weak self] in self?.setVolume($0) }
        handle.prepare = { [weak self] in self?.export(drag:true) }
        handle.toolTip = tr("Потяните в Playlist или Sampler","Drag to Playlist or Sampler")
        volume.toolTip = tr("Громкость прослушивания · колесо ±5%","Preview volume · scroll ±5%")
        start.toolTip = tr("Колесо ±10 мс · Shift ±1 мс","Scroll ±10 ms · Shift ±1 ms")
        end.toolTip = start.toolTip
        key(update,.normal,"arrow.down.circle",tr("Обновить","Update")) { $0.checkUpdate() }
        update.toolTip = tr("Проверить обновления","Check for updates") + " · " + Release.installed
        key(recent,.normal,"clock.arrow.circlepath",tr("История","History")) { editor in
            editor.historyMenu().popUp(positioning:nil,at:NSPoint(x:0,y:editor.recent.bounds.maxY+4),in:editor.recent)
        }
        key(pin,.icon,"pin",tr("Поверх всех окон","Always on top")) {
            $0.pin.on.toggle()
            $0.window?.level = $0.pin.on ? .floating : .normal
        }
        key(folder,.icon,"folder",tr("Открыть папку с сэмплами","Open sample folder")) { editor in
            do {
                try FileManager.default.createDirectory(at:library,withIntermediateDirectories:true)
                NSWorkspace.shared.open(library)
            } catch { editor.failure(error) }
        }
        key(paste,.icon,"doc.on.clipboard",tr("Вставить ссылку","Paste link")) {
            $0.url.stringValue = NSPasteboard.general.string(forType:.string) ?? ""
            $0.window?.makeFirstResponder($0.url)
        }
        key(load,.primary,nil,tr("Найти","Find")) { $0.find() }
        key(browse,.normal,"doc.badge.plus",tr("Открыть файл","Open file")) { $0.choose() }
        key(demoKey,.normal,"play.fill",tr("Попробовать на демо","Try the demo")) { $0.open(demo) }
        key(minus,.icon,"minus.magnifyingglass",tr("Уменьшить масштаб","Zoom out")) { $0.wave.zoom(1.82) }
        key(plus,.icon,"plus.magnifyingglass",tr("Увеличить масштаб","Zoom in")) { $0.wave.zoom(0.55) }
        key(fit,.normal,nil,tr("Весь трек","Full track")) { $0.full() }
        key(mute,.icon,"speaker.wave.2",tr("Выключить или вернуть звук","Toggle mute")) {
            $0.setVolume($0.volume.value == 0 ? $0.lastVolume : 0)
        }
        key(play,.primary,"play.fill",tr("Слушать / пауза (пробел)","Play / pause (Space)")) { $0.toggle() }
        key(stop,.normal,"stop.fill",tr("В начало выделения","Return to selection start")) { $0.stopPlayback(reset:true) }
        key(loop,.normal,"repeat",tr("Повтор выделения","Loop selection")) {
            $0.loop.on.toggle()
            if $0.player.playing { $0.stopPlayback(); $0.toggle() }
        }
        loop.on = true
        key(wav,.format,nil,"WAV") { $0.format(false) }
        key(mp3,.format,nil,"MP3") { $0.format(true) }
        wav.on = true
        key(save,.normal,nil,tr("Сохранить","Save")) { $0.export(drag:false) }
        key(proxy,.link,nil,tr("HTTP-прокси macOS","macOS HTTP proxy")) { $0.toggleProxy() }
        setVolume(UserDefaults.standard.object(forKey:"volume") as? Int ?? 80, persist:false)
        refresh()
    }
    private func key(_ key: Key, _ style: Key.Style, _ glyph: String?, _ caption: String, _ action: @escaping (Editor) -> Void) {
        key.style = style
        key.glyph = glyph
        key.title = (glyph == nil || key == update || key == recent || key == browse || key == demoKey) ? caption : ""
        key.toolTip = caption
        key.setAccessibilityLabel(caption)
        key.isBordered = false
        key.target = key
        key.action = #selector(Key.pressed)
        key.click = { [weak self] in
            guard let self else { return }
            self.window?.makeFirstResponder(nil)
            action(self)
        }
        addSubview(key)
    }
    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        func place(_ v: NSView, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            v.frame = NSRect(x:x,y:y,width:width,height:height)
        }
        place(update,w-337,18,112,32)
        place(recent,w-217,18,104,32)
        place(pin,w-98,18,34,32)
        place(folder,w-58,18,34,32)
        place(url,62,81,w-397,20)
        place(paste,w-334,74,34,32)
        place(load,w-284,68,96,44)
        place(browse,w-178,68,155,44)
        place(fit,w-130,141,90,28)
        place(plus,w-171,139,34,32)
        place(minus,w-205,139,34,32)
        place(wave,40,182,w-80,h-428)
        place(demoKey,w/2-104,wave.frame.midY+2,208,32)
        place(mute,34,h-241,32,32)
        place(volume,70,h-239,114,28)
        place(play,40,h-181,50,46)
        place(stop,97,h-181,42,46)
        place(loop,146,h-181,42,46)
        let col = floor((w-252)/3)
        place(start,222,h-160,col-34,24)
        place(end,222+col,h-160,col-34,24)
        place(wav,28,h-91,60,46)
        place(mp3,88,h-91,60,46)
        place(handle,165,h-96,w-322,56)
        place(save,w-145,h-96,122,56)
        place(proxy,w-151,h-36,128,32)
    }
    override func draw(_ dirty: NSRect) {
        let w = bounds.width, h = bounds.height
        box(bounds,ink)
        for i in -2...2 {
            let height = CGFloat(36-abs(i)*12)
            let x = 119 + CGFloat(i)*7.5-height/8
            shape([NSPoint(x:x,y:34+height/2),NSPoint(x:x+5,y:34+height/2),
                   NSPoint(x:x+5+height/4,y:34-height/2),NSPoint(x:x+height/4,y:34-height/2)],white)
        }
        label("SAMPLE",NSRect(x:151,y:14,width:110,height:40),22,white,.black)
        label("GRAB",NSRect(x:244,y:14,width:80,height:40),22,white,.light)
        hatch(x:326,y:30,count:6,height:8,color:soft)
        box(NSRect(x:384,y:34,width:w-733,height:1),line)
        let input = NSRect(x:23,y:68,width:w-317,height:44)
        box(input,panelFill)
        outline(input,url.currentEditor() == nil ? line : white)
        symbol("link",in:NSRect(x:30,y:68,width:26,height:44),size:13,color:soft)

        let body = NSRect(x:23.5,y:128.5,width:w-47,height:h-241)
        cutPanel(body,16,panelFill,line)
        shape([NSPoint(x:23.5,y:156),NSPoint(x:23.5,y:144.5),NSPoint(x:39.5,y:128.5),NSPoint(x:77,y:128.5)],nil,white)
        shape([NSPoint(x:w-23.5,y:h-140),NSPoint(x:w-23.5,y:h-128.5),NSPoint(x:w-39.5,y:h-112.5),NSPoint(x:w-77,y:h-112.5)],nil,white)
        symbol("waveform",in:NSRect(x:39,y:128,width:20,height:54),size:15,color:white)
        if let track = wave.track {
            label(track.title,NSRect(x:69,y:133,width:w-285,height:24),16,white,.semibold)
            label(track.analysis.summary,NSRect(x:69,y:156,width:w-285,height:19),12,soft,.medium,mono:true)
        } else {
            label(tr("Выберите источник звука","Choose an audio source"),NSRect(x:69,y:128,width:w-285,height:54),16,white,.semibold)
        }
        label("\(volume.value)%",NSRect(x:192,y:h-246,width:42,height:42),12,white,mono:true)
        let hint = w < 790 ? tr("Выделение мышью","Drag to select") : tr("Мышь — выделение  ·  Колесо — масштаб","Drag to select  ·  Scroll to zoom")
        label(hint,NSRect(x:234,y:h-246,width:w-472,height:42),11,soft,align:.center)
        label(stamp(wave.position) + "  /  " + stamp(wave.track?.length ?? 0),NSRect(x:w-228,y:h-246,width:188,height:42),12,white,mono:true,align:.right)
        let col = floor((w-252)/3)
        let captions = [tr("НАЧАЛО","START"),tr("КОНЕЦ","END"),tr("ДЛИТЕЛЬНОСТЬ","LENGTH")]
        for (i,text) in captions.enumerated() {
            let px = 212 + CGFloat(i)*col + (i == 2 ? 6 : 0)
            label(text,NSRect(x:px,y:h-193,width:col,height:20),11,soft,.medium,mono:true)
            let field = NSRect(x:px,y:h-168,width:col-12,height:38)
            if i < 2 {
                box(field,ink)
                outline(field,(i == 0 ? start : end).currentEditor() == nil ? line : white)
            } else {
                label(stamp(wave.selection.count),NSRect(x:px,y:h-168,width:col-6,height:38),21,white,.bold,mono:true)
            }
        }
        outline(NSRect(x:23,y:h-96,width:130,height:56),line)
        if error { label("[!]",NSRect(x:23,y:h-40,width:24,height:40),11,white,.bold,mono:true) }
        else { box(NSRect(x:24,y:h-23,width:6,height:6),white) }
        let offset: CGFloat = error ? 50 : 40
        label(status,NSRect(x:offset,y:h-40,width:w-offset-154,height:40),11,error ? white : soft)
    }
}
