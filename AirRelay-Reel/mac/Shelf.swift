import AppKit
import QuartzCore
import ImageIO

struct Transfer: Decodable {
    let id: String
    let name: String
    let total: Int64
    let done: Int64
    let phase: String
    let direction: String
    let path: String
    let updated: Double
    var fraction: Double { total == 0 ? (phase == "verified" ? 1 : 0) : min(1,max(0,Double(done)/Double(total))) }
}
let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".airrelay-gesture")
let snapshot = root.appendingPathComponent("identity/reel-events/state.json")
let sender = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/airrelay-gesture")
let ink = NSColor(srgbRed:0.075,green:0.10,blue:0.16,alpha:1)
let muted = NSColor(srgbRed:0.66,green:0.73,blue:0.82,alpha:1)
let mint = NSColor(srgbRed:0.44,green:0.92,blue:0.79,alpha:1)
let purple = NSColor(srgbRed:0.73,green:0.64,blue:1,alpha:1)
func label(_ value:String,_ size:CGFloat,_ color:NSColor,_ bold:Bool=false) -> NSTextField {
    let l = NSTextField(labelWithString:value)
    l.font = .systemFont(ofSize:size,weight:bold ? .semibold : .regular)
    l.textColor = color; l.lineBreakMode = .byTruncatingMiddle; l.maximumNumberOfLines=1
    return l
}
func thumb(_ t:Transfer)->NSImage? {
    guard t.phase=="verified", t.direction=="receive", !t.path.isEmpty else {
        return NSImage(systemSymbolName:t.direction=="receive" ? "arrow.down.doc" : "arrow.up.doc",accessibilityDescription:nil)
    }
    let url=URL(fileURLWithPath:t.path)
    if let src=CGImageSourceCreateWithURL(url as CFURL,nil),
       let cg=CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:256,kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary) {
        return NSImage(cgImage:cg,size:.zero)
    }
    return NSWorkspace.shared.icon(forFile:t.path)
}
final class PassiveImage: NSImageView {
    override func hitTest(_ point:NSPoint)->NSView? { nil }
}
final class FileTile: NSView, NSDraggingSource {
    let entry:Transfer
    let thumbnail:NSImageView
    init(_ t:Transfer){
        entry=t;thumbnail=PassiveImage(frame:NSRect(x:10,y:12,width:74,height:61))
        super.init(frame:NSRect(x:0,y:0,width:320,height:86))
        wantsLayer=true;layer?.backgroundColor=NSColor(srgbRed:0.12,green:0.16,blue:0.23,alpha:1).cgColor;layer?.cornerRadius=14
        thumbnail.image=thumb(t);thumbnail.imageScaling = .scaleProportionallyUpOrDown;thumbnail.wantsLayer=true
        thumbnail.layer?.cornerRadius=8;thumbnail.layer?.masksToBounds=true
        if t.phase != "verified" || t.direction != "receive" {thumbnail.contentTintColor=purple}
        addSubview(thumbnail)
        if t.phase=="transferring" {
            // Move a small marker along the thumbnail in proportion to actual bytes.
            let bead=NSView(frame:NSRect(x:12+CGFloat(t.fraction)*62,y:13,width:8,height:8))
            bead.wantsLayer=true;bead.layer?.cornerRadius=4;bead.layer?.backgroundColor=mint.cgColor;addSubview(bead)
        }
        let name=label(t.name,14,.white,true);name.frame=NSRect(x:95,y:57,width:215,height:18);addSubview(name)
        let detail:String
        switch t.phase {
        case "verified":detail=t.direction=="receive" ? "✓ Saved · Drag to Finder or an app" : "✓ Verified on phone"
        case "awaiting":detail="Sent · Waiting for phone verification"
        case "verifying":detail="Checking original…"
        case "failed":detail="Transfer interrupted"
        case "saved":detail="Saved"
        default:detail="\(Int(t.fraction*100))% · "+(t.direction=="receive" ? "Receiving" : "Sending")
        }
        let status=label(detail,11,t.phase=="verified" ? mint:muted);status.frame=NSRect(x:95,y:32,width:215,height:17);addSubview(status)
        let track=NSView(frame:NSRect(x:95,y:17,width:213,height:4));track.wantsLayer=true;track.layer?.cornerRadius=2;track.layer?.backgroundColor=muted.withAlphaComponent(0.22).cgColor
        let bar=NSView(frame:NSRect(x:0,y:0,width:213*CGFloat(t.fraction),height:4));bar.wantsLayer=true;bar.layer?.backgroundColor=(t.phase=="verified" ? mint:purple).cgColor;bar.layer?.cornerRadius=2;track.addSubview(bar);addSubview(track)
        setAccessibilityLabel(t.name+" "+detail)
    }
    required init?(coder:NSCoder){nil}
    override func mouseDown(with event:NSEvent){
        if event.clickCount==2 && entry.phase=="verified" && entry.direction=="receive" && FileManager.default.fileExists(atPath:entry.path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath:entry.path)])
        }
    }
    override func mouseDragged(with event:NSEvent){
        guard entry.phase=="verified",entry.direction=="receive",FileManager.default.fileExists(atPath:entry.path),!entry.path.isEmpty else{return}
        let item=NSDraggingItem(pasteboardWriter:URL(fileURLWithPath:entry.path) as NSURL)
        item.setDraggingFrame(NSRect(x:12,y:12,width:74,height:61),contents:thumbnail.image)
        let session=beginDraggingSession(with:[item],event:event,source:self);session.animatesToStartingPositionsOnCancelOrFail=true
    }
    func draggingSession(_ session:NSDraggingSession,sourceOperationMaskFor context:NSDraggingContext)->NSDragOperation { .copy }
}
final class DropPad:NSView {
    var message:NSTextField!
    var active=false
    override init(frame:NSRect){
        super.init(frame:frame)
        wantsLayer=true;layer?.backgroundColor=mint.withAlphaComponent(0.08).cgColor;layer?.borderColor=mint.withAlphaComponent(0.45).cgColor;layer?.borderWidth=1;layer?.cornerRadius=12
        message=label("＋  Drop Finder files to send to phone",13,mint,true);message.alignment = .center;message.frame=NSRect(x:0,y:14,width:frame.width,height:19);addSubview(message)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder:NSCoder){nil}
    override func draggingEntered(_ sender:NSDraggingInfo)->NSDragOperation {
        if active{return []}
        layer?.backgroundColor=mint.withAlphaComponent(0.24).cgColor;return .copy
    }
    override func draggingExited(_ sender:NSDraggingInfo?){layer?.backgroundColor=mint.withAlphaComponent(0.08).cgColor}
    override func performDragOperation(_ dragging:NSDraggingInfo)->Bool {
        draggingExited(dragging)
        guard !active,let arr=dragging.draggingPasteboard.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL] else{return false}
        let files=arr.filter { (try? $0.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile)==true }
        guard !files.isEmpty else{return false}
        active=true;message.stringValue="Preparing originals…"
        DispatchQueue.global(qos:.utility).async {
            let p=Process();p.executableURL=sender;p.arguments=["send"]+files.map{$0.path}
            let null=FileHandle.nullDevice;p.standardOutput=null;p.standardError=null
            var success=false
            do {try p.run();p.waitUntilExit();success=p.terminationStatus==0} catch {}
            DispatchQueue.main.async {
                self.active=false;self.message.stringValue=success ? "Ready · Open AirRelay on phone" : "Could not queue · Check AirRelay status"
            }
        }
        return true
    }
}
final class Shelf:NSObject,NSApplicationDelegate {
    var window:NSPanel!
    var rows:NSView!
    var drop:DropPad!
    var title:NSTextField!
    var timer:Timer?
    var last:Data?
    var changed=Date()
    var known=Set<String>()
    var phases=[String:String]()
    var fileStamp:Date?
    var pin=false
    func applicationDidFinishLaunching(_ notification:Notification){
        let screen=NSScreen.screens.first(where:{$0.frame.contains(NSEvent.mouseLocation)}) ?? NSScreen.main
        guard let area=screen?.visibleFrame else{NSApp.terminate(nil);return}
        let rect=NSRect(x:area.maxX-378,y:area.midY-226,width:354,height:452)
        window=NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        window.level = .statusBar;window.hidesOnDeactivate=false;window.canHide=false;window.isReleasedWhenClosed=false
        window.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle];window.backgroundColor = .clear;window.isOpaque=false;window.hasShadow=true
        window.isMovableByWindowBackground=true
        let container=NSView(frame:NSRect(x:0,y:0,width:354,height:452));window.contentView=container;container.wantsLayer=true
        container.layer?.backgroundColor=ink.withAlphaComponent(0.98).cgColor;container.layer?.cornerRadius=23;container.layer?.borderColor=purple.withAlphaComponent(0.5).cgColor;container.layer?.borderWidth=1
        title=label("AirRelay   ·   Nearby",20,.white,true);title.frame=NSRect(x:18,y:410,width:232,height:25);container.addSubview(title)
        let close=NSButton(title:"×",target:self,action:#selector(closeShelf));close.isBordered=false;close.contentTintColor=muted;close.frame=NSRect(x:310,y:410,width:28,height:26);container.addSubview(close)
        let pinButton=NSButton(title:"Pin",target:self,action:#selector(togglePin(_:)));pinButton.isBordered=false;pinButton.contentTintColor=mint;pinButton.frame=NSRect(x:260,y:410,width:49,height:26);container.addSubview(pinButton)
        let sub=label("Verified files · Drag out to use",12,muted);sub.frame=NSRect(x:18,y:383,width:318,height:19);container.addSubview(sub)
        rows=NSView(frame:NSRect(x:17,y:101,width:320,height:278));container.addSubview(rows)
        drop=DropPad(frame:NSRect(x:17,y:42,width:320,height:47));container.addSubview(drop)
        let note=label("Your originals remain in the receiving folder.",10,muted);note.frame=NSRect(x:20,y:14,width:315,height:17);container.addSubview(note)
        window.orderFrontRegardless();refresh()
        timer=Timer.scheduledTimer(withTimeInterval:0.20,repeats:true){[weak self] _ in self?.refresh()}
    }
    @objc func closeShelf(){NSApp.terminate(nil)}
    @objc func togglePin(_ sender:NSButton){pin.toggle();sender.title=pin ? "Pinned":"Pin"}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool)->Bool {
        changed=Date();window?.orderFrontRegardless();refresh();return true
    }
    func refresh(){
        if NSEvent.pressedMouseButtons != 0 {return}
        let stamp=(try? snapshot.resourceValues(forKeys:[.contentModificationDateKey]))?.contentModificationDate
        if stamp != fileStamp,let data=try? Data(contentsOf:snapshot),data != last,
           let items=try? JSONDecoder().decode([Transfer].self,from:data){
            fileStamp=stamp;last=data;changed=Date()
            rows.subviews.forEach{$0.removeFromSuperview()}
            let visible=Array(items.sorted{$0.updated>$1.updated}.prefix(3))
            if visible.isEmpty {
                let empty=label("Waiting for a nearby transfer",14,muted);empty.frame=NSRect(x:20,y:125,width:290,height:22);rows.addSubview(empty)
            }
            for (i,t) in visible.enumerated(){
                let tile=FileTile(t);tile.frame.origin=NSPoint(x:0,y:190-CGFloat(i)*94);rows.addSubview(tile)
                let first=known.insert(t.id).inserted
                let landed=t.phase=="verified" && phases[t.id] != "verified"
                phases[t.id]=t.phase
                if landed && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    let bounce=CAKeyframeAnimation(keyPath:"transform.scale")
                    bounce.values=[0.91,1.035,1.0];bounce.keyTimes=[0,0.65,1];bounce.duration=0.46
                    tile.layer?.add(bounce,forKey:"verified")
                    tile.layer?.borderColor=mint.cgColor;tile.layer?.borderWidth=1
                    let sheen=CABasicAnimation(keyPath:"borderWidth");sheen.fromValue=2;sheen.toValue=0;sheen.duration=0.9
                    tile.layer?.borderWidth=0;tile.layer?.add(sheen,forKey:"glow")
                }
                if first && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    let animation=CABasicAnimation(keyPath:"transform.translation.x");animation.fromValue=190;animation.toValue=0;animation.duration=0.38;animation.timingFunction=CAMediaTimingFunction(name:.easeOut);tile.layer?.add(animation,forKey:"arrival")
                }
            }
            title.stringValue=visible.contains{$0.phase=="transferring" || $0.phase=="verifying"} ? "AirRelay   ·   Transferring" : "AirRelay   ·   Nearby"
            if visible.contains(where:{$0.phase=="transferring" || $0.phase=="verifying"}){window.orderFrontRegardless()}
        }
        if !pin && !drop.active && Date().timeIntervalSince(changed)>120 {NSApp.terminate(nil)}
    }
}
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate=Shelf()
app.delegate=delegate
app.run()
