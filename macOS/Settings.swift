import AppKit

final class Settings {
    let dialog = NSAlert()
    let language = NSPopUpButton()
    let automatic = NSButton(checkboxWithTitle:tr("Проверять обновления при запуске","Check for updates at startup"),target:nil,action:nil)
    let proxy = NSButton(checkboxWithTitle:tr("Использовать HTTP-прокси macOS","Use the macOS HTTP proxy"),target:nil,action:nil)
    let intro = NSButton(checkboxWithTitle:tr("Показывать заставку","Show startup animation"),target:nil,action:nil)
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        dialog.messageText = tr("Настройки","Settings")
        dialog.informativeText = "SampleGrab  ·  " + tr("Версия ","Version ") + Release.installed
        dialog.window.appearance = NSAppearance(named:.darkAqua)
        let panel = NSView(frame:NSRect(x:0,y:0,width:344,height:166))
        func place(_ view: NSView, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            view.frame = NSRect(x:x,y:y,width:width,height:height)
            panel.addSubview(view)
        }
        language.addItems(withTitles:["Русский","English"])
        language.selectItem(at:(defaults.string(forKey:"language") ?? (ru ? "ru":"en")) == "ru" ? 0 : 1)
        let caption = NSTextField(labelWithString:tr("Язык","Language"))
        let hint = NSTextField(labelWithString:tr("Язык изменится после перезапуска.","Language changes after restart."))
        hint.font = .systemFont(ofSize:12)
        hint.textColor = .secondaryLabelColor
        place(caption,0,139,145,20)
        place(language,157,135,187,26)
        place(hint,0,111,344,18)
        automatic.state = Release.automatic(in:defaults) ? .on : .off
        proxy.state = defaults.bool(forKey:"proxy") ? .on : .off
        intro.state = defaults.bool(forKey:"skipIntro") ? .off : .on
        place(automatic,0,74,344,22)
        place(proxy,0,42,344,22)
        place(intro,0,10,344,22)
        dialog.accessoryView = panel
        dialog.addButton(withTitle:tr("Готово","Done"))
        dialog.addButton(withTitle:tr("Отмена","Cancel"))
        dialog.addButton(withTitle:tr("Обновить","Update"))
    }
    func save() {
        defaults.set(language.indexOfSelectedItem == 0 ? "ru":"en",forKey:"language")
        defaults.set(proxy.state == .on,forKey:"proxy")
        defaults.set(intro.state == .off,forKey:"skipIntro")
        Release.suppress(automatic.state == .off,in:defaults)
    }
}

extension Editor {
    @objc func showSettings() {
        guard job == nil else { return }
        let settings = Settings()
        let response = settings.dialog.runModal()
        guard response == .alertFirstButtonReturn || response == .alertThirdButtonReturn else { return }
        settings.save()
        useProxy = settings.proxy.state == .on
        if !Release.automatic() { startupCheck?.cancel(); startupCheck = nil }
        refresh()
        if response == .alertThirdButtonReturn { checkUpdate() }
    }
}
