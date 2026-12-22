// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import AppKit

/// Draws the app's mouse marks. (The silhouette-per-model mapping lives in
/// `RazerDevices` — the registry — so adding a mouse doesn't touch drawing code.)
enum MenuBarIcon {
    // Basilisk V3 X, top view. Keep the thumb shelf and angled shell seam
    // distinct at 21 pt without adding texture or branding at this scale.
    static func basilisk(size: CGFloat = 21, ink: NSColor = .black) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState()
            defer { c.restoreGState() }
            c.translateBy(x: rect.minX, y: rect.maxY)
            c.scaleBy(x: rect.width / 21, y: -rect.height / 21)
            c.setStrokeColor(ink.cgColor)
            c.setFillColor(ink.cgColor)
            c.setLineJoin(.round)
            c.setLineCap(.round)
            c.setLineWidth(1.32)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
            c.move(to: p(5.5, 8))
            c.addCurve(to: p(6.65, 3.45), control1: p(5.65, 5.3), control2: p(5.8, 4.15))
            c.addLine(to: p(9.55, 1.3))
            c.addLine(to: p(9.6, 2))
            c.addLine(to: p(12.9, 2))
            c.addLine(to: p(13, 1))
            c.addLine(to: p(16.25, 3.1))
            c.addCurve(to: p(17.7, 13.6), control1: p(17.5, 4.15), control2: p(17.7, 10.1))
            c.addCurve(to: p(11.25, 20), control1: p(17.7, 17.6), control2: p(15, 20))
            c.addCurve(to: p(6, 17.65), control1: p(9.1, 20), control2: p(7.5, 19.1))
            c.addLine(to: p(3.55, 14.65))
            c.addQuadCurve(to: p(3, 13), control: p(3, 14))
            c.addLine(to: p(3.18, 10.65))
            c.addQuadCurve(to: p(5.5, 8), control: p(3.3, 9.35))
            c.closePath()
            c.strokePath()
            c.setLineWidth(1.08)
            c.move(to: p(5.5, 8))
            c.addCurve(to: p(6.7, 18.3), control1: p(5.25, 13), control2: p(7.85, 15.3))
            c.move(to: p(5.87, 12.2))
            c.addLine(to: p(11.25, 10.35))
            c.addLine(to: p(17.28, 6.9))
            c.move(to: p(11.25, 10.35))
            c.addLine(to: p(11.25, 8.15))
            c.strokePath()
            c.addPath(CGPath(roundedRect: CGRect(x: 10.32, y: 3.55, width: 1.86, height: 3.45),
                             cornerWidth: 0.93, cornerHeight: 0.93, transform: nil))
            c.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }



    /// Razer yellow-green is the brand's; this is a battery-charging yellow, picked to read
    /// against a menu bar rather than to match the logo. Two of them, because one doesn't
    /// work in both places: system yellow disappears into a white menu bar, and the darker
    /// amber that fixes that looks muddy on black.
    static let chargingYellowOnDark = NSColor(red: 1.00, green: 0.84, blue: 0.13, alpha: 1)  // #FFD621
    static let chargingYellowOnLight = NSColor(red: 0.85, green: 0.58, blue: 0.00, alpha: 1) // #D99400

    /// The charging mark's body and bolt colours. Dynamic, so they resolve against whatever
    /// appearance the image is being drawn for, at the moment it is drawn.
    ///
    /// This is what lets one charging image serve every menu bar. `drawMouse` returns a
    /// drawing-handler image, and AppKit runs the handler again whenever it is drawn under a
    /// different appearance, so the mark recolours itself when the menu bar flips. (Checked
    /// by forcing a status item's appearance back and forth, and by `MenuBarIconTests`.)
    /// It should also give each display's copy of the status item colours for that display's
    /// menu bar, if AppKit draws those copies under their own appearance, but that part has
    /// not been seen on two displays with different menu bars.
    ///
    /// Earlier builds picked the colours once, from the status item's `effectiveAppearance`,
    /// and watched that property to redraw. That watch is what broke (issue #25): setting a
    /// status item's image makes AppKit re-snapshot the item and report `effectiveAppearance`
    /// as changed even when it hasn't, so the redraw re-triggered itself forever and held
    /// 50-100% of a core. Nothing needs to observe the appearance now, and nothing should.
    private static let chargingBody = NSColor(name: nil) { isDark($0) ? .white : .black }
    private static let chargingBolt = NSColor(name: nil) {
        isDark($0) ? chargingYellowOnDark : chargingYellowOnLight
    }

    private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    /// A mouse silhouette with a small Razer triskelion cut into the body (even-odd).
    ///
    /// The idle mark is a **template** image: macOS recolors it for a light or dark menu bar,
    /// and inverts it while the item is highlighted, all for free.
    ///
    /// The charging mark cannot be, because a template image throws colour away — the same
    /// reason `AppDelegate` draws the update dot as a subview instead of baking it in. So the
    /// bolt's yellow costs us the automatic recolouring, and the colours are dynamic instead;
    /// see `chargingBody`.
    static func mouse(pointSize: CGFloat = 16, razerCutout: Bool = true, charging: Bool = false) -> NSImage {
        guard charging else {
            let img = drawMouse(size: pointSize, razerCutout: razerCutout, silhouette: .cobra)
            img.isTemplate = true
            return img
        }
        let img = drawMouse(size: pointSize, razerCutout: razerCutout, silhouette: .cobra,
                            color: chargingBody, charging: true, boltColor: chargingBolt)
        img.isTemplate = false
        return img
    }

    /// Same silhouette family, but shaped/detailed to match the specific connected model
    /// (by USB product ID) instead of always drawing the generic Cobra body. Falls back to
    /// the generic Cobra shape for an unknown or absent device.
    /// No charging variant here on purpose: this is the popover's header mark, and the card
    /// directly below it already spells out the charging state in words.
    static func mouseModel(pid: Int?, razerCutout: Bool = true, pointSize: CGFloat = 20) -> NSImage {
        let img = drawMouse(size: pointSize, razerCutout: razerCutout,
                            silhouette: RazerDevices.silhouette(pid: pid))
        img.isTemplate = true
        return img
    }

    /// `boltColor` defaults to `color` so every non-menu-bar caller (previews, the app icon)
    /// keeps drawing a single-colour mark.
    private static func drawMouse(size s: CGFloat, razerCutout: Bool, silhouette: RazerMouseSilhouette,
                                  color: NSColor = .black, charging: Bool = false,
                                  boltColor: NSColor? = nil) -> NSImage {
        NSImage(size: NSSize(width: s, height: s), flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let cx = rect.midX, cy = rect.midY
            let lw = s * 0.055
            // Body scale varies per model so the header icon reads as a different mouse:
            // Atheris is Razer's smallest/lowest-profile model here, Cobra Pro/HyperSpeed
            // the largest.
            let scale: CGFloat = silhouette == .atheris ? 0.84 : (silhouette == .cobraPro ? 1.05 : 1.0)
            // Normalised point: (x, y) in roughly [-0.5, 0.5], y up.
            func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: cx + x * scale * s, y: cy + y * scale * s) }

            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(lw)
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)

            // Gaming-mouse body: narrow domed top, slight waist, wide rounded base.
            let body = CGMutablePath()
            body.move(to: P(0, 0.45))
            body.addCurve(to: P(0.24, 0.40), control1: P(0.12, 0.46), control2: P(0.19, 0.43))
            body.addCurve(to: P(0.29, 0.12), control1: P(0.30, 0.34), control2: P(0.30, 0.22))
            body.addCurve(to: P(0.34, -0.26), control1: P(0.28, 0.00), control2: P(0.33, -0.12))
            body.addCurve(to: P(0, -0.46), control1: P(0.35, -0.41), control2: P(0.20, -0.46))
            body.addCurve(to: P(-0.34, -0.26), control1: P(-0.20, -0.46), control2: P(-0.35, -0.41))
            body.addCurve(to: P(-0.29, 0.12), control1: P(-0.33, -0.12), control2: P(-0.28, 0.00))
            body.addCurve(to: P(-0.24, 0.40), control1: P(-0.30, 0.22), control2: P(-0.30, 0.34))
            body.addCurve(to: P(0, 0.45), control1: P(-0.19, 0.43), control2: P(-0.12, 0.46))
            body.closeSubpath()
            ctx.addPath(body)

            // Scroll-wheel pill at top-centre.
            let wheelW = s * 0.075
            let wheel = CGPath(roundedRect: CGRect(x: cx - wheelW / 2, y: cy + 0.16 * scale * s,
                                                   width: wheelW, height: 0.18 * s),
                               cornerWidth: wheelW / 2, cornerHeight: wheelW / 2, transform: nil)
            ctx.addPath(wheel)

            // Button-split line below the wheel — replaced by the charging bolt below, so the
            // body silhouette stays identical and only what's inside it changes.
            if !charging {
                ctx.move(to: P(0, 0.13))
                ctx.addLine(to: P(0, -0.10))
            }

            // Thumb buttons on the left edge: two on Cobra/Cobra Pro, one on the smaller Atheris.
            let bw = s * 0.115, bh = s * 0.072
            let thumbYs: [CGFloat] = silhouette == .atheris ? [0.12] : [0.175, 0.065]
            for yy in thumbYs {
                let r = CGRect(x: cx - 0.405 * scale * s, y: cy + yy * scale * s - bh / 2, width: bw, height: bh)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: bh * 0.45, cornerHeight: bh * 0.45, transform: nil))
            }

            // Cobra Pro/HyperSpeed add a visible on-the-fly DPI clutch button behind the wheel.
            // Suppressed while charging for the same reason as the triskelion below: the
            // enlarged bolt runs straight through this rect, and two marks overlapping read as
            // neither. Unreachable today (only `.cobra` ever charges), but the next per-model
            // charging icon should not have to rediscover it.
            if silhouette == .cobraPro && !charging {
                let dpi = CGRect(x: cx - wheelW * 0.55, y: cy - 0.02 * s, width: wheelW * 1.1, height: s * 0.05)
                ctx.addPath(CGPath(roundedRect: dpi, cornerWidth: s * 0.025, cornerHeight: s * 0.025, transform: nil))
            }
            ctx.strokePath()

            // Charging bolt, filled rather than stroked: at menu bar size a stroked outline
            // closes up into a blob, while a solid glyph stays legible. Drawn after
            // `strokePath` so it isn't caught by the body's stroke.
            if charging {
                // Classic 6-point flash, in units of the bolt's own half-width/half-height
                // so the proportions hold at any icon size.
                //
                // Sized to fill the body rather than to replace the button-split line it
                // stands in for: this mark is read at ~21pt in a menu bar, out of the corner
                // of the eye, and a detail-sized glyph there is a smudge. It spans from just
                // under the scroll wheel (0.16) down to just inside the base stroke (-0.46
                // plus half the line width), keeping a hair of clearance at both ends so the
                // bolt never merges into the silhouette.
                let boltHalfW = 0.31, boltHalfH = 0.275, yOff: CGFloat = -0.128
                func B(_ x: CGFloat, _ y: CGFloat) -> CGPoint { P(x * boltHalfW, y * boltHalfH + yOff) }
                let bolt = CGMutablePath()
                bolt.move(to: B(0.35, 1.00))     // top tip
                bolt.addLine(to: B(-0.55, 0.05)) // down-left to the waist
                bolt.addLine(to: B(0.00, 0.05))  // jog back to centre
                bolt.addLine(to: B(-0.35, -1.00))// bottom tip
                bolt.addLine(to: B(0.55, -0.05)) // up-right to the waist
                bolt.addLine(to: B(0.00, -0.05)) // jog back to centre
                bolt.closeSubpath()
                ctx.addPath(bolt)
                ctx.setFillColor((boltColor ?? color).cgColor)
                ctx.fillPath()
            }

            // Triskelion mark near the base — but not while charging: the bolt now occupies
            // the body the triskelion sits in, and two marks on top of each other read as
            // neither. The menu bar passes `razerCutout: false` anyway; this keeps the
            // charging variant sane for every other caller.
            if razerCutout && !charging {
                let center = P(0, -0.29)
                let r = s * 0.105
                for k in 0..<3 {
                    let a = CGFloat(k) * (2 * .pi / 3) - .pi / 2
                    let perp = a + .pi / 2
                    func pt(_ along: CGFloat, _ side: CGFloat) -> CGPoint {
                        CGPoint(x: center.x + cos(a) * r * along + cos(perp) * s * side,
                                y: center.y + sin(a) * r * along + sin(perp) * s * side)
                    }
                    let blade = CGMutablePath()
                    blade.move(to: pt(0.0, -0.01))
                    blade.addCurve(to: pt(1.0, 0.035), control1: pt(0.35, 0.07), control2: pt(0.85, 0.07))
                    ctx.addPath(blade)
                }
                ctx.setLineWidth(lw * 0.85)
                ctx.strokePath()
            }
            return true
        }
    }

    /// App artwork in a 1024 pt grid. The menu bar uses a separate template.
    static func appIcon(size: CGFloat, bg: NSColor, mark: NSColor) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState()
            defer { c.restoreGState() }
            c.scaleBy(x: size/1024, y: size/1024)
            func gradient(_ shape: NSBezierPath, _ colors: [UInt32], _ angle: CGFloat) {
                NSGradient(colors: colors.map { NSColor(hex: $0) })?.draw(in: shape, angle: angle)
            }
            let plate = NSBezierPath(roundedRect: NSRect(x: 96, y: 96, width: 832, height: 832),
                                     xRadius: 192, yRadius: 192)
            c.setShadow(offset: CGSize(width: 0, height: -18), blur: 32, color: NSColor.black.withAlphaComponent(0.34).cgColor)
            bg.setFill(); plate.fill()
            c.setShadow(offset: .zero, blur: 0, color: nil)
            plate.addClip()
            gradient(plate, [0x538778,0x163e3b,0x082625,0x041413], -53)
            let glow = NSGradient(starting: mark.withAlphaComponent(0.38), ending: mark.withAlphaComponent(0))
            glow?.draw(fromCenter: CGPoint(x: 830, y: 110), radius: 0, toCenter: CGPoint(x: 830, y: 110), radius: 520, options: [])
            NSColor.white.withAlphaComponent(0.36).setStroke()
            plate.lineWidth = 13; plate.stroke()
            c.translateBy(x: 505, y: 505)
            c.rotate(by: .pi/10)
            c.scaleBy(x: 31, y: -31)
            c.translateBy(x: -10.5, y: -10.5)
            let body = NSBezierPath()
            func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
            body.move(to: pt(5.1,8.4))
            body.curve(to: pt(6.6,3.5),controlPoint1:pt(5.4,5),controlPoint2:pt(5.8,4.1))
            for v in [pt(9.5,1.2),pt(9.6,2),pt(12.8,2),pt(12.9,0.9),pt(16,3)] { body.line(to:v) }
            body.curve(to:pt(17.6,13.9),controlPoint1:pt(17.3,4.1),controlPoint2:pt(17.8,10.8))
            body.curve(to:pt(6,17.8),controlPoint1:pt(17.4,20.3),controlPoint2:pt(11.2,22.2))
            body.line(to:pt(3.4,14.3))
            body.curve(to:pt(5.1,8.4),controlPoint1:pt(2.1,12.7),controlPoint2:pt(3.8,9.2))
            body.close()
            c.setShadow(offset: CGSize(width: 0,height: -size*0.02), blur: size*0.036, color: NSColor.black.withAlphaComponent(0.5).cgColor)
            NSColor.white.setFill(); body.fill()
            c.setShadow(offset:.zero,blur:0,color:nil)
            body.addClip()
            gradient(body,[0xffffff,0xcfffe5,0x7ef3aa,0xa8ff70],65)
            let seam = NSBezierPath()
            seam.move(to:pt(4.4,6)); seam.line(to:pt(6,13.3)); seam.line(to:pt(18,7))
            seam.move(to:pt(11.2,1)); seam.line(to:pt(11.2,10.6))
            NSColor(hex:0x103630).setStroke()
            seam.lineWidth=0.86; seam.lineJoinStyle = .round; seam.stroke()
            let wheel = NSBezierPath(roundedRect:NSRect(x:9.85,y:3.1,width:2.7,height:5.25), xRadius:1.3,yRadius:1.3)
            NSColor(hex:0x103630).setFill(); wheel.fill()
            mark.setFill()
            NSBezierPath(roundedRect:NSRect(x:10.65,y:3.94,width:1.1,height:3.52), xRadius:0.55,yRadius:0.55).fill()
            return true
        }
    }

    static func writeAppIcon(to path: String, size: CGFloat, bg: NSColor, mark: NSColor) {
        let image = appIcon(size: size, bg: bg, mark: mark)
        let px = Int(size)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: CGFloat(px), height: CGFloat(px)))
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }

    /// Render a mark to a PNG file (used by the `icon` CLI command for visual verification).
    @discardableResult
    static func writePreview(to path: String, size: CGFloat, silhouette: RazerMouseSilhouette = .cobra,
                             razerCutout: Bool = true, charging: Bool = false,
                             lightMenuBar: Bool = false, basiliskPreview: Bool = false) -> Bool {
        // Charging previews reproduce a real menu-bar pairing — body and bolt colour both
        // depend on it, and the light one is the harder of the two to get right (yellow on
        // white). They use the shipping dynamic colours, drawn under that menu bar's
        // appearance below, so the preview can't disagree with the menu bar. Non-charging
        // keeps the brand green: it's a shape check, not a colour one.
        let image = basiliskPreview ? basilisk(size: size, ink: lightMenuBar ? .black : .white) : drawMouse(size: size, razerCutout: razerCutout, silhouette: silhouette,
                              color: charging ? chargingBody
                                  : NSColor(red: 0x44/255, green: 0xD6/255, blue: 0x2C/255, alpha: 1),
                              charging: charging,
                              boltColor: charging ? chargingBolt : nil)
        let px = Int(size)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return false }

        NSAppearance(named: lightMenuBar ? .aqua : .darkAqua)?.performAsCurrentDrawingAppearance {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            // Backdrop matches the menu bar being previewed — a light-mode mark on a dark
            // square would tell you nothing about the contrast that actually matters.
            (lightMenuBar ? NSColor(white: 0.93, alpha: 1) : NSColor(white: 0.12, alpha: 1)).setFill()
            NSRect(x: 0, y: 0, width: CGFloat(px), height: CGFloat(px)).fill()
            image.draw(in: NSRect(x: 0, y: 0, width: CGFloat(px), height: CGFloat(px)))
            NSGraphicsContext.restoreGraphicsState()
        }

        guard let data = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            return true
        } catch {
            FileHandle.standardError.write(Data("[MacRazer] icon write failed: \(error)\n".utf8))
            return false
        }
    }
}
