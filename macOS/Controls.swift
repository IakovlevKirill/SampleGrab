import AppKit

func gray(_ value: CGFloat) -> NSColor { NSColor(white: value / 255, alpha: 1) }
let ink = gray(5), panelFill = gray(14), line = gray(68), soft = gray(184), white = gray(250)
func box(_ rect: NSRect, _ color: NSColor) {
    color.setFill()
    rect.fill()
}
func outline(_ rect: NSRect, _ color: NSColor) {
    color.setStroke()
    NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5)).stroke()
}
func label(_ text: String, _ rect: NSRect, _ size: CGFloat = 13, _ color: NSColor = white,
           _ weight: NSFont.Weight = .regular, mono: Bool = false, align: NSTextAlignment = .left) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = align
    paragraph.lineBreakMode = .byTruncatingTail
    let attr: [NSAttributedString.Key:Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
    let h = ceil((text as NSString).size(withAttributes: attr).height)
    (text as NSString).draw(in: NSRect(x: rect.minX, y: floor(rect.midY - h/2), width: rect.width, height: h + 1), withAttributes: attr)
}
func shape(_ points: [NSPoint], _ fill: NSColor?, _ stroke: NSColor? = nil) {
    let path = NSBezierPath()
    path.move(to: points[0])
    for p in points.dropFirst() { path.line(to: p) }
    if let fill { path.close(); fill.setFill(); path.fill() }
    if let stroke { stroke.setStroke(); path.stroke() }
}
func cutPanel(_ rect: NSRect, _ depth: CGFloat, _ bg: NSColor, _ stroke: NSColor? = nil) {
    let l = rect.minX, r = rect.maxX, t = rect.minY, b = rect.maxY
    shape([NSPoint(x:l,y:t+depth),NSPoint(x:l+depth,y:t),NSPoint(x:r,y:t),
           NSPoint(x:r,y:b-depth),NSPoint(x:r-depth,y:b),NSPoint(x:l,y:b)], bg, stroke)
}
func hatch(x: CGFloat, y: CGFloat, count: Int, height: CGFloat, color: NSColor) {
    for i in 0..<count {
        let start = x + CGFloat(i * 8)
        shape([NSPoint(x:start,y:y+height),NSPoint(x:start+4,y:y+height),
               NSPoint(x:start+4+height/2,y:y),NSPoint(x:start+height/2,y:y)],color)
    }
}
func symbol(_ name: String, in rect: NSRect, size: CGFloat, color: NSColor) {
    let config = NSImage.SymbolConfiguration(pointSize: size, weight: .medium).applying(.init(paletteColors: [color]))
    guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) else { return }
    image.draw(in: NSRect(x: floor(rect.midX - image.size.width/2), y: floor(rect.midY - image.size.height/2),
                          width: image.size.width, height: image.size.height))
}

final class Key: NSButton {
    enum Style { case icon, normal, primary, format, link }
    var style = Style.normal
    var glyph: String?
    var on = false { didSet { needsDisplay = true } }
    var click: () -> Void = {}
    var navigation = false
    private var hover = false
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { isEnabled }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }
    override func mouseEntered(with event: NSEvent) { hover = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hover = false; needsDisplay = true }
    override func resetCursorRects() { if isEnabled { addCursorRect(bounds, cursor: .pointingHand) } }
    @objc func pressed() { click() }
    override func draw(_ dirty: NSRect) {
        let lit = on || style == .primary
        let fg = lit ? ink : !isEnabled ? gray(117) : style == .normal || hover ? white : soft
        let down = isHighlighted && isEnabled
        if navigation {
            if lit || hover {
                (lit ? white : gray(40)).setFill()
                NSBezierPath(roundedRect:bounds,xRadius:9,yRadius:9).fill()
            }
            if let glyph { symbol(glyph,in:NSRect(x:0,y:0,width:44,height:bounds.height),size:16,color:fg) }
            if !title.isEmpty { label(title,NSRect(x:47,y:0,width:bounds.width-48,height:bounds.height),14,fg,.semibold) }
            if window?.firstResponder === self { outline(bounds.insetBy(dx:4,dy:4),fg) }
            return
        }
        if lit {
            box(bounds, !isEnabled ? gray(117) : down ? gray(163) : hover ? gray(216) : white)
        } else if style == .normal || (hover && isEnabled && style != .link) {
            box(bounds, down ? gray(68) : hover && isEnabled ? gray(43) : gray(25))
            outline(bounds, hover && isEnabled ? soft : line)
        }
        let hasText = !title.isEmpty
        if let glyph {
            symbol(glyph, in: hasText ? NSRect(x:10,y:0,width:24,height:bounds.height) : bounds,
                   size: style == .primary ? 17 : 14, color: fg)
        }
        if hasText {
            let offset: CGFloat = glyph == nil ? 0 : 25
            label(title, NSRect(x:offset,y:0,width:bounds.width-offset,height:bounds.height),
                  style == .link ? 11 : 13, fg, style == .link ? .regular : .semibold,
                  mono: style == .format, align: style == .link ? .right : .center)
        }
        if window?.firstResponder === self { outline(bounds.insetBy(dx:3,dy:3),fg) }
    }
}

final class Field: NSTextField {
    var adjust: ((Int) -> Void)?
    override func scrollWheel(with event: NSEvent) {
        guard isEnabled, let adjust, event.scrollingDeltaY != 0 else { super.scrollWheel(with: event); return }
        adjust((event.scrollingDeltaY > 0 ? 1 : -1) * (event.modifierFlags.contains(.shift) ? 1 : 10))
    }
}

final class Volume: NSView {
    var value = 80 { didSet { needsDisplay = true } }
    var change: (Int) -> Void = { _ in }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func mouseDown(with event: NSEvent) { mouseDragged(with: event) }
    override func mouseDragged(with event: NSEvent) {
        let x = convert(event.locationInWindow, from: nil).x
        change(Int((max(0,min(1,(x-3)/(bounds.width-6))) * 100).rounded()))
    }
    override func scrollWheel(with event: NSEvent) {
        if event.scrollingDeltaY != 0 { change(max(0,min(100, value + (event.scrollingDeltaY > 0 ? 5 : -5)))) }
    }
    override func draw(_ dirty: NSRect) {
        let end = (bounds.width-6) * CGFloat(value)/100 + 3
        for x in stride(from: 3 as CGFloat, to: bounds.width-3, by: 6) {
            box(NSRect(x:x,y:bounds.midY-4,width:4,height:8), x < end ? white : line)
        }
        box(NSRect(x:round(end)-2,y:bounds.midY-8,width:4,height:16),white)
    }
}

final class ExportHandle: NSView, NSDraggingSource {
    var ready = false { didSet { needsDisplay = true } }
    var saving = false { didSet { needsDisplay = true } }
    var prepare: () -> Void = {}
    private var start: NSPoint?
    private var dragEvent: NSEvent?
    override var isFlipped: Bool { true }
    override func resetCursorRects() { if ready { addCursorRect(bounds, cursor: .openHand) } }
    override func draw(_ dirty: NSRect) {
        cutPanel(bounds,12,ready ? white : gray(125))
        let text = saving ? tr("Создаём файл…","Creating file…") : tr("Перетащите в FL Studio","Drag into FL Studio")
        let width = (text as NSString).size(withAttributes: [.font:NSFont.systemFont(ofSize:15,weight:.bold)]).width
        let x = round(bounds.midX - width/2 - 11)
        for i in 0...1 {
            for j in -1...1 { box(NSRect(x:x+CGFloat(i*6),y:bounds.midY+CGFloat(j*6)-1,width:3,height:3),ink) }
        }
        label(text, bounds.offsetBy(dx:11,dy:0),15,ink,.bold,align:.center)
        hatch(x: bounds.width - 54,y:bounds.midY - 8,count:4,height:16,color:ink)
    }
    override func mouseDown(with event: NSEvent) { start = ready ? event.locationInWindow : nil }
    override func mouseUp(with event: NSEvent) { start = nil; dragEvent = nil }
    override func mouseDragged(with event: NSEvent) {
        guard ready, let start, hypot(start.x-event.locationInWindow.x,start.y-event.locationInWindow.y) > 4 else { return }
        self.start = nil
        dragEvent = event
        prepare()
    }
    func drag(_ file: URL) -> Bool {
        guard NSEvent.pressedMouseButtons & 1 == 1, let event = dragEvent else { return false }
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        let icon = NSWorkspace.shared.icon(forFile: file.path)
        let p = convert(window?.mouseLocationOutsideOfEventStream ?? event.locationInWindow, from: nil)
        dragEvent = nil
        item.setDraggingFrame(NSRect(x:p.x-16,y:p.y-16,width:32,height:32), contents:icon)
        beginDraggingSession(with:[item], event:event, source:self)
        return true
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
}
