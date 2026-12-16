import AppKit

// The editor stays live beneath the spectrum and receives the first click.
final class Opening: NSView {
    private let field = Bundle.main.url(forResource:"Signal",withExtension:"png").flatMap(NSImage.init(contentsOf:))
    private var timer: Timer?
    private var start: TimeInterval = 0
    private(set) var phase: Double = 0
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func play() {
        autoresizingMask = [.width,.height]
        start = ProcessInfo.processInfo.systemUptime
        let tick = Timer(timeInterval:1.0/60,repeats:true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            self.advance((ProcessInfo.processInfo.systemUptime-self.start)/1.5)
        }
        timer = tick
        RunLoop.main.add(tick,forMode:.common)
    }
    func finish() {
        timer?.invalidate()
        timer = nil
        removeFromSuperview()
    }
    private func ease(_ t: Double) -> Double {
        let v = min(1,max(0,t))
        return v*v*(3-2*v)
    }
    func advance(_ time: Double) {
        phase = time
        if time >= 1 { finish(); return }
        alphaValue = 1-ease((time-0.76)/0.24)
        needsDisplay = true
    }
    override func draw(_ dirty: NSRect) {
        let w = bounds.width, h = bounds.height, t = phase
        let s = min(w/820,h/600), k = max(w/960,h/720)*1.14
        box(bounds,.black)
        field?.draw(in:NSRect(x:w/2-(426+104*t)*k,y:h/2-360*k,width:960*k,height:720*k),
                    from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x:w/2,y:h/2-20*s)
        ctx.scaleBy(x:s,y:s)
        let close = ease((t-0.69)/0.28)
        for i in 0..<112 {
            let a = 2*Double.pi*Double(i)/112
            let angle = a-Double.pi/2+0.24*t
            let pulse = 0.5+0.5*sin(a*5-11*t)*cos(a*3+8*t)
            let noise = 0.5+0.5*sin(89*Double(i)+12*t)
            let reach = 3+6*pulse+7*noise*noise
            let open = ease((t-0.075*(1+cos(a)))/0.23)
            let size = open*(1-close)
            let dot = 1.85*(0.7+0.3*size)
            for j in 0..<Int(ceil(reach)) {
                let r = 65+5.25*Double(j)+(1-open)*(39+17*noise)+close*(40+30*noise)
                let light = (0.60+0.40*noise)*min(1,reach-Double(j))*size
                ctx.setFillColor(gray:light,alpha:1)
                ctx.fillEllipse(in:NSRect(x:cos(angle)*r-dot,y:sin(angle)*r-dot,width:dot*2,height:dot*2))
            }
        }
        let gain = ease(t/0.27)
        ctx.saveGState()
        ctx.scaleBy(x:1+gain*0.47,y:1+gain*0.47)
        for i in -2...2 {
            let height = CGFloat(36-abs(i)*12)
            let x = CGFloat(i)*7.5-height/8-2.5
            shape([NSPoint(x:x,y:height/2),NSPoint(x:x+5,y:height/2),
                   NSPoint(x:x+5+height/4,y:-height/2),NSPoint(x:x+height/4,y:-height/2)],gray(255*gain))
        }
        ctx.restoreGState()
        label("S A M P L E G R A B",NSRect(x:-150,y:163,width:300,height:24),15,gray(255*ease((t-0.10)/0.24)),.medium,mono:true,align:.center)
    }
}
