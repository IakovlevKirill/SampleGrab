import AppKit

final class App: NSObject, NSApplicationDelegate {
    let editor = Editor(frame:NSRect(x:0,y:0,width:860,height:620))
    lazy var shell = Shell(editor:editor)
    var window: NSWindow!
    var quitting = false
    weak var opening: Opening?

    func applicationDidBecomeActive(_ notification: Notification) {
        if editor.page == .settings { editor.refresh() }
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        menu()
        window = NSWindow(contentRect:shell.bounds, styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],
                          backing:.buffered,defer:false)
        window.title = "SampleGrab"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width:814,height:560)
        window.appearance = NSAppearance(named:.darkAqua)
        window.backgroundColor = ink
        window.contentView = shell
        editor.configure()
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !UserDefaults.standard.bool(forKey:"skipIntro") {
            let layer = Opening(frame:shell.bounds)
            shell.addSubview(layer)
            opening = layer
            layer.play()
        }
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        #if TEST
        Timer.scheduledTimer(withTimeInterval:0.1,repeats:false) { _ in self.runTests() }
        #else
        editor.checkAtLaunch()
        #endif
        NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.leftMouseDown,.rightMouseDown]) { [weak self] event in
            guard let self, self.window.isKeyWindow else { return event }
            self.opening?.finish()
            guard event.type == .keyDown else { return event }
            if event.keyCode == 53, let job = self.editor.job { job.cancel(); return nil }
            if event.keyCode == 53, self.editor.page != .editor { self.editor.navigate(.editor); return nil }
            if self.editor.page == .editor, event.keyCode == 49, !(self.window.firstResponder is NSTextView), event.modifierFlags.intersection([.command,.control,.option]).isEmpty {
                if !event.isARepeat { self.editor.toggle() }
                return nil
            }
            return event
        }
    }

    private func menu() {
        let bar = NSMenu()
        func section(_ title:String) -> NSMenu {
            let item = bar.addItem(withTitle:title,action:nil,keyEquivalent:"")
            let sub = NSMenu(title:title)
            item.submenu = sub
            return sub
        }
        let app = section("SampleGrab")
        app.addItem(withTitle:tr("Настройки…","Settings…"),action:#selector(Editor.showSettings),keyEquivalent:",").target = editor
        app.addItem(.separator())
        app.addItem(withTitle:tr("Скрыть SampleGrab","Hide SampleGrab"),action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:tr("Завершить SampleGrab","Quit SampleGrab"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file = section(tr("Файл","File"))
        file.addItem(withTitle:tr("Открыть…","Open…"),action:#selector(choose),keyEquivalent:"o").target = self
        file.addItem(withTitle:tr("Сохранить","Save"),action:#selector(save),keyEquivalent:"s").target = self
        file.addItem(withTitle:tr("Закрыть","Close"),action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let edit = section(tr("Правка","Edit"))
        edit.addItem(withTitle:tr("Отменить","Undo"),action:Selector(("undo:")),keyEquivalent:"z")
        edit.addItem(withTitle:tr("Вырезать","Cut"),action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        edit.addItem(withTitle:tr("Копировать","Copy"),action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        edit.addItem(withTitle:tr("Вставить","Paste"),action:#selector(paste),keyEquivalent:"v").target = self
        edit.addItem(withTitle:tr("Выделить всё","Select All"),action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
    }
    @objc func choose() { editor.choose() }
    @objc func save() { if editor.page == .editor { editor.export(drag:false) } }
    @objc func paste() {
        if let field = window.firstResponder as? NSTextView { field.pasteAsPlainText(nil) }
        else if editor.job == nil && editor.page == .editor { editor.paste.click() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if let job = editor.job { quitting = true; job.cancel(); return .terminateLater }
        return .terminateNow
    }
    func applicationWillTerminate(_ notification: Notification) {
        editor.startupCheck?.cancel()
        editor.stopPlayback()
        editor.wave.track = nil
    }
}
let app = NSApplication.shared
let delegate = App()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
