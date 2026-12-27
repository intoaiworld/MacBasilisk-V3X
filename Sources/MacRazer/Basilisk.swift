// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
import SwiftUI
import AppKit

extension MouseController {
    var isBasiliskX: Bool { deviceID == 0x00BA || deviceID == 0x00B9 }
}

struct GlassControl: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) var reduce
    @ObservedObject var appearance = AppearanceSettings.shared
    @ViewBuilder func body(content: Content) -> some View {
        if #available(macOS 26, *), !reduce, appearance.glass {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content.background(Color.primary.opacity(0.09), in: Capsule())
        }
    }
}

enum BasiliskPhoto: String, CaseIterable {
    case front, side, bay
    var title: String {
        switch self { case .front: "正面"; case .side: "侧面"; case .bay: "电池仓" }
    }

    // Clip the supplied photographs once at their original resolution.
    @MainActor static let photos = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.load()) })
    @MainActor private func load() -> NSImage {
        // Public previews always use the bundled drawing, even on a customized Mac.
        if RenderOptions.isActive { return drawDiagram() }
        let url = StoreDirectory.default.appendingPathComponent("Basilisk/" + rawValue + ".png")
        guard FileManager.default.fileExists(atPath: url.path),
              let original = NSImage(contentsOf: url) else { return drawDiagram() }
        let side: CGFloat = self == .front ? 2000 : 447
        let path = NSBezierPath()
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: side-y) }
        func m(_ x: CGFloat,_ y: CGFloat) { path.move(to: p(x,y)) }
        func l(_ x: CGFloat,_ y: CGFloat) { path.line(to: p(x,y)) }
        func q(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat) {
            let start = path.currentPoint, end = p(a,b), c = p(x,y)
            func control(_ z: CGPoint) -> CGPoint { CGPoint(x:(z.x+2*c.x)/3,y:(z.y+2*c.y)/3) }
            path.curve(to:end, controlPoint1:control(start), controlPoint2:control(end))
        }
        switch self {
        case .front:
            m(1011,120); l(1011,66); q(1008,30,975,49); l(688,296); q(648,333,638,393)
            l(612,574); q(601,572,600,591); l(594,772); q(456,889,447,966); q(411,1240,430,1390)
            q(432,1421,467,1468); l(654,1745); l(665,1746); l(708,1796); l(703,1804)
            q(1070,2199,1465,1788); l(1461,1779); l(1495,1725); l(1504,1723)
            q(1583,1561,1574,1365); l(1560,985); l(1557,705); q(1546,460,1497,245)
            q(1491,217,1463,197); l(1195,7); q(1168,-6,1167,16); l(1167,140); q(1075,120,1011,120)
        case .side:
            m(63,252); q(96,220,141,195); q(151,162,188,166); q(233,144,275,152)
            q(314,158,332,181); q(338,191,350,222); q(357,237,378,263)
            l(361,276); q(328,289,279,288); l(230,298); l(168,298); l(125,290); l(113,293); l(92,281); l(82,268); l(78,266)
        case .bay:
            m(10,79); l(54,38); q(63,29,99,42); l(98,26); l(146,24); l(166,35); q(245,38,312,107)
            q(412,199,438,314); l(431,316); q(416,405,318,422); q(285,426,220,407)
            l(107,378); q(79,356,44,278); l(61,205); l(32,155); l(34,146); q(8,94,10,79)
        }
        path.close()
        let result = NSImage(size: NSSize(width:side,height:side))
        result.lockFocus()
        path.addClip()
        original.draw(in: CGRect(origin:.zero,size:result.size))
        result.unlockFocus()
        return result
    }

    @MainActor private func drawDiagram() -> NSImage {
        let side: CGFloat = self == .front ? 2000 : 447
        let path = NSBezierPath()
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: side-y) }
        func m(_ x: CGFloat,_ y: CGFloat) { path.move(to: p(x,y)) }
        func l(_ x: CGFloat,_ y: CGFloat) { path.line(to: p(x,y)) }
        func q(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat) {
            let start = path.currentPoint, end = p(a,b), c = p(x,y)
            func control(_ z: CGPoint) -> CGPoint { CGPoint(x:(z.x+2*c.x)/3,y:(z.y+2*c.y)/3) }
            path.curve(to:end, controlPoint1:control(start), controlPoint2:control(end))
        }
        switch self {
        case .front:
            m(1011,120); l(1011,66); q(1008,30,975,49); l(688,296); q(648,333,638,393)
            l(612,574); q(601,572,600,591); l(594,772); q(456,889,447,966); q(411,1240,430,1390)
            q(432,1421,467,1468); l(654,1745); l(665,1746); l(708,1796); l(703,1804)
            q(1070,2199,1465,1788); l(1461,1779); l(1495,1725); l(1504,1723)
            q(1583,1561,1574,1365); l(1560,985); l(1557,705); q(1546,460,1497,245)
            q(1491,217,1463,197); l(1195,7); q(1168,-6,1167,16); l(1167,140); q(1075,120,1011,120)
        case .side:
            m(63,252); q(96,220,141,195); q(151,162,188,166); q(233,144,275,152)
            q(314,158,332,181); q(338,191,350,222); q(357,237,378,263)
            l(361,276); q(328,289,279,288); l(230,298); l(168,298); l(125,290); l(113,293); l(92,281); l(82,268); l(78,266)
        case .bay:
            m(10,79); l(54,38); q(63,29,99,42); l(98,26); l(146,24); l(166,35); q(245,38,312,107)
            q(412,199,438,314); l(431,316); q(416,405,318,422); q(285,426,220,407)
            l(107,378); q(79,356,44,278); l(61,205); l(32,155); l(34,146); q(8,94,10,79)
        }
        path.close()
        let scale = side / 447
        let result = NSImage(size: NSSize(width: 894, height: 894))
        result.lockFocus()
        defer { result.unlockFocus() }
        NSGraphicsContext.current?.cgContext.scaleBy(x: 894 / side, y: 894 / side)
        func color(_ hex: UInt32) -> NSColor { NSColor(hex: hex) }
        func bevel(_ shape: NSBezierPath, _ a: UInt32, _ b: UInt32, _ angle: CGFloat = -50) {
            NSGradient(starting: color(a), ending: color(b))?.draw(in: shape, angle: angle)
            color(0x080d13).setStroke()
            shape.lineWidth = scale * 1.6
            shape.stroke()
        }
        func inset(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                   _ a: UInt32 = 0x475461, _ b: UInt32 = 0x151b24) {
            let box = NSRect(x:x*scale, y:side-(y+h)*scale, width:w*scale, height:h*scale)
            bevel(NSBezierPath(roundedRect:box, xRadius:6*scale, yRadius:6*scale),a,b)
        }
        func line(_ xy: [(CGFloat, CGFloat)], _ hex: UInt32 = 0x080c13, _ width: CGFloat = 3) {
            let stroke = NSBezierPath()
            for (i, v) in xy.enumerated() {
                let pt = p(v.0*scale,v.1*scale)
                if i == 0 { stroke.move(to:pt) } else { stroke.line(to:pt) }
            }
            color(hex).setStroke()
            stroke.lineWidth = width*scale
            stroke.stroke()
        }
        bevel(path,0x596774,0x10151d)
        path.addClip()
        switch self {
        case .front:
            line([(133,155),(150,277),(340,156)],0x0b1119,10)
            line([(151,284),(339,163)],0x82919b,1)
            line([(133,164),(144,310),(163,356),(144,399)],0x121a23,7)
            line([(332,182),(313,324),(337,388)],0x101621,9)
            inset(226,18,35,214,0x080b10,0x222831)
            inset(229,76,29,84,0xa8ff86,0x15984a)
            for y in stride(from:82,through:156,by:6) {
                line([(235,CGFloat(y)),(252,CGFloat(y))],0x16392c,3)
            }
            inset(233,177,21,39)
        case .side:
            inset(137,163,47,57,0x8cf877,0x117943)
            line([(76,267),(146,226),(332,181)],0x0a1019,7)
            line([(146,231),(321,189)],0x6d7984,1)
            line([(241,212),(229,298)],0x10161e,8)
            inset(271,220,27,32)
            inset(284,188,32,21)
            inset(317,181,18,19)
        case .bay:
            line([(36,151),(146,225),(271,416)],0x131822,10)
            inset(97,21,70,42,0xb2ff84,0x15994c)
            NSGraphicsContext.saveGraphicsState()
            let transform = NSAffineTransform()
            transform.translateX(by:272,yBy:224)
            transform.rotate(byDegrees:35)
            transform.concat()
            inset(-104,109,208,228,0x0a1018,0x293645)
            inset(0,122,73,202,0x808e9c,0x252e3a)
            inset(5,135,63,44,0xb0ff98,0x388361)
            inset(-72,147,51,105)
            inset(-67,150,41,45,0xcbd2dc,0x6c7683)
            NSGraphicsContext.restoreGraphicsState()
        }
        return result
    }
}

struct BasiliskMap: View {
    @Binding var selection: Int
    @State private var view: BasiliskPhoto = .side
    @State private var hovered: Int?
    struct Spot: Identifiable {
        let id: Int, title: String, point: CGPoint, label: CGPoint, size: CGSize
        init(_ id: Int,_ title: String,_ x: CGFloat,_ y: CGFloat,_ u: CGFloat,_ v: CGFloat,_ w: CGFloat,_ h: CGFloat) {
            self.id=id; self.title=title; point=CGPoint(x:x,y:y); label=CGPoint(x:u,y:v); size=CGSize(width:w,height:h)
        }
    }
    var spots: [Spot] {
        switch view {
        case .front: [Spot(0,"左键",182,93,68,56,49,108),Spot(1,"右键",257,86,350,53,46,100),
                      Spot(2,"滚轮按下",222,97,349,149,26,60),Spot(-1,"DPI 键",222,150,63,174,28,38)]
        case .side: [Spot(4,"侧键 5",305,136,237,47,44,25),Spot(3,"侧键 4",332,126,366,64,24,27),Spot(5,"多功能扳机",284,184,246,276,35,34)]
        case .bay: [Spot(6,"AA 电池",280,172,344,48,60,48),Spot(7,"接收器",245,147,89,283,32,48)]
        }
    }
    var body: some View {
        VStack(spacing: 8) {
            Picker("视角",selection:$view) {
                ForEach(BasiliskPhoto.allCases,id: \.self) { Text($0.title).tag($0) }
            }.pickerStyle(.segmented).labelsHidden().frame(width:235).zIndex(1)
                .onChangeCompat(of:view) { _, new in selection = new == .side ? 4 : new == .front ? 2 : 6 }
            ZStack(alignment:.topLeading) {
                let size: CGFloat = view == .front ? 284 : view == .side ? 505 : 304
                Image(nsImage:BasiliskPhoto.photos[view]!).resizable().frame(width:size,height:size)
                    .allowsHitTesting(false)
                    .shadow(color:.black.opacity(0.25),radius:9,y:10)
                    .position(x:view == .side ? 214 : 210, y: view == .front ? 163 : 165)
                ForEach(spots) { s in
                    let active = selection == s.id || hovered == s.id
                    Path { line in line.move(to:s.point); line.addLine(to:s.label) }
                        .stroke(Color.primary.opacity(0.55),lineWidth:1).allowsHitTesting(false)
                    Button { selection=s.id } label: {
                        Circle().fill(active ? Color.razerGreen : Color.white)
                            .frame(width:9,height:9).shadow(color:.black,radius:3)
                            .frame(width:s.size.width,height:s.size.height)
                            .background(Color.razerGreen.opacity(active ? 0.18 : 0),in:RoundedRectangle(cornerRadius:8))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(s.title).onHover { hovered = $0 ? s.id : nil }.position(s.point)
                    Button { selection=s.id } label: {
                        Text(s.title).font(.system(size:12,weight:.medium)).padding(.horizontal,12).padding(.vertical,8)
                            .foregroundStyle(active ? Color.black : Color.primary)
                            .background(active ? Color(red:0.67,green:1,blue:0.54) : Color.primary.opacity(0.1),in:Capsule())
                    }.buttonStyle(.plain).position(s.label)
                }
            }.frame(width:420,height:330).contentShape(Rectangle()).clipped()
            Text("点击实物图或标注选择按键").font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical,16).background(Color.primary.opacity(0.05),in:RoundedRectangle(cornerRadius:22))
    }
}
