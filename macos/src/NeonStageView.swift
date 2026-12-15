import AppKit
import CoreGraphics
import CoreText
import Foundation
import QuartzCore

final class NeonStageView: NSView {
    static let stageW: CGFloat = 1000.0
    static let stageH: CGFloat = 562.5

    override var isFlipped: Bool { true }

    private let cfg: LauncherConfig
    private let launcher: AppLauncher
    private let onRequestClickThrough: () -> Void
    private let onFinished: () -> Void

    private var startTime: CFTimeInterval = 0
    private var skipStartSec: Double = -1
    private var fadeOutStartSec: Double = -1
    private var finished = false
    private var launchTriggered = false
    private var hasActivatedApp = false

    private var displayLinkObj: AnyObject?
    private var fallbackTimer: Timer?

    // Stage & backdrop layers
    private let backdropLayer = CALayer()
    private let stageLayer = CALayer()
    private var renderScale: CGFloat = 2.0

    // Registered custom fonts
    private var mashanFontDesc: CTFontDescriptor?
    private var wenkaiFontDesc: CTFontDescriptor?

    // Flowing text gradient nodes
    private struct GradientTextNode {
        let container: CALayer
        let gradient: CAGradientLayer
        let maskLayer: CALayer
        let size: CGSize
    }
    private var headlineGradLayers: [CAGradientLayer] = []
    private var subGradLayers: [CAGradientLayer] = []

    // Act 1
    private let act1Panel = CALayer()
    private let act1UnderlineMask = CAShapeLayer()

    // Act 2
    private let act2Panel = CALayer()
    private var act2QuoteLayer: CALayer!
    private let act2DotsLayer = CALayer()

    // Act 3
    private let inkLayer = CALayer()
    private var inkGradLayers: [CAGradientLayer] = []
    private let penTipOrb = CALayer()

    private struct StrokeData {
        let points: [CGPoint]
        let dists: [Double]
        let length: Double
        let visualLength: Double
        let startDist: Double
        let layerShapes: [CAShapeLayer] // 5 layers (4 masked neon + 1 white core)
    }
    private var strokes: [StrokeData] = []
    private var totalVisualLen: Double = 0

    private struct TrailMote {
        let dot: CALayer
        let age: Double
        let dx: Double
        let dy: Double
    }
    private var trailMotes: [TrailMote] = []

    private struct GatherMote {
        let dot: CALayer
        let startPos: CGPoint
        let endPos: CGPoint
        let delay: Double
        let bend: Double
    }
    private var gatherMotes: [GatherMote] = []

    // Act 4
    private let heroLogoHost = CALayer()
    private let heroArchGrad = CAGradientLayer()
    private let endingPanel = CALayer()
    private var endingSubLayer: CALayer!

    init(
        frame: NSRect,
        cfg: LauncherConfig,
        launcher: AppLauncher,
        screenScale: CGFloat,
        onRequestClickThrough: @escaping () -> Void,
        onFinished: @escaping () -> Void
    ) {
        self.cfg = cfg
        self.launcher = launcher
        self.onRequestClickThrough = onRequestClickThrough
        self.onFinished = onFinished
        super.init(frame: frame)

        wantsLayer = true
        let uniformScale = min(frame.width / Self.stageW, frame.height / Self.stageH)
        self.renderScale = max(2.0, min(4.0, screenScale * max(1.0, uniformScale)))

        registerBundledFonts()
        buildScene()
        layoutStage(in: frame.size)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        layoutStage(in: bounds.size)
    }

    private func layoutStage(in size: CGSize) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        backdropLayer.frame = CGRect(origin: .zero, size: size)
        let s = min(size.width / Self.stageW, size.height / Self.stageH)
        stageLayer.bounds = CGRect(x: 0, y: 0, width: Self.stageW, height: Self.stageH)
        stageLayer.position = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        stageLayer.transform = CATransform3DMakeScale(s, s, 1.0)
        CATransaction.commit()
    }

    // MARK: - Private Process-Only Font Loading

    private func registerBundledFonts() {
        let cfgURL = cfg.loadedConfigPath.map { URL(fileURLWithPath: $0) }
        guard let fontsDir = LauncherConfig.resolveFontsDirectory(configFile: cfgURL) else { return }

        let mashanUrl = fontsDir.appendingPathComponent("ma-shan-zheng.ttf")
        if FileManager.default.fileExists(atPath: mashanUrl.path) {
            CTFontManagerRegisterFontsForURL(mashanUrl as CFURL, .process, nil)
            if let descs = CTFontManagerCreateFontDescriptorsFromURL(mashanUrl as CFURL) as? [CTFontDescriptor],
               let first = descs.first {
                mashanFontDesc = first
            }
        }

        let wenkaiUrl = fontsDir.appendingPathComponent("LXGWWenKai-Light.ttf")
        if FileManager.default.fileExists(atPath: wenkaiUrl.path) {
            CTFontManagerRegisterFontsForURL(wenkaiUrl as CFURL, .process, nil)
            if let descs = CTFontManagerCreateFontDescriptorsFromURL(wenkaiUrl as CFURL) as? [CTFontDescriptor],
               let first = descs.first {
                wenkaiFontDesc = first
            }
        }
    }

    private func makeScriptEnFont(size: CGFloat) -> NSFont {
        if let f = NSFont(name: "SnellRoundhand", size: size * 1.12) { return f }
        if let f = NSFont(name: "Snell Roundhand", size: size * 1.12) { return f }
        if let f = NSFont(name: "SavoyeLetPlain", size: size * 1.25) { return f }
        if let f = NSFont(name: "Georgia-Italic", size: size) { return f }
        return NSFont.systemFont(ofSize: size, weight: .light)
    }

    private func makeModernEnFont(size: CGFloat) -> NSFont {
        if let f = NSFont(name: "AvenirNext-Regular", size: size) { return f }
        if let f = NSFont(name: "Futura-Medium", size: size) { return f }
        return NSFont.systemFont(ofSize: size, weight: .regular)
    }

    private func makeMashanFont(size: CGFloat) -> NSFont {
        if let desc = mashanFontDesc {
            return CTFontCreateWithFontDescriptor(desc, size, nil) as NSFont
        }
        if let f = NSFont(name: "PingFangSC-Regular", size: size) { return f }
        return NSFont.systemFont(ofSize: size)
    }

    private func makeWenkaiFont(size: CGFloat) -> NSFont {
        if let desc = wenkaiFontDesc {
            return CTFontCreateWithFontDescriptor(desc, size, nil) as NSFont
        }
        if let f = NSFont(name: "PingFangSC-Light", size: size) { return f }
        return NSFont.systemFont(ofSize: size, weight: .light)
    }

    // MARK: - Copy Selection

    private func buildAct1Greeting() -> String {
        if !cfg.greetingEn.isEmpty { return cfg.greetingEn }
        if cfg.userNameEn.isEmpty { return "Hello" }
        return "Hello " + cfg.userNameEn
    }

    private func appendZhName(_ prefix: String, _ nameZh: String) -> String {
        nameZh.isEmpty ? prefix : "\(prefix)  \(nameZh)"
    }

    private func selectCopy() -> (String, String) {
        let hour = Calendar.current.component(.hour, from: Date())
        let nameZh = cfg.userNameZh
        var greeting: String
        let quote: String

        if hour < 5 || hour >= 22 {
            greeting = appendZhName("夜深了", nameZh)
            quote = cfg.nightQuotes.randomElement() ?? "夜色正好  灵感未眠"
        } else if hour < 11 {
            greeting = Double.random(in: 0..<1) < 0.65 ? appendZhName("早上好", nameZh) : appendZhName("欢迎回来", nameZh)
            quote = cfg.dayQuotes.randomElement() ?? "新的灵感  正在苏醒"
        } else if hour < 14 {
            greeting = Double.random(in: 0..<1) < 0.55 ? appendZhName("中午好", nameZh) : appendZhName("欢迎回来", nameZh)
            quote = cfg.dayQuotes.randomElement() ?? "新的灵感  正在苏醒"
        } else if hour < 18 {
            greeting = Double.random(in: 0..<1) < 0.55 ? appendZhName("下午好", nameZh) : appendZhName("欢迎回来", nameZh)
            quote = cfg.dayQuotes.randomElement() ?? "新的灵感  正在苏醒"
        } else {
            greeting = Double.random(in: 0..<1) < 0.50 ? appendZhName("晚上好", nameZh) : appendZhName("欢迎回来", nameZh)
            quote = cfg.dayQuotes.randomElement() ?? "新的灵感  正在苏醒"
        }

        if !cfg.greetingZhOverride.isEmpty {
            greeting = cfg.greetingZhOverride
        }
        return (greeting, quote)
    }

    private func spaceOutSub(_ s: String) -> String {
        let chars = Array(s)
        guard !chars.isEmpty else { return s }
        var out = ""
        for i in 0..<chars.count {
            out.append(chars[i])
            if i < chars.count - 1 && chars[i] != " " && chars[i + 1] != " " {
                out.append("\u{200A}")
            }
        }
        return out
    }

    // MARK: - Gradient & Image Helpers

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(red: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
    }

    private static func makeMirroredStops(_ colors: [(CGFloat, CGColor)]) -> ([CGColor], [NSNumber]) {
        // Mirror [0..1] into [0..0.5] and reverse into [0.5..1] to emulate WPF SpreadMethod.Reflect cleanly
        var outColors: [CGColor] = []
        var outLocs: [NSNumber] = []
        for (pos, col) in colors {
            outColors.append(col)
            outLocs.append(NSNumber(value: Double(pos * 0.5)))
        }
        for (pos, col) in colors.reversed().dropFirst() {
            outColors.append(col)
            outLocs.append(NSNumber(value: Double(1.0 - pos * 0.5)))
        }
        return (outColors, outLocs)
    }

    private func renderBackdropImage() -> CGImage? {
        let w = 640
        let h = 360
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        // Flip so Y-down (0.5, 0.43) matches WPF paperWhite
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        let center = CGPoint(x: CGFloat(w) * 0.5, y: CGFloat(h) * 0.43)
        let radius = CGFloat(w) * 0.78
        if let grad = CGGradient(
            colorsSpace: cs,
            colors: [Self.rgb(255, 255, 255), Self.rgb(246, 246, 250)] as CFArray,
            locations: [0.15, 1.0]
        ) {
            ctx.drawRadialGradient(
                grad, startCenter: center, startRadius: 0,
                endCenter: center, endRadius: radius,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        return ctx.makeImage()
    }

    private func renderPenTipImage() -> CGImage? {
        let px = Int(ceil(24.0 * renderScale))
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let c = CGPoint(x: CGFloat(px) * 0.5, y: CGFloat(px) * 0.5)
        let r = CGFloat(px) * 0.5
        if let grad = CGGradient(
            colorsSpace: cs,
            colors: [
                Self.rgb(255, 255, 255, 1.0),
                Self.rgb(169, 200, 255, 230.0 / 255.0),
                Self.rgb(121, 167, 255, 0.0)
            ] as CFArray,
            locations: [0.0, 0.35, 1.0]
        ) {
            ctx.drawRadialGradient(grad, startCenter: c, startRadius: 0, endCenter: c, endRadius: r, options: [])
        }
        return ctx.makeImage()
    }

    /// Renders attributed text as a high-DPI alpha mask CGImage with generous overhang padding.
    private func renderTextMask(text: String, font: NSFont, extraPadX: CGFloat = 44, extraPadY: CGFloat = 20) -> (CGImage, CGSize)? {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let typographicW = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let bounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])

        let contentW = max(typographicW, bounds.width + max(0, -bounds.origin.x))
        let contentH = max(ascent + descent, bounds.height)
        let logicalW = ceil(contentW + extraPadX * 2)
        let logicalH = ceil(contentH + extraPadY * 2)

        let pxW = max(2, Int(ceil(logicalW * renderScale)))
        let pxH = max(2, Int(ceil(logicalH * renderScale)))
        let cs = CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil, width: pxW, height: pxH, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.scaleBy(x: renderScale, y: renderScale)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.setAllowsFontSmoothing(true)
        ctx.setShouldSmoothFonts(true)

        // Draw centered horizontally and vertically in standard Y-up CoreText coordinates
        let drawX = (logicalW - typographicW) * 0.5
        let baselineY = (logicalH - (ascent + descent)) * 0.5 + descent
        ctx.textPosition = CGPoint(x: drawX, y: baselineY)
        CTLineDraw(line, ctx)

        guard let img = ctx.makeImage() else { return nil }
        return (img, CGSize(width: logicalW, height: logicalH))
    }

    private func makeFlowingTextNode(
        text: String,
        font: NSFont,
        isHeadline: Bool,
        withSoftGlow: Bool
    ) -> GradientTextNode {
        let container = CALayer()
        let grad = CAGradientLayer()
        let maskLayer = CALayer()

        guard let (img, sz) = renderTextMask(text: text, font: font) else {
            return GradientTextNode(container: container, gradient: grad, maskLayer: maskLayer, size: .zero)
        }

        container.bounds = CGRect(origin: .zero, size: sz)

        if isHeadline {
            let (cols, locs) = Self.makeMirroredStops([
                (0.00, Self.rgb(234, 67, 53)),
                (0.20, Self.rgb(251, 133, 24)),
                (0.36, Self.rgb(245, 178, 12)),
                (0.56, Self.rgb(46, 174, 92)),
                (0.76, Self.rgb(28, 178, 218)),
                (0.88, Self.rgb(66, 133, 244)),
                (1.00, Self.rgb(147, 88, 247))
            ])
            grad.colors = cols
            grad.locations = locs
            grad.startPoint = CGPoint(x: 0.0, y: 0.2)
            grad.endPoint = CGPoint(x: 2.0, y: 0.8)
            headlineGradLayers.append(grad)
        } else {
            let (cols, locs) = Self.makeMirroredStops([
                (0.00, Self.rgb(98, 128, 232)),
                (0.50, Self.rgb(152, 108, 226)),
                (1.00, Self.rgb(218, 104, 148))
            ])
            grad.colors = cols
            grad.locations = locs
            grad.startPoint = CGPoint(x: 0.0, y: 0.5)
            grad.endPoint = CGPoint(x: 2.0, y: 0.5)
            subGradLayers.append(grad)
        }

        grad.frame = CGRect(origin: .zero, size: sz)
        grad.contentsScale = renderScale

        maskLayer.frame = CGRect(origin: .zero, size: sz)
        maskLayer.contents = img
        maskLayer.contentsScale = renderScale
        // CoreGraphics creates top-down image buffer; inside a flipped CALayer hierarchy
        // CALayer maps contents top-to-bottom naturally when isGeometryFlipped is inherited.
        grad.mask = maskLayer

        if withSoftGlow {
            // Wrapper applies subtle blue-violet glow around the masked gradient text
            let glowWrap = CALayer()
            glowWrap.frame = CGRect(origin: .zero, size: sz)
            glowWrap.shadowColor = Self.rgb(124, 146, 245)
            glowWrap.shadowRadius = 9.0
            glowWrap.shadowOffset = .zero
            glowWrap.shadowOpacity = 0.22
            glowWrap.addSublayer(grad)
            container.addSublayer(glowWrap)
        } else {
            container.addSublayer(grad)
        }

        return GradientTextNode(container: container, gradient: grad, maskLayer: maskLayer, size: sz)
    }

    // MARK: - Scene Construction

    private func buildScene() {
        guard let rootLayer = self.layer else { return }
        rootLayer.backgroundColor = NSColor.clear.cgColor

        backdropLayer.contents = renderBackdropImage()
        backdropLayer.contentsGravity = .resize
        backdropLayer.opacity = 0.0
        rootLayer.addSublayer(backdropLayer)

        stageLayer.masksToBounds = false
        backdropLayer.addSublayer(stageLayer)

        let (greeting, quote) = selectCopy()

        buildAct1()
        buildAct2(greeting: greeting, quote: quote)
        buildAct3()
        buildAct4()
    }

    private func buildAct1() {
        act1Panel.bounds = CGRect(x: 0, y: 0, width: Self.stageW, height: 150)
        act1Panel.position = CGPoint(x: Self.stageW * 0.5, y: 274)
        act1Panel.opacity = 0.0

        let helloNode = makeFlowingTextNode(
            text: buildAct1Greeting(),
            font: makeScriptEnFont(size: 68),
            isHeadline: true,
            withSoftGlow: true
        )
        helloNode.container.position = CGPoint(x: Self.stageW * 0.5, y: 54)
        act1Panel.addSublayer(helloNode.container)

        // Google 4-color quadratic curve underline: M 3,6 Q 108,0 217,5
        let underGrad = CAGradientLayer()
        underGrad.frame = CGRect(x: (Self.stageW - 220) * 0.5, y: 118, width: 220, height: 12)
        underGrad.colors = [
            Self.rgb(66, 133, 244),
            Self.rgb(234, 67, 53),
            Self.rgb(251, 188, 5),
            Self.rgb(52, 168, 83)
        ]
        underGrad.locations = [0.0, 0.34, 0.65, 1.0]
        underGrad.startPoint = CGPoint(x: 0, y: 0.5)
        underGrad.endPoint = CGPoint(x: 1, y: 0.5)

        let underPath = CGMutablePath()
        underPath.move(to: CGPoint(x: 3, y: 7))
        underPath.addQuadCurve(to: CGPoint(x: 217, y: 6), control: CGPoint(x: 108, y: 1))

        act1UnderlineMask.frame = CGRect(x: 0, y: 0, width: 220, height: 12)
        act1UnderlineMask.path = underPath
        act1UnderlineMask.fillColor = nil
        act1UnderlineMask.strokeColor = NSColor.white.cgColor
        act1UnderlineMask.lineWidth = 2.4
        act1UnderlineMask.lineCap = .round
        act1UnderlineMask.strokeStart = 0.0
        act1UnderlineMask.strokeEnd = 0.0
        act1UnderlineMask.contentsScale = renderScale
        underGrad.mask = act1UnderlineMask
        act1Panel.addSublayer(underGrad)

        stageLayer.addSublayer(act1Panel)
    }

    private func buildAct2(greeting: String, quote: String) {
        act2Panel.bounds = CGRect(x: 0, y: 0, width: Self.stageW, height: 185)
        act2Panel.position = CGPoint(x: Self.stageW * 0.5, y: 278)
        act2Panel.opacity = 0.0

        let greetNode = makeFlowingTextNode(
            text: greeting,
            font: makeMashanFont(size: 64),
            isHeadline: true,
            withSoftGlow: true
        )
        greetNode.container.position = CGPoint(x: Self.stageW * 0.5, y: 54)
        act2Panel.addSublayer(greetNode.container)

        let quoteNode = makeFlowingTextNode(
            text: spaceOutSub(quote),
            font: makeWenkaiFont(size: 19),
            isHeadline: false,
            withSoftGlow: false
        )
        quoteNode.container.position = CGPoint(x: Self.stageW * 0.5, y: 118)
        quoteNode.container.opacity = 0.0
        act2QuoteLayer = quoteNode.container
        act2Panel.addSublayer(quoteNode.container)

        // 4 Google dots
        act2DotsLayer.bounds = CGRect(x: 0, y: 0, width: 64, height: 10)
        act2DotsLayer.position = CGPoint(x: Self.stageW * 0.5, y: 154)
        act2DotsLayer.opacity = 0.0
        let dotCols: [CGColor] = [
            Self.rgb(66, 133, 244),
            Self.rgb(234, 67, 53),
            Self.rgb(251, 188, 5),
            Self.rgb(52, 168, 83)
        ]
        for i in 0..<4 {
            let dot = CALayer()
            dot.bounds = CGRect(x: 0, y: 0, width: 5.5, height: 5.5)
            dot.cornerRadius = 2.75
            dot.backgroundColor = dotCols[i]
            dot.position = CGPoint(x: 10.25 + CGFloat(i) * 14.5, y: 5.0)
            act2DotsLayer.addSublayer(dot)
        }
        act2Panel.addSublayer(act2DotsLayer)
        stageLayer.addSublayer(act2Panel)
    }

    private func mapInkToStage(_ pt: CGPoint) -> CGPoint {
        let scale = 780.0 / 752.0
        return CGPoint(
            x: 110.0 + (pt.x - 58.0) * scale,
            y: 281.25 + (pt.y - 174.0) * scale
        )
    }

    private func sampleCatmullRom(_ pts: [(Double, Double)]) -> [CGPoint] {
        var result: [CGPoint] = []
        if pts.count == 2 {
            for i in 0...4 {
                let t = Double(i) / 4.0
                result.append(CGPoint(
                    x: pts[0].0 + (pts[1].0 - pts[0].0) * t,
                    y: pts[0].1 + (pts[1].1 - pts[0].1) * t
                ))
            }
            return result
        }

        let steps = 8
        for i in 0..<(pts.count - 1) {
            let p0 = pts[max(0, i - 1)]
            let p1 = pts[i]
            let p2 = pts[i + 1]
            let p3 = pts[min(pts.count - 1, i + 2)]

            for s in 0..<steps {
                let t = Double(s) / Double(steps)
                let t2 = t * t
                let t3 = t2 * t
                let x = 0.5 * ((2.0 * p1.0) + (-p0.0 + p2.0) * t + (2.0 * p0.0 - 5.0 * p1.0 + 4.0 * p2.0 - p3.0) * t2 + (-p0.0 + 3.0 * p1.0 - 3.0 * p2.0 + p3.0) * t3)
                let y = 0.5 * ((2.0 * p1.1) + (-p0.1 + p2.1) * t + (2.0 * p0.1 - 5.0 * p1.1 + 4.0 * p2.1 - p3.1) * t2 + (-p0.1 + 3.0 * p1.1 - 3.0 * p2.1 + p3.1) * t3)
                result.append(CGPoint(x: x, y: y))
            }
        }
        if let last = pts.last {
            result.append(CGPoint(x: last.0, y: last.1))
        }
        return result
    }

    private func locateOnInk(_ fraction: Double) -> CGPoint {
        guard !strokes.isEmpty else { return CGPoint(x: 500, y: 281.25) }
        let d = clamp01(fraction) * totalVisualLen
        var target = strokes[strokes.count - 1]
        for s in strokes {
            if d <= s.startDist + s.visualLength {
                target = s
                break
            }
        }
        let localFrac = clamp01((d - target.startDist) / target.visualLength)
        let dist = localFrac * target.length
        for i in 1..<target.dists.count {
            if target.dists[i] >= dist {
                let prevD = target.dists[i - 1]
                let segD = max(0.0001, target.dists[i] - prevD)
                let r = (dist - prevD) / segD
                let p0 = target.points[i - 1]
                let p1 = target.points[i]
                return CGPoint(x: p0.x + (p1.x - p0.x) * r, y: p0.y + (p1.y - p0.y) * r)
            }
        }
        return target.points.last ?? CGPoint(x: 500, y: 281.25)
    }

    private func buildAct3() {
        inkLayer.frame = CGRect(x: 0, y: 0, width: Self.stageW, height: Self.stageH)
        inkLayer.opacity = 0.0

        let rawStrokes: [[(Double, Double)]] = [
            [
                (120, 142), (105, 130), (87, 136), (78, 158),
                (82, 181), (99, 185), (118, 166), (126, 139),
                (122, 179), (131, 185), (145, 168),
                (152, 142), (146, 183), (154, 159), (171, 138),
                (187, 146), (183, 179), (194, 185), (214, 164),
                (234, 92), (222, 164), (226, 185), (246, 178), (266, 156),
                (272, 142), (266, 179), (276, 185), (296, 166)
            ],
            [
                (344, 143), (329, 133), (310, 141), (302, 164),
                (310, 183), (330, 176), (346, 145),
                (336, 218), (320, 242), (300, 242), (296, 226),
                (314, 200), (354, 167),
                (368, 140), (376, 138), (387, 144), (385, 178),
                (396, 185), (418, 166),
                (456, 143), (442, 133), (422, 143), (416, 168),
                (424, 184), (444, 174), (458, 143),
                (454, 179), (464, 185), (484, 164),
                (492, 142), (502, 182), (510, 185), (533, 143), (546, 156),
                (558, 142), (552, 179), (562, 185), (582, 164),
                (602, 92), (590, 164), (594, 185), (614, 179), (634, 158),
                (644, 142), (638, 174), (648, 185), (668, 170), (682, 142),
                (672, 218), (656, 244), (636, 242), (636, 224),
                (664, 196), (724, 169), (786, 152)
            ],
            [(208, 121), (232, 117), (256, 114)],
            [(276, 115), (280, 113)],
            [(562, 115), (566, 113)],
            [(578, 121), (602, 117), (626, 114)]
        ]

        let layerWidths: [CGFloat] = [20.0, 13.0, 8.2, 5.2, 1.5]
        let layerAlphas: [Float] = [0.065, 0.12, 0.24, 0.96, 0.78]

        // Create 4 neon gradient layers (each masked by a container holding the 6 stroke CAShapeLayers)
        let (neonCols, neonLocs) = Self.makeMirroredStops([
            (0.00, Self.rgb(234, 67, 53)),
            (0.20, Self.rgb(251, 140, 30)),
            (0.36, Self.rgb(251, 188, 5)),
            (0.60, Self.rgb(52, 168, 83)),
            (0.78, Self.rgb(34, 184, 207)),
            (1.00, Self.rgb(66, 133, 244))
        ])

        var maskContainers: [CALayer] = []
        for k in 0..<4 {
            let grad = CAGradientLayer()
            grad.frame = CGRect(x: 0, y: 0, width: Self.stageW, height: Self.stageH)
            grad.colors = neonCols
            grad.locations = neonLocs
            grad.startPoint = CGPoint(x: 0.12, y: 0.44)
            grad.endPoint = CGPoint(x: 1.64, y: 0.47)
            grad.opacity = layerAlphas[k]
            grad.contentsScale = renderScale

            let maskBox = CALayer()
            maskBox.frame = grad.bounds
            grad.mask = maskBox
            inkLayer.addSublayer(grad)
            inkGradLayers.append(grad)
            maskContainers.append(maskBox)
        }

        // Layer 4: bright white inner core
        let coreContainer = CALayer()
        coreContainer.frame = CGRect(x: 0, y: 0, width: Self.stageW, height: Self.stageH)
        coreContainer.opacity = layerAlphas[4]
        inkLayer.addSublayer(coreContainer)

        let coreWhite = Self.rgb(255, 255, 255, 205.0 / 255.0)

        for raw in rawStrokes {
            let sampled = sampleCatmullRom(raw).map(mapInkToStage)
            var dists: [Double] = [0.0]
            var len: Double = 0.0
            let path = CGMutablePath()
            if let first = sampled.first {
                path.move(to: first)
                for i in 1..<sampled.count {
                    let dx = Double(sampled[i].x - sampled[i - 1].x)
                    let dy = Double(sampled[i].y - sampled[i - 1].y)
                    len += hypot(dx, dy)
                    dists.append(len)
                    path.addLine(to: sampled[i])
                }
            }

            let visualLen = max(len, 24.0)
            let startDist = totalVisualLen
            totalVisualLen += visualLen

            var shapes: [CAShapeLayer] = []
            for k in 0..<layerWidths.count {
                let sh = CAShapeLayer()
                sh.frame = CGRect(x: 0, y: 0, width: Self.stageW, height: Self.stageH)
                sh.path = path
                sh.fillColor = nil
                sh.strokeColor = (k == 4) ? coreWhite : NSColor.white.cgColor
                sh.lineWidth = layerWidths[k]
                sh.lineCap = .round
                sh.lineJoin = .round
                sh.strokeStart = 0.0
                sh.strokeEnd = 0.0
                sh.isHidden = true
                sh.contentsScale = renderScale

                if k < 4 {
                    maskContainers[k].addSublayer(sh)
                } else {
                    coreContainer.addSublayer(sh)
                }
                shapes.append(sh)
            }

            strokes.append(StrokeData(
                points: sampled,
                dists: dists,
                length: len,
                visualLength: visualLen,
                startDist: startDist,
                layerShapes: shapes
            ))
        }

        // Pen-tip radial glowing orb
        penTipOrb.bounds = CGRect(x: 0, y: 0, width: 24, height: 24)
        penTipOrb.contents = renderPenTipImage()
        penTipOrb.contentsScale = renderScale
        penTipOrb.opacity = 0.0
        inkLayer.addSublayer(penTipOrb)

        stageLayer.addSublayer(inkLayer)

        // Particles palette
        let palette6: [CGColor] = [
            Self.rgb(234, 67, 53),
            Self.rgb(251, 188, 5),
            Self.rgb(52, 168, 83),
            Self.rgb(66, 133, 244),
            Self.rgb(123, 97, 255),
            Self.rgb(79, 172, 254)
        ]

        // 26 trailing starlight motes
        for i in 0..<26 {
            let r = 1.3 + deterministicRng(i + 5) * 1.6
            let dot = CALayer()
            dot.bounds = CGRect(x: 0, y: 0, width: r * 2.0, height: r * 2.0)
            dot.cornerRadius = CGFloat(r)
            dot.backgroundColor = palette6[i % 4]
            dot.position = CGPoint(x: -100, y: -100)
            dot.opacity = 0.0
            stageLayer.addSublayer(dot)

            trailMotes.append(TrailMote(
                dot: dot,
                age: 0.06 + Double(i) * 0.024,
                dx: (deterministicRng(i + 8) - 0.5) * 32.0,
                dy: -12.0 - deterministicRng(i + 11) * 26.0
            ))
        }

        // 55 converging arch particles
        for i in 0..<55 {
            let startPos = locateOnInk((Double(i) + 0.5) / 55.0)
            let u = Double(i % 37) / 36.0
            let ax: Double
            let ay: Double
            if u < 0.25 {
                let f = u / 0.25
                ax = mix(-34.0, -18.0, f)
                ay = mix(36.0, 2.0, f)
            } else if u > 0.75 {
                let f = (u - 0.75) / 0.25
                ax = mix(18.0, 34.0, f)
                ay = mix(2.0, 36.0, f)
            } else {
                let a = Double.pi + ((u - 0.25) / 0.50) * Double.pi
                ax = 20.0 * cos(a)
                ay = -8.0 + 26.0 * sin(a)
            }

            let r = 1.5 + deterministicRng(i + 70) * 2.6
            let dot = CALayer()
            dot.bounds = CGRect(x: 0, y: 0, width: r * 2.0, height: r * 2.0)
            dot.cornerRadius = CGFloat(r)
            dot.backgroundColor = palette6[i % 6]
            dot.position = CGPoint(x: -100, y: -100)
            dot.opacity = 0.0
            stageLayer.addSublayer(dot)

            gatherMotes.append(GatherMote(
                dot: dot,
                startPos: startPos,
                endPos: CGPoint(x: 500.0 + ax, y: 232.0 + ay),
                delay: deterministicRng(i + 102) * 0.22,
                bend: (deterministicRng(i + 43) - 0.5) * 135.0
            ))
        }
    }

    private func buildAct4() {
        let archPath = CGMutablePath()
        archPath.move(to: CGPoint(x: 144.248, y: 149.062))
        archPath.addCurve(to: CGPoint(x: 152.685, y: 140.625), control1: CGPoint(x: 151.748, y: 154.688), control2: CGPoint(x: 162.998, y: 150.938))
        archPath.addCurve(to: CGPoint(x: 89.8727, y: 28.125), control1: CGPoint(x: 121.748, y: 110.625), control2: CGPoint(x: 128.310, y: 28.125))
        archPath.addCurve(to: CGPoint(x: 27.0602, y: 140.625), control1: CGPoint(x: 51.4352, y: 28.125), control2: CGPoint(x: 57.9977, y: 110.625))
        archPath.addCurve(to: CGPoint(x: 35.4977, y: 149.062), control1: CGPoint(x: 15.8102, y: 151.875), control2: CGPoint(x: 27.9977, y: 154.688))
        archPath.addCurve(to: CGPoint(x: 89.8727, y: 94.6875), control1: CGPoint(x: 64.5602, y: 129.375), control2: CGPoint(x: 62.6852, y: 94.6875))
        archPath.addCurve(to: CGPoint(x: 144.248, y: 149.062), control1: CGPoint(x: 117.060, y: 94.6875), control2: CGPoint(x: 115.185, y: 129.375))
        archPath.closeSubpath()

        heroLogoHost.bounds = CGRect(x: 0, y: 0, width: 180, height: 180)
        heroLogoHost.position = CGPoint(x: 500.0, y: 224.0)
        heroLogoHost.opacity = 0.0

        // Soft purple arch drop shadow
        let shadowShape = CAShapeLayer()
        shadowShape.frame = CGRect(x: 0, y: 0, width: 180, height: 180)
        shadowShape.path = archPath
        shadowShape.fillColor = Self.rgb(119, 105, 218, 0.01)
        shadowShape.shadowPath = archPath
        shadowShape.shadowColor = Self.rgb(119, 105, 218)
        shadowShape.shadowRadius = 14.0
        shadowShape.shadowOffset = CGSize(width: 0, height: 2)
        shadowShape.shadowOpacity = 0.30
        heroLogoHost.addSublayer(shadowShape)

        // Rotating 5-stop Nebula gradient masked by fixed Arch path
        let archClip = CALayer()
        archClip.frame = CGRect(x: 0, y: 0, width: 180, height: 180)

        let archMask = CAShapeLayer()
        archMask.frame = CGRect(x: 0, y: 0, width: 180, height: 180)
        archMask.path = archPath
        archMask.fillColor = NSColor.white.cgColor
        archMask.contentsScale = renderScale
        archClip.mask = archMask

        heroArchGrad.bounds = CGRect(x: 0, y: 0, width: 280, height: 280)
        heroArchGrad.position = CGPoint(x: 90, y: 90)
        heroArchGrad.colors = [
            Self.rgb(120, 217, 239),
            Self.rgb(114, 169, 244),
            Self.rgb(147, 132, 237),
            Self.rgb(173, 139, 217),
            Self.rgb(213, 140, 174)
        ]
        heroArchGrad.locations = [0.0, 0.25, 0.52, 0.78, 1.0]
        heroArchGrad.startPoint = CGPoint(x: 0.12, y: 0.12)
        heroArchGrad.endPoint = CGPoint(x: 0.88, y: 0.88)
        heroArchGrad.contentsScale = renderScale
        archClip.addSublayer(heroArchGrad)
        heroLogoHost.addSublayer(archClip)

        stageLayer.addSublayer(heroLogoHost)

        // Ending Chinese + English slogans
        endingPanel.bounds = CGRect(x: 0, y: 0, width: Self.stageW, height: 120)
        endingPanel.position = CGPoint(x: Self.stageW * 0.5, y: 356)
        endingPanel.opacity = 0.0

        let endZhNode = makeFlowingTextNode(
            text: cfg.endingTitleZh,
            font: makeMashanFont(size: 48),
            isHeadline: true,
            withSoftGlow: true
        )
        endZhNode.container.position = CGPoint(x: Self.stageW * 0.5, y: 38)
        endingPanel.addSublayer(endZhNode.container)

        let endSubNode = makeFlowingTextNode(
            text: cfg.endingSubtitleEn,
            font: makeModernEnFont(size: 12.5),
            isHeadline: false,
            withSoftGlow: false
        )
        endSubNode.container.position = CGPoint(x: Self.stageW * 0.5, y: 84)
        endSubNode.container.opacity = 0.0
        endingSubLayer = endSubNode.container
        endingPanel.addSublayer(endSubNode.container)

        stageLayer.addSublayer(endingPanel)
    }

    // MARK: - Playback & DisplayLink Loop

    func startAnimation() {
        startTime = CACurrentMediaTime()
        if #available(macOS 14.0, *) {
            let link = self.displayLink(target: self, selector: #selector(handleDisplayLink(_:)))
            link.add(to: .main, forMode: .common)
            displayLinkObj = link
        } else {
            let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                self?.stepFrame()
            }
            RunLoop.main.add(timer, forMode: .common)
            fallbackTimer = timer
        }
    }

    func stopAnimation() {
        if #available(macOS 14.0, *), let link = displayLinkObj as? CADisplayLink {
            link.invalidate()
        }
        displayLinkObj = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil
    }

    func triggerFastFade() {
        guard skipStartSec < 0 else { return }
        let rawSec = max(0, CACurrentMediaTime() - startTime)
        if !launchTriggered {
            launchTriggered = true
            launcher.launchIfNeeded()
        }
        if !hasActivatedApp && !cfg.previewOnly {
            hasActivatedApp = true
            launcher.activateAntigravityWindow()
        }
        onRequestClickThrough()
        skipStartSec = rawSec
    }

    @objc private func handleDisplayLink(_ sender: Any?) {
        stepFrame()
    }

    private func stepFrame() {
        guard !finished else { return }
        let rawSec = max(0, CACurrentMediaTime() - startTime)
        renderAt(rawSec: rawSec, interactive: true)
    }

    /// Renders the scene deterministically at a given raw elapsed time.
    /// Also used by --snapshot for automated visual verification of every act.
    func renderAt(rawSec: Double, interactive: Bool) {
        if interactive && !launchTriggered && rawSec >= cfg.launchDelaySec * cfg.speedScale {
            launchTriggered = true
            launcher.launchIfNeeded()
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        if interactive && skipStartSec >= 0 {
            let skipP = clamp01((rawSec - skipStartSec) / 0.28)
            backdropLayer.opacity = Float(1.0 - easeInCubic(skipP))
            if skipP >= 1.0 {
                finished = true
                stopAnimation()
                onFinished()
            }
            return
        }

        let t = rawSec / cfg.speedScale
        let screenIn = easeOutCubic(clamp01(t / 0.25))

        // Flowing rainbow prism shifts
        let textShift = sin(t * 0.80) * 0.26
        for g in headlineGradLayers {
            g.startPoint = CGPoint(x: -0.06 + textShift, y: 0.2)
            g.endPoint = CGPoint(x: 1.94 + textShift, y: 0.8)
        }
        let subShift = cos(t * 0.68) * 0.24
        for g in subGradLayers {
            g.startPoint = CGPoint(x: -0.05 + subShift, y: 0.5)
            g.endPoint = CGPoint(x: 1.95 + subShift, y: 0.5)
        }
        let inkShift = sin(t * 0.90) * 0.045
        for g in inkGradLayers {
            g.startPoint = CGPoint(x: 0.12 + inkShift, y: 0.44)
            g.endPoint = CGPoint(x: 1.64 + inkShift, y: 0.47)
        }

        // ACT 01 · 初见 (0.04s — 1.38s)
        let a1In = easeOutCubic(range(t, 0.04, 0.42))
        let a1Out = easeSmooth(range(t, 1.05, 1.38))
        act1Panel.opacity = Float(a1In * (1.0 - a1Out))
        let a1ShiftY = 8.0 * (1.0 - a1In) - 5.0 * a1Out
        let s1 = 0.985 + 0.015 * a1In + 0.025 * a1Out
        act1Panel.transform = CATransform3DConcat(
            CATransform3DMakeScale(s1, s1, 1.0),
            CATransform3DMakeTranslation(0, a1ShiftY, 0)
        )
        act1UnderlineMask.strokeEnd = CGFloat(easeSmooth(range(t, 0.36, 1.04)))

        // ACT 02 · 苏醒 (1.24s — 2.76s)
        let a2In = easeOutCubic(range(t, 1.24, 1.62))
        let a2Out = easeSmooth(range(t, 2.42, 2.76))
        act2Panel.opacity = Float(a2In * (1.0 - a2Out))
        let a2ShiftY = 8.0 * (1.0 - a2In) - 5.0 * a2Out
        let s2 = 0.985 + 0.015 * a2In + 0.025 * a2Out
        act2Panel.transform = CATransform3DConcat(
            CATransform3DMakeScale(s2, s2, 1.0),
            CATransform3DMakeTranslation(0, a2ShiftY, 0)
        )
        act2QuoteLayer.opacity = Float(easeOutCubic(range(t, 1.50, 2.00)))
        act2DotsLayer.opacity = Float(easeOutCubic(range(t, 1.66, 2.16)))

        // ACT 03 · 绽放 (2.62s — 5.82s)
        let writeStart = 2.66
        let writeEnd = 5.86
        let writeP = easeSmooth(range(t, writeStart, writeEnd))
        let cursor = writeP * totalVisualLen

        let inkAlpha = easeOutCubic(range(t, 2.60, 2.86)) * (1.0 - easeSmooth(range(t, 6.02, 6.62)))
        inkLayer.opacity = Float(inkAlpha)

        if inkAlpha > 0.002 {
            for sl in strokes {
                if cursor <= sl.startDist {
                    for sh in sl.layerShapes where !sh.isHidden {
                        sh.isHidden = true
                    }
                    continue
                }
                let frac = CGFloat(clamp01((cursor - sl.startDist) / sl.visualLength))
                for sh in sl.layerShapes {
                    if sh.isHidden { sh.isHidden = false }
                    sh.strokeEnd = frac
                }
            }

            if t > writeStart + 0.02 && t < writeEnd {
                let tip = locateOnInk(writeP)
                penTipOrb.position = tip
                penTipOrb.opacity = Float(
                    easeOutCubic(range(t, writeStart + 0.02, writeStart + 0.24)) *
                    (1.0 - range(t, writeEnd - 0.16, writeEnd))
                )
            } else {
                penTipOrb.opacity = 0.0
            }
        }

        // Trailing starlight motes
        for m in trailMotes {
            let s = t - m.age
            if s > writeStart + 0.02 && s < writeEnd && t < 6.30 {
                let f = easeSmooth(range(s, writeStart, writeEnd))
                let pt = locateOnInk(f)
                let ageFrac = m.age / 0.68
                m.dot.position = CGPoint(x: pt.x + m.dx * ageFrac, y: pt.y + m.dy * ageFrac)
                m.dot.opacity = Float((1.0 - ageFrac) * 0.56 * (1.0 - easeSmooth(range(t, writeEnd, writeEnd + 0.45))))
            } else if m.dot.opacity > 0.0 {
                m.dot.opacity = 0.0
            }
        }

        // TRANSITION · 55 Light Particles Gathering along Smooth Curved Arcs
        for g in gatherMotes {
            let gStart = 5.96 + g.delay
            let gEnd = 6.82 + g.delay
            if t >= gStart - 0.10 && t <= 7.20 {
                let p = easeSmooth(range(t, gStart, gEnd))
                let arc = sin(p * Double.pi)
                g.dot.position = CGPoint(
                    x: mix(Double(g.startPos.x), Double(g.endPos.x), p),
                    y: mix(Double(g.startPos.y), Double(g.endPos.y), p) + g.bend * arc
                )
                g.dot.opacity = Float(
                    easeOutCubic(range(t, gStart - 0.08, gStart + 0.22)) *
                    (1.0 - easeSmooth(range(t, 6.66, 7.12))) * 0.78
                )
            } else if g.dot.opacity > 0.0 {
                g.dot.opacity = 0.0
            }
        }

        // ACT 04 · 启航
        let heroStart = 6.46
        let endTextStart = 6.60
        let minHoldEnd = 8.05
        let maxWaitEnd = 10.50

        let heroIn = easeOutCubic(range(t, heroStart, heroStart + 0.52))
        let endIn = easeOutCubic(range(t, endTextStart, endTextStart + 0.48))
        let endSubIn = easeOutCubic(range(t, endTextStart + 0.20, endTextStart + 0.62))

        let heroTime = max(0.0, t - heroStart)
        let pulse = sin((heroTime / 5.6) * Double.pi * 2.0)
        let rotRad = ((heroTime / 14.0) * Double.pi * 2.0).truncatingRemainder(dividingBy: Double.pi * 2.0)
        heroArchGrad.transform = CATransform3DMakeRotation(CGFloat(rotRad), 0, 0, 1)

        if interactive && fadeOutStartSec < 0 && t >= minHoldEnd {
            let readyToFinish = cfg.previewOnly || launcher.clientReady || t >= maxWaitEnd
            if readyToFinish {
                fadeOutStartSec = t
                if !hasActivatedApp && !cfg.previewOnly {
                    hasActivatedApp = true
                    launcher.activateAntigravityWindow()
                }
                onRequestClickThrough()
            }
        }

        if interactive && fadeOutStartSec >= 0 {
            let outP = easeInCubic(clamp01((t - fadeOutStartSec) / 0.68))
            let remain = 1.0 - outP

            heroLogoHost.opacity = Float(heroIn * remain)
            let hScale = 0.56 * (1.0 + 0.015 * pulse + 0.045 * outP)
            let hFloatY = -2.8 * pulse - 10.0 * outP
            heroLogoHost.transform = CATransform3DConcat(
                CATransform3DMakeScale(hScale, hScale, 1.0),
                CATransform3DMakeTranslation(0, hFloatY, 0)
            )

            endingPanel.opacity = Float(endIn * remain)
            endingSubLayer.opacity = Float(endSubIn)
            let eScale = 1.0 + 0.04 * outP
            endingPanel.transform = CATransform3DConcat(
                CATransform3DMakeScale(eScale, eScale, 1.0),
                CATransform3DMakeTranslation(0, -8.0 * outP, 0)
            )

            backdropLayer.opacity = Float(screenIn * remain)

            if outP >= 1.0 {
                finished = true
                stopAnimation()
                onFinished()
            }
        } else {
            heroLogoHost.opacity = Float(heroIn)
            let hScale = 0.56 * (0.94 + 0.06 * heroIn) * (1.0 + 0.015 * pulse)
            let hFloatY = -2.8 * pulse
            heroLogoHost.transform = CATransform3DConcat(
                CATransform3DMakeScale(hScale, hScale, 1.0),
                CATransform3DMakeTranslation(0, hFloatY, 0)
            )

            endingPanel.opacity = Float(endIn)
            endingSubLayer.opacity = Float(endSubIn)
            let eScale = 0.985 + 0.015 * endIn
            endingPanel.transform = CATransform3DConcat(
                CATransform3DMakeScale(eScale, eScale, 1.0),
                CATransform3DMakeTranslation(0, 8.0 * (1.0 - endIn), 0)
            )

            backdropLayer.opacity = Float(screenIn)
        }
    }

    // MARK: - Snapshot Helper (Visual Verification)

    func renderSnapshotPNG(atSeconds sec: Double, to url: URL) throws {
        renderAt(rawSec: sec, interactive: false)
        guard let rootLayer = self.layer else {
            throw NSError(domain: "NeonStageView", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing layer"])
        }
        let w = Int(bounds.width)
        let h = Int(bounds.height)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "NeonStageView", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGContext"])
        }
        // Flip CGContext to match Y-down flipped layer hierarchy when calling CALayer.render(in:)
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        rootLayer.render(in: ctx)
        guard let img = ctx.makeImage() else {
            throw NSError(domain: "NeonStageView", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to make CGImage"])
        }
        let rep = NSBitmapImageRep(cgImage: img)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "NeonStageView", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
        }
        try data.write(to: url)
    }

    // MARK: - Math Utilities

    private func deterministicRng(_ seed: Int) -> Double {
        let n = sin(Double(seed) * 127.1 + 311.7) * 43758.5453
        return n - floor(n)
    }

    private func clamp01(_ v: Double) -> Double {
        v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v)
    }

    private func mix(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * t
    }

    private func range(_ t: Double, _ a: Double, _ b: Double) -> Double {
        clamp01((t - a) / (b - a))
    }

    private func easeSmooth(_ t: Double) -> Double {
        let c = clamp01(t)
        return c * c * (3.0 - 2.0 * c)
    }

    private func easeOutCubic(_ t: Double) -> Double {
        let inv = 1.0 - clamp01(t)
        return 1.0 - inv * inv * inv
    }

    private func easeInCubic(_ t: Double) -> Double {
        let c = clamp01(t)
        return c * c * c
    }
}
