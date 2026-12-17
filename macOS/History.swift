import AppKit

struct History {
    struct Entry: Codable {
        let title: String
        let input: URL
    }
    let defaults: UserDefaults
    private let key = "recentTracks"

    var entries: [Entry] {
        guard let data = defaults.data(forKey:key),
              let items = try? JSONDecoder().decode([Entry].self,from:data) else { return [] }
        return Array(items.filter { $0.input.isFileURL || (try? sourceLink($0.input.absoluteString)) != nil }.prefix(20))
    }
    func remember(_ input: URL, title: String) {
        guard input != demo else { return }
        let item = Entry(title:String(title.prefix(120)),input:input)
        let updated = [item] + entries.filter { $0.input != input }.prefix(19)
        defaults.set(try? JSONEncoder().encode(updated),forKey:key)
    }
    func clear() { defaults.removeObject(forKey:key) }
}

extension Editor {
    func historyMenu() -> NSMenu {
        let menu = NSMenu()
        let items = history.entries
        if items.isEmpty {
            menu.addItem(withTitle:tr("История пуста","No recent tracks"),action:nil,keyEquivalent:"")
            return menu
        }
        for item in items {
            let input = item.input
            let source = input.isFileURL ? tr("Файл","File") : input.host ?? ""
            let title = item.title.replacingOccurrences(of:#"\s+"#,with:" ",options:.regularExpression)
            let caption = String(title.prefix(52)) + (title.count > 52 ? "…" : "") + "   ·   " + source
            let row = menu.addItem(withTitle:caption,action:#selector(reopen(_:)),keyEquivalent:"")
            row.target = self
            row.representedObject = input
            row.toolTip = input.isFileURL ? input.path : input.absoluteString
        }
        menu.addItem(.separator())
        menu.addItem(withTitle:tr("Очистить историю","Clear history"),action:#selector(clearHistory),keyEquivalent:"").target = self
        return menu
    }
    @objc func reopen(_ sender: NSMenuItem) {
        guard job == nil, let input = sender.representedObject as? URL else { return }
        if !input.isFileURL { url.stringValue = input.absoluteString }
        open(input)
    }
    @objc func clearHistory() { history.clear() }
}
