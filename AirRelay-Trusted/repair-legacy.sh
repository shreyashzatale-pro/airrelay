#!/bin/bash
# Mac-only AirRelay Trusted update. No network downloads. Run popup first, then clean.
# Other options include list (read-only preview) and undo (restore previous helper).
set -eu
umask 077
cd "$HOME"
PY="$(cat "$HOME/.airrelay-gesture/python-path")" || { echo "AirRelay Trusted is not installed."; exit 1; }
exec "$PY" -B - "$@" <<'AIRRELAY_REPAIR_PYTHON'
import sys,pathlib,os,shutil,subprocess,tempfile,plistlib,secrets,hashlib,json,zipfile,re,http.client
from contextlib import closing
P=pathlib.Path
d=P.home()/'.airrelay-gesture'
overlay=d/'AirRelayOverlay'
old=d/'AirRelayOverlay.before-popup'
bundle=d/'Receipt.app'
downloads=P.home()/'Downloads'
sdk=P.home()/'Library/Android/sdk'
def run(args,**kw):return subprocess.run([str(a) for a in args],check=True,**kw)
def check():
    if not (d/'airrelay.py').is_file() or not (d/'python-path').is_file() or d.is_symlink():
        sys.exit('AirRelay Trusted installation missing or unexpected. No changes made.')
    if any(p.is_symlink() for p in (overlay,bundle,old)):sys.exit('Unexpected link in AirRelay folder. No changes made.')
def status():
    try:
        with closing(http.client.HTTPConnection('127.0.0.1',8770,timeout=2)) as c:
            c.request('GET','/')
            r=c.getresponse();cookie=r.getheader('Set-Cookie','').partition(';')[0];r.read()
            if not cookie.startswith('ar='):return None
        with closing(http.client.HTTPConnection('127.0.0.1',8770,timeout=2)) as c:
            c.request('GET','/api/state',headers={'Cookie':cookie,'X-AirRelay':'1'})
            r=c.getresponse()
            if r.status==200:return json.loads(r.read())
    except Exception:pass
def restore():
    if not old.is_file():sys.exit('No previous animation helper saved.')
    with tempfile.TemporaryDirectory(dir=d) as temp:
        f=P(temp)/'saved'
        shutil.copy2(old,f)
        os.replace(f,overlay)
    print('Original animation helper restored. No change to your files or pairing.')
def popup():
    if bundle.exists() and not (bundle/'Contents/MacOS/Receipt').is_file():sys.exit('Unexpected Receipt.app. Stopping safely.')
    with tempfile.TemporaryDirectory(dir=d,prefix='new-popup-') as temp:
        p=P(temp)
        src=p/'main.swift';src.write_text(SWIFT)
        app=p/'Receipt.app';contents=app/'Contents';exe=contents/'MacOS/Receipt'
        exe.parent.mkdir(parents=True)
        (contents/'Info.plist').write_bytes(plistlib.dumps(dict(CFBundleDisplayName='AirRelay',CFBundleName='AirRelay Receipt',
          CFBundleIdentifier='local.airrelay.gesture.receipt',CFBundleExecutable='Receipt',CFBundleInfoDictionaryVersion='6.0',
          CFBundlePackageType='APPL',CFBundleShortVersionString='4.1',CFBundleVersion='41',LSUIElement=True,NSHighResolutionCapable=True)))
        print('Building the Mac popup with the local Swift compiler…',flush=True)
        run(['xcrun','swiftc','-swift-version','5','-O',src,'-o',exe,'-framework','AppKit','-framework','QuartzCore','-framework','AVFoundation','-framework','ImageIO'])
        run(['/usr/bin/codesign','--force','--sign','-',app])
        run(['/usr/bin/codesign','--verify',app])
        new=p/'AirRelayOverlay'
        new.write_text(WRAPPER);new.chmod(0o700)
        run(['/bin/bash','-n',new])
        if overlay.exists():
            if not old.exists():shutil.copy2(overlay,old)
            shutil.copy2(overlay,p/'prior')
        prior=p/'prior.app'
        if bundle.exists():os.replace(bundle,prior)
        try:
            os.replace(app,bundle)
            os.replace(new,overlay)
            print('Look for a centred card labelled AirRelay popup test for about six seconds.',flush=True)
            run([overlay,d/'airrelay.py','right','demo','','AirRelay popup test'],timeout=22)
        except BaseException:
            if (p/'prior').exists():os.replace(p/'prior',overlay)
            elif overlay.exists() and overlay.read_text()==WRAPPER:overlay.unlink()
            if bundle.exists():os.replace(bundle,p/'failed.app')
            if prior.exists():os.replace(prior,bundle)
            print('Popup test failed. Previous state restored. Check ~/.airrelay-gesture/popup.log')
            raise
    state=status()
    if not state:print('Receiver status unavailable. Run ~/.local/bin/airrelay-gesture status')
    elif state.get('nativeOverlay'):print('The receiver already calls this popup. Send one photo now.')
    elif state.get('outgoing'):print('Finish pending Mac transfers, then stop and start the receiver to enable popups.')
    else:
        print('Native helper was inactive. After all transfers finish run ~/.local/bin/airrelay-gesture stop && sleep 3 && ~/.local/bin/airrelay-gesture start')
    print('Restore the old helper at any time using this script with the undo option.')

SWIFT = r'''import AppKit
import AVFoundation
import ImageIO
import QuartzCore

// A non-activating, short-lived receipt. This process never writes to a media file.
let args = CommandLine.arguments
guard args.count >= 2 else { exit(1) }
let url = URL(fileURLWithPath: args[1])
let demo = args.count <= 3 || args[3] == "demo"
let marker = args.count > 6 ? args[6] : ""
func confirmWindow(_ result:String) {
    guard marker.count == 32, marker.allSatisfy({ $0.isHexDigit }) else {return}
    let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".airrelay-gesture",isDirectory:true)
    let path = folder.appendingPathComponent(".window-" + marker)
    try? result.write(to:path,atomically:true,encoding:.utf8)
}
let comesFromRight = args.count > 2 && args[2] == "left"
let mode = args.count > 3 ? args[3] : "demo"
let displayName = args.count > 5 ? args[5] : url.lastPathComponent
let isDemo = mode == "demo"
let verified = mode == "verified" || mode == "delivered"
let delivered = mode == "delivered"
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let mouse = NSEvent.mouseLocation
guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main ?? NSScreen.screens.first else { exit(2) }
let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
let area = screen.visibleFrame
let W: CGFloat = 610, H: CGFloat = 396
let end = NSPoint(x: area.midX - W/2, y: area.midY - H/2)

let panel = NSPanel(contentRect: NSRect(origin: end, size: NSSize(width: W,height: H)),
                    styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)

panel.hidesOnDeactivate = false
panel.isFloatingPanel = true
panel.level = .statusBar
panel.isExcludedFromWindowsMenu = true
panel.animationBehavior = .none
panel.canHide = false
panel.backgroundColor = .clear
panel.isOpaque = false
panel.hasShadow = false
panel.ignoresMouseEvents = true
panel.isReleasedWhenClosed = false
panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.stationary]
let stage = NSView(frame: NSRect(x:0,y:0,width:W,height:H))
panel.contentView = stage
stage.wantsLayer = true
if stage.layer == nil {stage.layer = CALayer()}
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
    return NSImage(size:NSSize(width:1,height:1))
}

let box = NSView(frame:NSRect(x:117,y:58,width:376,height:280))
stage.addSubview(box)
box.wantsLayer = true
if box.layer == nil { box.layer = CALayer() }
guard let body = box.layer else { exit(4) }
body.backgroundColor = ink.cgColor
body.borderWidth = 1.0
body.borderColor = violet.withAlphaComponent(0.66).cgColor
body.cornerRadius = 24
body.shadowColor = violet.cgColor
body.shadowOpacity = 0.42
body.shadowRadius = 24
body.shadowOffset = CGSize(width:0,height:-5)
let matte = NSView(frame:NSRect(x:12,y:72,width:352,height:196))
box.addSubview(matte)
matte.wantsLayer = true
if matte.layer == nil {matte.layer = CALayer()}
matte.layer?.backgroundColor = NSColor(srgbRed:0.028,green:0.038,blue:0.076,alpha:1).cgColor
matte.layer?.cornerRadius = 16
matte.layer?.masksToBounds = true
let view = NSImageView(frame:matte.bounds)
view.image = NSImage(systemSymbolName: demo ? "paperplane.fill" : (video ? "film" : (image ? "photo" : "doc.fill")), accessibilityDescription:"AirRelay")
view.contentTintColor = violet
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
let attrs: [FileAttributeKey:Any]? = demo ? nil : (try? FileManager.default.attributesOfItem(atPath:url.path))
let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
let readable = demo ? "AirRelay on this Mac" : ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file)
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
@MainActor func presentReceipt() {
panel.setFrameOrigin(end)
panel.alphaValue = 1
panel.orderFrontRegardless()
panel.displayIfNeeded()
if !reduced {
    // The window stays on-screen even if the compositor skips an animation.
    key(body,"transform.translation.x",[comesFromRight ? 93 : -93, -5, 0],[0,0.72,1],0.60,0)
    // Glass bubbles rise on separate curved trajectories as the card settles.
    for i in 0..<22 {
        let angle = CGFloat(i)*2*CGFloat.pi/22 + 0.07
        let rad = CGFloat(5 + (i*5)%13)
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
}
// A short retry covers a Space transition or activation during startup.
DispatchQueue.main.asyncAfter(deadline:.now()+0.65) {
    panel.setFrameOrigin(end)
    panel.orderFrontRegardless()
    panel.displayIfNeeded()
    let visible = panel.isVisible && panel.alphaValue > 0 && panel.frame.intersects(area)
    confirmWindow(visible ? (reduced ? "visible-reduced" : "visible") : "hidden")
}
if !demo {
    // Keep the card visible even when an unusual video takes time to decode.
    DispatchQueue.global(qos:.userInitiated).async {
        let pic = thumbnail()
        DispatchQueue.main.async {
            view.contentTintColor = nil
            view.image = pic.size.width <= 1 ? NSWorkspace.shared.icon(forFile:url.path) : pic
            view.needsDisplay = true
        }
    }
}
let stay:Double = demo ? 5.6 : 4.4
DispatchQueue.main.asyncAfter(deadline:.now()+stay) {
    NSAnimationContext.runAnimationGroup({context in
        context.duration = reduced ? 0.10 : 0.32
        panel.animator().alphaValue = 0
    },completionHandler:{
        panel.orderOut(nil)
        app.terminate(nil)
    })
}
}
let observer = NotificationCenter.default.addObserver(forName:NSApplication.didFinishLaunchingNotification,object:app,queue:.main) { _ in
    DispatchQueue.main.async { presentReceipt() }
}
DispatchQueue.main.asyncAfter(deadline:.now()+9.5) { app.terminate(nil) }
app.run()
'''
TRASH = r'''import Foundation
guard CommandLine.arguments.count == 2 else { exit(1) }
do {
    let target = URL(fileURLWithPath:CommandLine.arguments[1])
    try FileManager.default.trashItem(at:target,resultingItemURL:nil)
} catch {
    fputs("Move to Trash failed. The item has been left in place.\n",stderr)
    exit(2)
}
'''
WRAPPER = r'''#!/bin/bash
set -e
umask 077
DIR="$HOME/.airrelay-gesture"
exec "$(cat "$DIR/python-path")" -B - "$@" <<'RUNRECEIPT'
import pathlib,secrets,subprocess,sys,time,os
d=pathlib.Path.home()/'.airrelay-gesture'
app=d/'Receipt.app'
token=secrets.token_hex(16)
flag=d/('.window-'+token)
a=sys.argv[1:]
if not a:sys.exit(1)
if len(a)<5:
    a=[a[0],a[1] if len(a)>1 else 'right','demo','',pathlib.Path(a[0]).name]
a=a[:5]+[token]
kind=a[2] if a[2] in ('verified','delivered','demo','received') else 'other'
log=d/'popup.log'
def report(info):
    try:
        with log.open('w' if log.exists() and log.stat().st_size>64000 else 'a') as fp:
            print(time.strftime('%Y-%m-%d %H:%M:%S'),kind,info,file=fp)
    except OSError:pass
report('requested')
for method,cmd in [('desktop',['/usr/bin/open','-n','-g','-W',str(app),'--args']),('direct',[str(app/'Contents/MacOS/Receipt')])]:
    try:
        r=subprocess.run(cmd+a,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=9)
        state='exit '+str(r.returncode)
    except subprocess.TimeoutExpired:state='timeout'
    except OSError as exc:state='error '+str(exc.errno)
    if flag.is_file():
        state=flag.read_text().strip()
        flag.unlink()
    report(method+' '+state)
    if state in ('visible','visible-reduced'):
        print('Mac reported an on-screen card.' if state=='visible' else 'Mac reported an on-screen card. Reduce Motion is enabled.')
        sys.exit(0)
print('The Mac did not confirm the preview. Check ~/.airrelay-gesture/popup.log')
sys.exit(1)
RUNRECEIPT
'''
INDEX = {
  "AirRelay-DirectShare": {
    "zip": "f1ce3d1dd9c77a3062cef49da5a33d4bd461d3dfa334316e8625ab6896567fc9",
    "files": {
      "README.md": "149a30d52890f782a3c2155c092002b9cdd4a85f25e1f66b14723e185168d5c8",
      "build-android.sh": "0a30d2b6908a7a37ce284e4a7ceb2cc940dd8482667e0b867bd6b506f45ac807",
      "mac/AirRelayOverlay.swift": "97fd94b429ed8d56532d03d1d7714030eac1af716f492580ebde2880f32a04df",
      "mac/airrelay.py": "6e370e4509759aa07618dc7cd3cb9cd31191b201f3482d1e19260011909d47a4",
      "install-mac.sh": "d7b8695aa8e032f5d0274b22748d299576e1635d0c066501fb3a877a67a2e683",
      "android/res/drawable/ic_airrelay.xml": "bd04a6be4c77545427020ce2f8aa621d6630139d367b4faa54976a0a57d1f570",
      "android/ShareActivity.java": "e487837fbd0b21b02862149d3d566f4555351970bac212e3d338e077c4c84c18",
      "android/AndroidManifest.xml": "d728dd036010325ed256ba04a3a194695e40057eb567be224dbd5cf67d26ad48",
      "android/MainActivity.java": "366a6032675c6e4474a650cd6e0cbf872bc32553b2769c2508b663ab6a1aa5c8"
    }
  },
  "AirRelay-Gesture": {
    "zip": "88c310ba4b64347baf95d135b7c6c26bfa602c7ec9e58695b6f2187353278fb8",
    "files": {
      "README.md": "68c5d73ff0805b0531ecf901c0ad668e7c48dbe7b664e05ca62d7e394e84427b",
      "build-android.sh": "4191d8c0a303f242a27c22bfd93bb2c6b0ac12f05164235f989ea2f4cc709912",
      "mac/AirRelayOverlay.swift": "97fd94b429ed8d56532d03d1d7714030eac1af716f492580ebde2880f32a04df",
      "mac/airrelay.py": "b7e6e868d210039224fd4a74d01e7bd5d3e219c71749c52ea507fa5acfe80377",
      "install-mac.sh": "d7b8695aa8e032f5d0274b22748d299576e1635d0c066501fb3a877a67a2e683",
      "android/AndroidManifest.xml": "78a344101953188dd8d4dab2917eb9b5fd1478f71f96adfae3fb4c795c1f9cb3",
      "android/MainActivity.java": "ef4fa69715aac37c6bbb587cf8fb7a901c94e8b226419d69906a97cf2f6d9801"
    }
  },
  "AirRelay-Original": {
    "zip": "3dd58781c8b2f8d631e8f602411dd6bf6f786051ad90121fe761e553cf7b98d7",
    "files": {
      "README.md": "f0749ea057b448415e899fc8947823f9b921c44e5d2149f9b4ede732f1c2d1cb",
      "android/AndroidManifest.xml": "86e65f1a761f100477b52f2724b1a39e1c5f7a11f7def60a1b74e85666c61d41",
      "android/MainActivity.java": "8b5740a264bc7b2ef0ca4ce6ebdf867ebe09597f84da36977261c285a29cdff2",
      "android/OriginalBytes.java": "fc75e3f40c7d141ab4510858805faaa4b414ffe4f0e1dd0d781954bc7333e309",
      "android/ShareActivity.java": "b7318e013b3d63864f4e681ce00e004b6375d9c0d4d22b36cdb2f09e41020401",
      "android/TransferOrbit.java": "84dc3a637ff27cee9d63cb4b0158159b52773d3e4cf8f1f4a147595a093fcdf0",
      "android/res/drawable/ic_airrelay.xml": "bd04a6be4c77545427020ce2f8aa621d6630139d367b4faa54976a0a57d1f570",
      "build-android.sh": "6f6b42952900432f779bc5c82513a6b0b05fb3351601016d93e2da786f566ed5",
      "install-mac.sh": "a943bd98d0fb833c389d2b5df29ed1466e5e128d733a1e87003915516b9db144",
      "mac/AirRelayOverlay.swift": "9a58e153b042d8db422f1ca0486801bffbcfe3956d92bd70f860ff4338491c59",
      "mac/airrelay.py": "bfb733a6869b31ae8b955aefa4270015df49fc70bbc0ae16aabda4b65f30828e",
      "tests/MediaProbe.java": "ed849f1e68958f7facb724a6ba1eedad11d2ef243496e602ba26c096d70031c0",
      "tests/verify.py": "027cfe4a0b26de7837014dc34e8fe1f142d6ce17c5e8f3f45422617cfb014588"
    }
  },
  "AirRelay-Trusted": {
    "zip": "abd64ca6687e2d88c0c320a81671bdced98d26ca9ad0d7edbe00bb33d347b452",
    "files": {
      "README.md": "7735947cb1a61346952fe35a256ee312ab1a0094583c66c27452368bf39bec65",
      "android/AndroidManifest.xml": "53b4873328532f4e2bcd86017db650aad6c4f68936325d8b25daa6dbabb4b78d",
      "android/MainActivity.java": "12566b8d6b9e71d1a2a62924895c2276c7a09b28451cbacad18c886506844d96",
      "android/OriginalBytes.java": "fc75e3f40c7d141ab4510858805faaa4b414ffe4f0e1dd0d781954bc7333e309",
      "android/PairStore.java": "9a4d19c724a3ea57992d15fd9ba8511bb7c884644394c5cbfcbb06f738b070d8",
      "android/ShareActivity.java": "8d46c1a4945c590fbf05813336788f2e49534548e42a8a84b119ad207547549a",
      "android/TransferOrbit.java": "84dc3a637ff27cee9d63cb4b0158159b52773d3e4cf8f1f4a147595a093fcdf0",
      "android/TrustActivity.java": "f9b0b571816de34541aef5667c9f71d90f24bdeceeb94ce9544b0e9a7f161c52",
      "android/TrustedLink.java": "6f44f4b684fb0deb5a79c29415b62554865525e60fbf5b124c032d4aab25f126",
      "android/res/drawable/ic_airrelay.xml": "bd04a6be4c77545427020ce2f8aa621d6630139d367b4faa54976a0a57d1f570",
      "build-android.sh": "20ed3769f6ca7f6f7037f9e02104229c067c763cf630ca57d3a71983c5de25a7",
      "install-mac.sh": "99441bfc88636e7d62eeefd942052ca18dbe4a8ec8acf0f122f8afc24a04f971",
      "mac/AirRelayOverlay.swift": "9a58e153b042d8db422f1ca0486801bffbcfe3956d92bd70f860ff4338491c59",
      "mac/airrelay.py": "7e648d41d54fb88180008c247083daa3fac79af79dcec7fcaf87dfe74355fb0c",
      "mac/launcher.sh": "f45118fd5c27e1e615359fae4186a96573d2d988364f895663da699e7358afb4",
      "mac/link.py": "d4dcbd368d521c4f7e339a5cdb65cfe92dd68d3f462a20d7f24c6ad8d4fe1155",
      "setup.sh": "2212e0ddcb71967283c4907371ec4df62dc142df9cfebcb9367e637bd4b1a855",
      "tests/MediaProbe.java": "ce48c0449df4991c167f73c9024360b45fc09062294da70ac31f1656d917d081",
      "tests/PairProbe.java": "f34680f86e2643467b8b3a99c24b7a6996b8fb7c02c7651038eb22c581ea0ddf",
      "tests/verify.py": "2c0f243c4477a350a2055cc44f20df7717cec8db5b60ddc75f3d168e597a46b7"
    }
  }
}
def sha(path):
    h=hashlib.sha256()
    with path.open("rb") as stream:
        for part in iter(lambda:stream.read(1024*1024),b''):h.update(part)
    return h.hexdigest()
def is_apk(f):
    if f.is_symlink() or not f.is_file() or f.stat().st_size>32*1024*1024:return False
    try:
        with zipfile.ZipFile(f) as apk:
            if apk.getinfo('AndroidManifest.xml').file_size>512000:return False
            data=apk.read('AndroidManifest.xml')
            return 'classes.dex' in apk.namelist() and any('local.airrelay.gesture'.encode(enc) in data for enc in ['utf8','utf-16-le'])
    except (OSError,zipfile.BadZipFile,KeyError):return False
def stock(folder,base):
    records=INDEX[base]['files']
    parents=set(str(p) for rel in records for p in P(rel).parents)
    seen=set()
    for f in folder.rglob('*'):
        rel=f.relative_to(folder).as_posix()
        if f.is_symlink():return False
        if f.is_dir():
            if rel not in parents:return False
        elif not f.is_file():return False
        elif rel in records:
            if f.stat().st_size>2*1024*1024 or sha(f)!=records[rel]:return False
            seen.add(rel)
        elif rel==base+'.apk' and is_apk(f):continue
        elif rel=='.DS_Store':continue
        else:return False
    return seen==set(records)
def sdkok(f,kind):
    if f.is_symlink() or not f.is_dir() or f.resolve()!=f:return False
    prop=f/'source.properties'
    if not prop.is_file() or prop.is_symlink():return False
    data=prop.read_text(errors='replace')
    if kind=='platforms':
        good=(f/'android.jar').is_file() and re.search(r'(?m)^AndroidVersion.ApiLevel\s*=\s*35\s*$',data)
    else:
        good=(f/'aapt2').is_file() and re.search(r'(?m)^Pkg.Revision\s*=\s*35\.0\.0\s*$',data)
    if not good:return False
    for x in f.rglob('*'):
        if x.is_symlink():
            try:x.resolve(strict=True).relative_to(f)
            except (ValueError,RuntimeError,OSError):return False
        if x.suffix.lower() in ('.heic','.mov','.pdf','.docx','.xlsx','.p12','.keystore','.jks'):return False
        if x.suffix.lower() in ('.jpg','.jpeg','.mp4') and not x.relative_to(f).as_posix().startswith('data/res/'):return False
    return True
def candidates():
    if downloads.is_dir() and downloads.resolve()==downloads:
        for item in sorted(downloads.iterdir()):
            if item.is_symlink():continue
            for base,meta in INDEX.items():
                m=re.fullmatch(re.escape(base)+r'(?: ?\([0-9]+\)| [0-9]+)?(\.zip|\.apk)?',item.name)
                if not m:continue
                if m[1]=='.zip' and item.is_file() and item.stat().st_size<1000000 and sha(item)==meta['zip']:yield item
                elif m[1]=='.apk' and is_apk(item):yield item
                elif not m[1] and item.is_dir() and stock(item,base):yield item
                else:print('Kept changed or unrecognized item:',item.name)
    for kind,name in [('platforms','android-35'),('build-tools','35.0.0')]:
        item=sdk/kind/name
        if sdkok(item,kind):yield item
        elif item.exists():print('Kept unusual SDK directory:',item)
def cleanup(preview):
    items=list(candidates())
    if not items:
        print('No matching setup files or SDK packages to move.');return
    total=0
    for item in items:
        n=sum(f.stat().st_size for f in item.rglob('*') if f.is_file()) if item.is_dir() else item.stat().st_size
        total+=n
        print('  %7.2f MB  %s'%(n/1000000,item),flush=True)
    print('Selected %.2f MB. Android platform-tools (ADB) will stay installed.'%(total/1000000),flush=True)
    if preview:return
    with tempfile.TemporaryDirectory() as td:
        src=P(td)/'trash.swift';tool=P(td)/'trash'
        src.write_text(TRASH)
        run(['xcrun','swiftc','-swift-version','5',src,'-o',tool])
        moved=0
        for item in items:
            if item.is_symlink() or not item.exists() or item.resolve()!=item:continue
            try:run([tool,item]);moved+=1;print('Moved to Trash:',item.name)
            except subprocess.CalledProcessError:print('Could not move:',item.name)
        print('Moved %d of %d items to Trash. Review the Trash before permanently removing any items.'%(moved,len(items)))
def main():
    if sys.platform!='darwin':sys.exit('Run this on your MacBook.')
    os.umask(0o077)
    check()
    action=sys.argv[1] if len(sys.argv)==2 else ''
    if action=='popup':popup()
    elif action=='undo':restore()
    elif action in ('clean','list'):cleanup(action=='list')
    else:sys.exit('Choose popup, clean, list or undo.')
if __name__=='__main__':
    try:main()
    except (OSError,subprocess.SubprocessError) as e:sys.exit('AirRelay repair stopped. '+str(e))

AIRRELAY_REPAIR_PYTHON
