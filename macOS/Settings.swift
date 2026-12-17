import AppKit

enum Page: CaseIterable {
    case editor, history, settings
    var title: String {
        switch self {
        case .editor: return tr("Редактор","Editor")
        case .history: return tr("История","History")
        case .settings: return tr("Настройки","Settings")
        }
    }
    var glyph: String {
        switch self {
        case .editor: return "waveform"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        }
    }
}

final class Shell: NSView {
    let editor: Editor
    private var tabs = [Page:Key]()
    private let collapse = Key()
    private var folded = false
    private var compact: Bool { folded || bounds.width < 934 }
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }

    init(editor: Editor) {
        self.editor = editor
        super.init(frame:NSRect(x:0,y:0,width:1030,height:650))
        addSubview(editor)
        for page in Page.allCases {
            let key = Key()
            key.glyph = page.glyph
            key.navigation = true
            key.setup(page.title) { [weak editor] in editor?.navigate(page) }
            addSubview(key)
            tabs[page] = key
        }
        collapse.setup(tr("Свернуть меню","Collapse sidebar")) { [weak self] in
            guard let self else { return }
            if self.bounds.width < 934 {
                self.window?.setContentSize(NSSize(width:960,height:self.bounds.height))
                self.folded = false
            } else { self.folded.toggle() }
            self.needsLayout = true
            self.needsDisplay = true
        }
        addSubview(collapse)
        select(.editor)
    }
    required init?(coder: NSCoder) { fatalError() }
    func select(_ page: Page) {
        for (target,key) in tabs {
            key.on = target == page
            key.isEnabled = editor.job == nil
        }
    }
    override func layout() {
        super.layout()
        let w: CGFloat = compact ? 64 : 184
        editor.frame = NSRect(x:w,y:0,width:bounds.width-w,height:bounds.height)
        for (i,page) in Page.allCases.enumerated() {
            tabs[page]?.frame = NSRect(x:10,y:98+CGFloat(i)*49,width:w-20,height:42)
            tabs[page]?.title = compact ? "" : page.title
        }
        collapse.frame = NSRect(x:10,y:bounds.height-50,width:w-20,height:34)
        collapse.glyph = compact ? "chevron.right" : "chevron.left"
        collapse.title = ""
        collapse.toolTip = compact ? tr("Развернуть меню","Expand sidebar") : tr("Свернуть меню","Collapse sidebar")
        collapse.setAccessibilityLabel(collapse.toolTip)
        collapse.needsDisplay = true
    }
    override func draw(_ dirty: NSRect) {
        let w: CGFloat = compact ? 64 : 184
        box(bounds,gray(16))
        box(NSRect(x:w-1,y:0,width:1,height:bounds.height),gray(52))
        for i in -2...2 {
            let height = CGFloat(30-abs(i)*10)
            let x = 30 + CGFloat(i)*6-height/9
            shape([NSPoint(x:x,y:62+height/2),NSPoint(x:x+4,y:62+height/2),
                   NSPoint(x:x+4+height/4,y:62-height/2),NSPoint(x:x+height/4,y:62-height/2)],white)
        }
        if !compact {
            label("SAMPLE",NSRect(x:54,y:44,width:76,height:36),16,white,.black)
            label("GRAB",NSRect(x:122,y:44,width:57,height:36),16,white,.light)
        }
    }
}

extension Key {
    func setup(_ caption:String, action:@escaping () -> Void) {
        isBordered = false
        title = caption
        toolTip = caption
        setAccessibilityLabel(caption)
        target = self
        self.action = #selector(pressed)
        click = action
    }
}

final class Settings: NSView {
    let language = NSPopUpButton(), automatic = NSSwitch(), proxy = NSSwitch(), intro = NSSwitch()
    let update = Key()
    var changed: () -> Void = {}
    var missingProxy = false { didSet { needsDisplay = true } }
    var proxyHint: String {
        if missingProxy { return tr("В macOS нет HTTP-прокси. Выключите переключатель для прямого подключения.","No HTTP proxy set in macOS. Turn this off to connect directly.") }
        return tr("Если используете только VPN, оставьте этот переключатель выключенным.","For a manually configured proxy. A VPN alone doesn’t require this.")
    }
    private let defaults: UserDefaults
    override var isFlipped: Bool { true }
    private let captions = [tr("Язык","Language"),tr("Показывать заставку","Show startup animation"),
        tr("HTTP-прокси для загрузок и обновлений","HTTP proxy for downloads and updates"),
        tr("Проверять обновления при запуске","Check for updates at startup"),tr("Версия","Version") + "   " + Release.installed]
    private let icons = ["globe","sparkles","network","arrow.triangle.2.circlepath","info.circle"]
    private let rows: [CGFloat] = [40,102,218,280,342]
    private var left: CGFloat { max(0,(bounds.width-710)/2) }
    init(defaults:UserDefaults = .standard) {
        self.defaults = defaults
        super.init(frame:.zero)
        language.addItems(withTitles:["Русский","English"])
        language.selectItem(at:(defaults.string(forKey:"language") ?? (ru ? "ru":"en")) == "ru" ? 0 : 1)
        automatic.state = Release.automatic(in:defaults) ? .on : .off
        proxy.state = defaults.bool(forKey:"proxy") ? .on : .off
        intro.state = defaults.bool(forKey:"skipIntro") ? .off : .on
        for (i,control) in ([language,intro,proxy,automatic] as [NSControl]).enumerated() {
            control.target = self
            control.action = #selector(save)
            control.setAccessibilityLabel(captions[i])
            addSubview(control)
        }
        update.setup(tr("Обновить","Update")) {}
        update.style = .primary
        addSubview(update)
    }
    required init?(coder:NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        let right = bounds.width-left-18
        language.frame = NSRect(x:right-145,y:rows[0]+17,width:145,height:28)
        for (i,control) in [intro,proxy,automatic].enumerated() {
            control.frame = NSRect(x:right-40,y:rows[i+1]+19,width:40,height:24)
        }
        update.frame = NSRect(x:right-112,y:rows[4]+14,width:112,height:34)
    }
    override func draw(_ dirty:NSRect) {
        let w = bounds.width-left*2
        for (i,text) in [tr("ИНТЕРФЕЙС","INTERFACE"),tr("СЕТЬ И ОБНОВЛЕНИЯ","NETWORK AND UPDATES")].enumerated() {
            let y = rows[i == 0 ? 0 : 2]
            label(text,NSRect(x:left+4,y:y-32,width:w-8,height:25),12,soft,.medium,mono:true)
            let panel = NSBezierPath(roundedRect:NSRect(x:left+0.5,y:y+0.5,width:w-1,height:i == 0 ? 123 : 185),xRadius:12,yRadius:12)
            panelFill.setFill(); panel.fill()
            gray(55).setStroke(); panel.stroke()
        }
        for (i,y) in rows.enumerated() {
            if i != 0 && i != 2 { box(NSRect(x:left+54,y:y,width:w-72,height:1),gray(55)) }
            symbol(icons[i],in:NSRect(x:left+14,y:y,width:28,height:62),size:17,color:soft)
            let hint = i == 0 ? tr("Язык изменится после перезапуска.","Language changes after restart.") : i == 2 ? proxyHint : i == 4 ? "SampleGrab  ·  macOS" : ""
            label(captions[i],NSRect(x:left+54,y:y+(hint.isEmpty ? 0 : -10),width:w-230,height:62),15,white,.semibold)
            if !hint.isEmpty { label(hint,NSRect(x:left+54,y:y+10,width:w-(i == 2 ? 140 : 230),height:62),12,i == 2 && missingProxy ? white : soft) }
        }
    }
    @objc func save() {
        defaults.set(language.indexOfSelectedItem == 0 ? "ru":"en",forKey:"language")
        defaults.set(proxy.state == .on,forKey:"proxy")
        defaults.set(intro.state == .off,forKey:"skipIntro")
        Release.suppress(automatic.state == .off,in:defaults)
        changed()
    }
}

extension Editor {
    @objc func showSettings() { navigate(.settings) }
    func navigate(_ target: Page) {
        guard job == nil else { return }
        window?.makeFirstResponder(nil)
        if page == .editor && target != .editor { stopPlayback(); previousStatus = (status,error) }
        page = target
        section?.removeFromSuperview()
        section = nil
        switch target {
        case .editor:
            if let previousStatus { notify(previousStatus.0,error:previousStatus.1) }
            previousStatus = nil
        case .history:
            let list = HistoryPage(history:history)
            list.reopen = { [weak self] input in
                guard let self else { return }
                if !input.isFileURL { self.url.stringValue = input.absoluteString }
                self.open(input)
            }
            section = list
            notify(tr("Выберите трек, чтобы открыть его снова.","Select a track to open it again."))
        case .settings:
            let form = Settings()
            form.changed = { [weak self,weak form] in
                guard let self,let form else { return }
                let changedProxy = self.useProxy != (form.proxy.state == .on)
                self.useProxy = form.proxy.state == .on
                if changedProxy {
                    self.previousStatus = nil
                    self.notify(self.useProxy ? tr("Прокси включён.","Proxy enabled.") : tr("Прокси выключен. Повторите загрузку или проверку обновлений.","Proxy off. Retry the download or update check."))
                }
                if !Release.automatic() { self.startupCheck?.cancel(); self.startupCheck = nil }
                self.refresh()
                if form.missingProxy { self.notify(form.proxyHint,error:true) }
            }
            form.update.click = { [weak self] in self?.checkUpdate() }
            section = form
            notify(tr("Изменения сохраняются автоматически.","Changes are saved automatically."))
        }
        if let section { addSubview(section) }
        needsLayout = true
        refresh()
    }
}
