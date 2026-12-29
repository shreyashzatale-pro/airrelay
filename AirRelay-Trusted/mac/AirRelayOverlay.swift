import AppKit
import AVFoundation
import ImageIO
import QuartzCore

// A non-activating, short-lived receipt. This process never writes to a media file.
let args = CommandLine.arguments
guard args.count >= 2 else { exit(1) }
let url = URL(fileURLWithPath: args[1])
let comesFromRight = args.count > 2 && args[2] == "left"
let mode = args.count > 3 ? args[3] : "demo"
let displayName = args.count > 5 ? args[5] : url.lastPathComponent
let isDemo = mode == "demo"
let verified = mode == "verified" || mode == "delivered"
let delivered = mode == "delivered"
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
guard let screen = NSScreen.main ?? NSScreen.screens.first else { exit(2) }
let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
let area = screen.visibleFrame
let W: CGFloat = 610, H: CGFloat = 396
let end = NSPoint(x: area.midX - W/2, y: area.midY - H/2)
let start = NSPoint(x: comesFromRight ? area.maxX + 4 : area.minX - W - 4, y: end.y - 26)
let panel = NSPanel(contentRect: NSRect(origin: reduced ? end : start, size: NSSize(width: W,height: H)),
                    styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
panel.level = .floating
panel.backgroundColor = .clear
panel.isOpaque = false
panel.hasShadow = false
panel.ignoresMouseEvents = true
panel.isReleasedWhenClosed = false
panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
let stage = NSView(frame: NSRect(x:0,y:0,width:W,height:H))
stage.wantsLayer = true
panel.contentView = stage
guard let bottom = stage.layer else { exit(3) }
let center = CGPoint(x: W/2,y:H/2)
let mint = NSColor(srgbRed:0.46,green:0.96,blue:0.79,alpha:1)
let violet = NSColor(srgbRed:0.74,green:0.64,blue:1,alpha:1)
let blue = NSColor(srgbRed:0.45,green:0.80,blue:1,alpha:1)
let ink = NSColor(srgbRed:0.056,green:0.070,blue:0.132,alpha:0.985)
let accent = verified ? mint : violet
let ext = (displayName as NSString).pathExtension.lowercased()
let video = ["mp4","m4v","mov","avi","mkv","webm","3gp"].contains(ext)
let image = ["jpg","jpeg","heic","heif","png","gif","webp","tiff","bmp","avif","dng","tif"].contains(ext)
func thumbnail() -> NSImage {
    // Decode a bounded copy for the screen only, respecting EXIF orientation.
    if image,let src = CGImageSourceCreateWithURL(url as CFURL,nil) {
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                     kCGImageSourceCreateThumbnailWithTransform:true,
                                     kCGImageSourceThumbnailMaxPixelSize:840]
        if let cg = CGImageSourceCreateThumbnailAtIndex(src,0,opts as CFDictionary) {
            return NSImage(cgImage:cg,size:.zero)
        }
    }
    if video {
        let generator = AVAssetImageGenerator(asset:AVURLAsset(url:url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width:840,height:620)
        if let cg = try? generator.copyCGImage(at:.zero,actualTime:nil) {
            return NSImage(cgImage:cg,size:.zero)
        }
    }
    return NSWorkspace.shared.icon(forFile:url.path)
}
let picture = thumbnail()
let box = NSView(frame:NSRect(x:117,y:58,width:376,height:280))
box.wantsLayer = true
guard let body = box.layer else { exit(4) }
body.backgroundColor = ink.cgColor
body.borderWidth = 1.0
body.borderColor = violet.withAlphaComponent(0.66).cgColor
body.cornerRadius = 24
body.shadowColor = violet.cgColor
body.shadowOpacity = 0.42
body.shadowRadius = 24
body.shadowOffset = CGSize(width:0,height:-5)
stage.addSubview(box)
let matte = NSView(frame:NSRect(x:12,y:72,width:352,height:196))
matte.wantsLayer = true
matte.layer?.backgroundColor = NSColor(srgbRed:0.028,green:0.038,blue:0.076,alpha:1).cgColor
matte.layer?.cornerRadius = 16
matte.layer?.masksToBounds = true
box.addSubview(matte)
let view = NSImageView(frame:matte.bounds)
view.image = picture
view.imageScaling = .scaleProportionallyUpOrDown
matte.addSubview(view)
func text(_ s:String,_ frame:NSRect,_ point:CGFloat,_ color:NSColor,_ weight:NSFont.Weight) -> NSTextField {
    let t = NSTextField(labelWithString:s)
    t.frame = frame
    t.font = .systemFont(ofSize:point,weight:weight)
    t.textColor = color
    t.lineBreakMode = .byTruncatingMiddle
    t.maximumNumberOfLines = 1
    return t
}
func pathLayer(_ points:[CGPoint],color:NSColor,thick:CGFloat) -> CAShapeLayer {
    let shape = CAShapeLayer()
    let path = CGMutablePath()
    path.addLines(between:points)
    shape.path = path
    shape.fillColor = nil
    shape.strokeColor = color.cgColor
    shape.lineWidth = thick
    shape.lineCap = .round
    shape.lineJoin = .round
    return shape
}
if video {
    let badge = CALayer()
    badge.frame = CGRect(x:14,y:14,width:36,height:36)
    badge.backgroundColor = ink.withAlphaComponent(0.85).cgColor
    badge.cornerRadius = 18
    let triangle = pathLayer([CGPoint(x:15,y:11),CGPoint(x:15,y:25),CGPoint(x:26,y:18),CGPoint(x:15,y:11)],color:.white,thick:1)
    triangle.fillColor = NSColor.white.cgColor
    badge.addSublayer(triangle)
    matte.layer?.addSublayer(badge)
}
let status = isDemo ? "Preview only" : (delivered ? "Verified on phone" : (verified ? "Verified on Mac" : "Received on Mac"))
let attrs = try? FileManager.default.attributesOfItem(atPath:url.path)
let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
let readable = ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file)
box.addSubview(text(displayName,NSRect(x:65,y:37,width:293,height:22),16,.white,.semibold))
box.addSubview(text(status+"  ·  "+readable,NSRect(x:65,y:15,width:298,height:20),13,accent,.medium))
let seal = CALayer()
seal.frame = CGRect(x:17,y:18,width:36,height:36)
seal.cornerRadius = 18
seal.backgroundColor = accent.withAlphaComponent(0.16).cgColor
let mark = pathLayer([CGPoint(x:9,y:18),CGPoint(x:15,y:12),CGPoint(x:27,y:24)],color:accent,thick:3)
seal.addSublayer(mark)
body.addSublayer(seal)

func key(_ layer:CALayer,_ name:String,_ values:[Any],_ times:[NSNumber],_ duration:Double,_ delay:Double) {
    let k = CAKeyframeAnimation(keyPath:name)
    k.values = values
    k.keyTimes = times
    k.beginTime = layer.convertTime(CACurrentMediaTime(),from:nil) + delay
    k.duration = duration
    k.fillMode = .backwards
    layer.add(k,forKey:name)
}
panel.alphaValue = reduced ? 1 : 0.32
panel.orderFrontRegardless()
if !reduced {
    // Glass bubbles rise on separate curved trajectories as the card settles.
    for i in 0..<22 {
        let angle = CGFloat(i)*2*CGFloat.pi/22 + 0.07
        let rad = CGFloat(4 + i*7%14)
        let bubble = CAGradientLayer()
        let tint = [violet,mint,blue][i%3]
        bubble.bounds = CGRect(x:0,y:0,width:rad*2,height:rad*2)
        bubble.cornerRadius = rad
        bubble.type = .radial
        bubble.startPoint = CGPoint(x:0.30,y:0.78)
        bubble.endPoint = CGPoint(x:0.96,y:0.05)
        bubble.colors = [NSColor.white.withAlphaComponent(0.9).cgColor,
                         tint.withAlphaComponent(0.25).cgColor,
                         tint.withAlphaComponent(0.04).cgColor,
                         tint.withAlphaComponent(0.44).cgColor]
        bubble.locations = [0,0.2,0.68,1]
        bubble.borderWidth = 1
        bubble.borderColor = tint.withAlphaComponent(0.76).cgColor
        bubble.opacity = 0
        let dx = cos(angle),dy = sin(angle)
        let a = CGPoint(x:center.x+dx*155,y:center.y+dy*110)
        let b = CGPoint(x:center.x+dx*245-dy*18,y:center.y+dy*164)
        let c = CGPoint(x:center.x+dx*282+dy*6,y:center.y+dy*177+4)
        bubble.position = c
        bottom.insertSublayer(bubble,at:0)
        let wait = 0.32+Double(i%5)*0.055
        let duration = 1.16+Double(i%4)*0.15
        key(bubble,"position",[NSValue(point:a),NSValue(point:b),NSValue(point:c)],[0,0.36,1],duration,wait)
        key(bubble,"opacity",[0,0.96,0.67,0],[0,0.26,0.66,1],duration,wait)
        key(bubble,"transform.scale",[0.32,1.14,1],[0,0.47,1],duration,wait)
    }
    let shine = CAGradientLayer()
    shine.frame = CGRect(x:370,y:-10,width:125,height:240)
    shine.colors = [NSColor.clear.cgColor,NSColor.white.withAlphaComponent(0.20).cgColor,NSColor.clear.cgColor]
    shine.startPoint = CGPoint(x:0,y:0.60)
    shine.endPoint = CGPoint(x:1,y:0.40)
    matte.layer?.addSublayer(shine)
    key(shine,"position.x",[-90,450],[0,1],0.83,0.52)
    key(mark,"strokeEnd",[0,1],[0,1],0.34,0.57)
    key(seal,"transform.scale",[0.15,1.18,1],[0,0.66,1],0.52,0.50)
    key(body,"transform.scale",[0.76,1.035,1],[0,0.74,1],0.77,0)
    key(body,"transform.rotation.z",[comesFromRight ? -0.062 : 0.062,0,0],[0,0.75,1],0.64,0)
    NSAnimationContext.runAnimationGroup({context in
        context.duration = 0.59
        context.timingFunction = CAMediaTimingFunction(name:.easeOut)
        panel.animator().setFrameOrigin(end)
        panel.animator().alphaValue = 1
    },completionHandler:nil)
}
DispatchQueue.main.asyncAfter(deadline:.now()+2.95) {
    NSAnimationContext.runAnimationGroup({context in
        context.duration = reduced ? 0.12 : 0.36
        if !reduced { panel.animator().setFrameOrigin(NSPoint(x:end.x,y:end.y+18)) }
        panel.animator().alphaValue = 0
    },completionHandler:{
        panel.orderOut(nil)
        app.terminate(nil)
    })
}
app.run()
