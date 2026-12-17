import AppKit
import CryptoKit

struct Release: Decodable {
    struct Asset: Decodable {
        let name: String
        let digest: String?
        let size: Int
    }
    let tag_name: String
    let assets: [Asset]
    var version: String { String(tag_name.dropFirst()) }
    static let invalid = Failure(tr("Не удалось проверить обновление.","Could not verify the update."))
    static var installed: String { Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as! String }

    func package(after current: String) throws -> Asset? {
        guard tag_name.range(of:#"^v[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}\z"#,options:.regularExpression) != nil else { throw Self.invalid }
        guard version.compare(current,options:.numeric) == .orderedDescending else { return nil }
        guard let asset = assets.first(where: { $0.name == "SampleGrab-\(version)-macOS-arm64.zip" }),
              (1...536870912).contains(asset.size),
              asset.digest?.range(of:#"^sha256:[a-f0-9]{64}\z"#,options:.regularExpression) != nil else { throw Self.invalid }
        return asset
    }
    static func verify(_ data: Data, asset: Asset) throws {
        guard data.count == asset.size,
              "sha256:" + SHA256.hash(data:data).map({ String(format:"%02x",$0) }).joined() == asset.digest else { throw invalid }
    }

    private static func fetch(_ url: String, to file: URL, max: Int, proxy: Bool, job: Job) throws {
        try job.run("/usr/bin/curl",["-q","--fail","--silent","--show-error","--location","--proto","=https",
            "--connect-timeout","15","--max-time","600","--max-filesize",String(max),"--proxy",proxy ? try proxyURL() : "",
            "--user-agent","SampleGrab/" + installed,"-o",file.path,url],in:file.deletingLastPathComponent())
    }
    static func latest(proxy: Bool, job: Job) throws -> Release {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:file) }
        try fetch("https://api.github.com/repos/IakovlevKirill/SampleGrab/releases/latest",to:file,max:2097152,proxy:proxy,job:job)
        return try JSONDecoder().decode(Release.self,from:Data(contentsOf:file))
    }

    func prepare(_ asset: Asset, proxy: Bool, job: Job) throws -> URL {
        let fm = FileManager.default
        let folder = fm.urls(for:.downloadsDirectory,in:.userDomainMask)[0].appendingPathComponent("SampleGrab-\(version)-\(UUID().uuidString.prefix(8))")
        try fm.createDirectory(at:folder,withIntermediateDirectories:false)
        do {
            let zip = folder.appendingPathComponent(asset.name)
            let app = folder.appendingPathComponent("SampleGrab.app")
            try Self.fetch("https://github.com/IakovlevKirill/SampleGrab/releases/download/\(tag_name)/\(asset.name)",to:zip,max:asset.size,proxy:proxy,job:job)
            try Self.verify(Data(contentsOf:zip,options:.mappedIfSafe),asset:asset)
            try job.run("/usr/bin/ditto",["-x","-k",zip.path,folder.path],in:folder)
            try fm.removeItem(at:zip)
            try job.run("/usr/bin/codesign",["--verify","--strict","--deep",app.path],in:folder)
            guard let bundle = Bundle(url:app), bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
                  bundle.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String == version else { throw Self.invalid }
            try job.check()
            return app
        } catch {
            try? fm.removeItem(at:folder)
            throw error
        }
    }

    static func automatic(in defaults: UserDefaults = .standard) -> Bool {
        !defaults.bool(forKey:"hideUpdatePrompts")
    }
    static func suppress(_ value: Bool, in defaults: UserDefaults = .standard) {
        defaults.set(value,forKey:"hideUpdatePrompts")
    }
    static func swap(_ staged: URL, _ installed: URL) -> Bool {
        renamex_np(staged.path,installed.path,UInt32(RENAME_SWAP)) == 0
    }
}

extension Editor {
    // A background lookup never takes over the editor's import/export job.
    func checkAtLaunch() {
        guard Release.automatic() else { return }
        let probe = Job(), proxy = useProxy
        startupCheck = probe
        DispatchQueue.global(qos:.utility).async { [weak self] in
            guard let release = try? Release.latest(proxy:proxy,job:probe),
                  let asset = try? release.package(after:Release.installed),
                  Release.automatic() else { return }
            DispatchQueue.main.async { [weak self] in
                self?.offerWhenIdle(release,asset,probe:probe)
            }
        }
    }

    private func offerWhenIdle(_ release: Release, _ asset: Release.Asset, probe: Job) {
        guard startupCheck === probe, let app = NSApp.delegate as? App, !app.quitting else { return }
        guard app.opening?.superview == nil, window?.isKeyWindow == true, NSApp.modalWindow == nil,
              job == nil, !player.playing, NSEvent.pressedMouseButtons == 0 else {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.75) { [weak self] in
                self?.offerWhenIdle(release,asset,probe:probe)
            }
            return
        }
        startupCheck = nil
        if Release.automatic() { offerUpdate(release,asset) }
    }

    func checkUpdate() {
        guard job == nil else { return }
        startupCheck?.cancel()
        startupCheck = nil
        let proxy = useProxy
        notify(tr("Проверяем обновления…","Checking for updates…"))
        run({ try Release.latest(proxy:proxy,job:$0) }) { [weak self] release in
            guard let self, (NSApp.delegate as? App)?.quitting != true else { return }
            do {
                guard let asset = try release.package(after:Release.installed) else {
                    let title = "SampleGrab \(Release.installed)  ·  " + tr("У вас последняя версия","Up to date")
                    self.notify(title)
                    if !Release.automatic() {
                        let alert = NSAlert()
                        alert.messageText = title
                        alert.informativeText = tr("Включить проверку обновлений при запуске?","Check for updates at startup?")
                        alert.addButton(withTitle:tr("Нет","No"))
                        alert.addButton(withTitle:tr("Да","Yes"))
                        if alert.runModal() == .alertSecondButtonReturn { Release.suppress(false) }
                    }
                    return
                }
                self.offerUpdate(release,asset)
            } catch { self.failure(error) }
        }
    }

    func updateAlert(_ release: Release, _ asset: Release.Asset, suppressed: Bool) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = "SampleGrab \(Release.installed) → \(release.version)"
        alert.informativeText = tr("Скачать обновление и перезапустить приложение? Текущее выделение не сохранится.","Download the update and restart? The current selection will be lost.")
        alert.addButton(withTitle:tr("Позже","Later"))
        alert.addButton(withTitle:tr("Обновить","Update") + " (\(asset.size/1000000) MB)")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = tr("Больше не показывать","Don’t show again")
        alert.suppressionButton?.state = suppressed ? .on : .off
        return alert
    }
    private func offerUpdate(_ release: Release, _ asset: Release.Asset) {
        let proxy = useProxy
        let alert = updateAlert(release,asset,suppressed:!Release.automatic())
        let result = alert.runModal()
        Release.suppress(alert.suppressionButton?.state == .on)
        guard result == .alertSecondButtonReturn else {
            notify(tr("Обновление доступно по кнопке «Обновить».","Use Update when you’re ready."))
            return
        }
        notify(tr("Загружаем обновление…","Downloading update…"))
        run({ try release.prepare(asset,proxy:proxy,job:$0) }) { app in self.applyUpdate(app) }
    }

    private func applyUpdate(_ staged: URL) {
        let current = Bundle.main.bundleURL
        guard (NSApp.delegate as? App)?.quitting != true else { return }
        guard Release.swap(staged,current) else {
            NSWorkspace.shared.activateFileViewerSelecting([staged])
            notify(tr("Закройте SampleGrab и замените приложение в Finder.","Quit SampleGrab and replace the app in Finder."))
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at:current,configuration:config) { app,error in
            DispatchQueue.main.async {
                if app != nil {
                    try? FileManager.default.trashItem(at:staged,resultingItemURL:nil)
                    _ = rmdir(staged.deletingLastPathComponent().path)
                    NSApp.terminate(nil)
                } else {
                    if !Release.swap(staged,current) { NSWorkspace.shared.activateFileViewerSelecting([staged]) }
                    self.failure(error ?? Release.invalid)
                }
            }
        }
    }
}
