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

private final class ListBody: NSView {
    override var isFlipped: Bool { true }
}

final class HistoryPage: NSView {
    private let history: History
    private let clear = Key(), scroll = NSScrollView(), body = ListBody()
    private(set) var items = [History.Entry]()
    var reopen: (URL) -> Void = { _ in }
    override var isFlipped: Bool { true }

    init(history:History) {
        self.history = history
        super.init(frame:.zero)
        scroll.documentView = body
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        addSubview(scroll)
        clear.setup(tr("Очистить историю","Clear history")) { [weak self] in
            self?.history.clear()
            self?.reload()
        }
        addSubview(clear)
        reload()
    }
    required init?(coder:NSCoder) { fatalError() }
    private func reload() {
        items = history.entries
        body.subviews.forEach { $0.removeFromSuperview() }
        for entry in items {
            let row = TrackRow(frame:.zero)
            row.entry = entry
            row.toolTip = entry.input.isFileURL ? entry.input.path : entry.input.absoluteString
            row.setAccessibilityLabel(entry.title)
            row.isBordered = false
            row.target = self
            row.action = #selector(openRow(_:))
            body.addSubview(row)
        }
        clear.isEnabled = !items.isEmpty
        scroll.isHidden = items.isEmpty
        needsDisplay = true
        needsLayout = true
    }
    @objc private func openRow(_ sender: TrackRow) { reopen(sender.entry.input) }
    override func layout() {
        super.layout()
        clear.frame = NSRect(x:bounds.width-164,y:4,width:164,height:34)
        scroll.frame = NSRect(x:0,y:54,width:bounds.width,height:max(0,bounds.height-54))
        body.frame.size = NSSize(width:scroll.contentSize.width,height:CGFloat(items.count)*68)
        for (i,row) in body.subviews.enumerated() {
            row.frame = NSRect(x:0,y:CGFloat(i)*68,width:body.bounds.width-12,height:62)
        }
    }
    override func draw(_ dirty:NSRect) {
        label(tr("Последние треки","Recent tracks") + "   ·   \(items.count) / 20",NSRect(x:0,y:0,width:bounds.width-170,height:42),13,soft)
        if items.isEmpty {
            symbol("clock.arrow.circlepath",in:NSRect(x:0,y:bounds.midY-60,width:bounds.width,height:45),size:28,color:soft)
            label(tr("История пуста","No recent tracks"),NSRect(x:0,y:bounds.midY-8,width:bounds.width,height:26),17,white,.semibold,align:.center)
            label(tr("Здесь появятся открытые файлы и ссылки.","Files and links you open will appear here."),NSRect(x:0,y:bounds.midY+18,width:bounds.width,height:22),13,soft,align:.center)
        }
    }
}

private final class TrackRow: NSButton {
    var entry: History.Entry!
    override var isFlipped: Bool { true }
    override func resetCursorRects() { addCursorRect(bounds,cursor:.pointingHand) }
    override func draw(_ dirty:NSRect) {
        let file = entry.input.isFileURL, w = bounds.width
        let card = NSBezierPath(roundedRect:bounds.insetBy(dx:0.5,dy:0.5),xRadius:10,yRadius:10)
        (isHighlighted ? gray(48) : panelFill).setFill(); card.fill()
        gray(55).setStroke(); card.stroke()
        symbol(file ? "doc" : "link",in:NSRect(x:12,y:0,width:32,height:62),size:16,color:soft)
        label(entry.title.replacingOccurrences(of:#"\s+"#,with:" ",options:.regularExpression),NSRect(x:54,y:9,width:w-106,height:23),15,white,.semibold)
        label(file ? entry.input.path : entry.input.absoluteString,NSRect(x:54,y:32,width:w-106,height:19),12,soft)
        symbol("arrow.right",in:NSRect(x:w-44,y:0,width:32,height:62),size:15,color:white)
    }
}
