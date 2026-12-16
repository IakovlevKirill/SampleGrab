import AppKit

final class Wave: NSView {
    var track: Track? { didSet { bars = [] } }
    private var bars = [CGFloat]()
    private var barSize = NSSize.zero
    var selection = 0..<0
    var view = 0..<0 { didSet { bars = []; window?.invalidateCursorRects(for:self) } }
    var position = 0 { didSet { needsDisplay = true } }
    var stage: String? { didSet { needsDisplay = true } }
    var percent: Double?
    var locked = false
    var select: (Range<Int>) -> Void = { _ in }
    var seek: (Int) -> Void = { _ in }
    private enum Drag { case start, end, click, selection }
    private var mode = Drag.click
    private var anchor = 0
    private var origin: CGFloat = 0
    override var isFlipped: Bool { true }
    private func x(_ ms: Int) -> CGFloat { 9 + CGFloat(ms-view.lowerBound) * (bounds.width-18) / CGFloat(max(1,view.count)) }
    private func time(_ px: CGFloat) -> Int {
        let t = view.lowerBound + Int(((px-9)*CGFloat(view.count)/(bounds.width-18)).rounded())
        return min(track?.length ?? 0,max(0,t))
    }
    func zoom(_ factor: Double, at point: Int? = nil) {
        guard let track, !locked else { return }
        let pivot = point ?? (factor < 1 && selection.count < view.count ? selection : view).mid
        let span = min(track.length,max(100, Int(Double(view.count)*factor)))
        let left = min(track.length-span,max(0,pivot-(pivot-view.lowerBound)*span/view.count))
        view = left..<left+span
        needsDisplay = true
    }
    override func scrollWheel(with event: NSEvent) {
        guard let track, !locked else { return }
        let horizontal = event.modifierFlags.contains(.shift) || abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
        if horizontal {
            let delta = event.scrollingDeltaX != 0 ? event.scrollingDeltaX : event.scrollingDeltaY
            let shift = Int(CGFloat(view.count) * delta / (event.hasPreciseScrollingDeltas ? bounds.width : 5))
            let left = min(track.length-view.count,max(0,view.lowerBound-shift))
            view = left..<left+view.count
            needsDisplay = true
        } else if event.scrollingDeltaY != 0 {
            let factor = event.hasPreciseScrollingDeltas ? exp(-event.scrollingDeltaY/150) : event.scrollingDeltaY > 0 ? 0.65 : 1.55
            zoom(factor, at:time(convert(event.locationInWindow,from:nil).x))
        }
    }
    override func magnify(with event: NSEvent) {
        zoom(max(0.1,1-event.magnification), at:time(convert(event.locationInWindow,from:nil).x))
    }
    override func resetCursorRects() {
        guard track != nil, !locked else { return }
        addCursorRect(bounds,cursor:.crosshair)
        for t in [selection.lowerBound,selection.upperBound] {
            addCursorRect(bounds.intersection(NSRect(x:x(t)-9,y:0,width:18,height:bounds.height)),cursor:.resizeLeftRight)
        }
    }
    override func mouseDown(with event: NSEvent) {
        guard track != nil, !locked else { return }
        window?.makeFirstResponder(nil)
        origin = convert(event.locationInWindow, from:nil).x
        anchor = time(origin)
        let a = abs(origin-x(selection.lowerBound)), b = abs(origin-x(selection.upperBound))
        mode = min(a,b) <= 9 ? (a < b ? .start : .end) : .click
    }
    override func mouseDragged(with event: NSEvent) {
        guard track != nil, !locked else { return }
        let px = convert(event.locationInWindow,from:nil).x, t = time(px)
        switch mode {
        case .start: select(min(selection.upperBound-1,t)..<selection.upperBound)
        case .end: select(selection.lowerBound..<max(selection.lowerBound+1,t))
        default:
            if abs(px-origin) > 2 && t != anchor { mode = .selection; select(min(anchor,t)..<max(anchor,t)) }
        }
    }
    override func mouseUp(with event: NSEvent) {
        if track != nil && !locked && mode == .click { seek(anchor) }
    }

    override func draw(_ dirty: NSRect) {
        let w = bounds.width, h = bounds.height
        guard w > 40, h > 40 else { return }
        box(bounds,ink)
        let height = track == nil || stage != nil ? h : h-22, cy = floor(height/2)
        for i in 0...20 {
            let px = round(9+(w-18)*CGFloat(i)/20)
            box(NSRect(x:px,y:0,width:1,height:height), gray(32))
            box(NSRect(x:px,y:0,width:1,height:i%5==0 ? 7 : 3),gray(80))
        }
        for i in 1...3 { box(NSRect(x:0,y:floor(height*CGFloat(i)/4),width:w,height:1),gray(32)) }
        for left in [true,false] {
            for top in [true,false] {
                box(NSRect(x:left ? 0 : w-8,y:top ? 0 : height-1,width:8,height:1),soft)
                box(NSRect(x:left ? 0 : w-1,y:top ? 0 : height-8,width:1,height:8),soft)
            }
        }
        if let stage {
            label(stage,NSRect(x:14,y:cy-31,width:w-28,height:26),15,white,.medium,mono:true,align:.center)
            outline(NSRect(x:w/2-125,y:cy+8,width:250,height:18),soft)
            for i in 0..<40 {
                let on = percent.map { Double(i)/40 < $0 } ?? (i%2 == 0)
                box(NSRect(x:w/2-119+CGFloat(i*6),y:cy+12,width:4,height:10),on ? white : line)
            }
            return
        }
        guard let track else {
            for px in stride(from:10 as CGFloat,to:w-10,by:4) {
                let v = pow(abs(px-w/2)/(w/2),4)*cy*(0.28+0.57*abs(sin(px*2.35)*cos(px*0.044)))
                if v>1 { box(NSRect(x:px,y:cy-v,width:2,height:2*v+1),gray(88)) }
            }
            label(tr("Вставьте ссылку или перетащите файл сюда","Paste a link or drop a file here"),
                  NSRect(x:0,y:cy-32,width:w,height:22),15,white,.semibold,align:.center)
            return
        }
        let a = round(x(selection.lowerBound)), b = round(x(selection.upperBound))
        if b > 0 && a < w {
            box(NSRect(x:a,y:0,width:b-a,height:height).intersection(bounds),gray(48))
        }
        // Avoid rescanning up to two hours of peaks on each playhead update.
        if bars.isEmpty || barSize != bounds.size {
            barSize = bounds.size
            bars = stride(from:9 as CGFloat,to:w-9,by:3).map { px in
                let p = min(track.peaks.count-1,time(px)/10)
                let q = max(p+1,min(track.peaks.count,(time(px+3)+9)/10))
                return max(1,round((track.peaks[p..<q].max() ?? 0)*(cy-9)))
            }
        }
        for (i,v) in bars.enumerated() {
            let px = CGFloat(9+i*3)
            box(NSRect(x:px,y:cy-v,width:2,height:2*v), px >= a && px < b ? white : gray(130))
        }
        for i in 0...4 {
            let t = view.lowerBound+view.count*i/4
            let text = view.count > 10000 && t%1000 == 0 ? String(stamp(t).dropLast(4)) : stamp(t)
            let px = max(0,min(w-80,x(t)-40))
            label(text,NSRect(x:px,y:height,width:80,height:22),10,soft,mono:true,align:i==0 ? .left : i==4 ? .right : .center)
        }
        for px in [a,b] where px >= 0 && px <= w {
            box(NSRect(x:px-1,y:0,width:2,height:height),white)
            box(NSRect(x:px-6,y:cy-14,width:12,height:28),white)
            for d in [-2,1] { box(NSRect(x:px+CGFloat(d),y:cy-6,width:1,height:12),ink) }
        }
        let px = round(x(position))
        if px >= 0 && px <= w {
            box(NSRect(x:px-1,y:0,width:3,height:height),ink)
            box(NSRect(x:px,y:0,width:1,height:height),white)
            shape([NSPoint(x:px-5,y:0),NSPoint(x:px+6,y:0),NSPoint(x:px,y:8)],white)
        }
    }
}
private extension Range where Bound == Int {
    var mid: Int { lowerBound+count/2 }
}
