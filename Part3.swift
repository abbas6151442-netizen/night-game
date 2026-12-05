import UIKit
import SceneKit
import AVFoundation

// texts of the last part: [english, arabic]
let TXT2: [String: (String, String)] = [
    "fear": ("Don't be afraid", "لا تخف"),
    "d1": ("Who are you?", "من أنتم؟"),
    "d2": ("We are like you.", "نحن مثلك."),
    "d3": ("How?", "كيف؟"),
    "d4": ("We got the same illness as you, but what we found out is that it is magic.", "لقد أُصبنا بنفس مرضك، لكن الذي اكتشفناه أنه سحر."),
    "d5": ("You turn into a statue without feeling it.", "تتحول إلى تمثال من دون أن تحس."),
    "d6": ("We tried to help people like you,", "وحاولنا أن نساعد أشخاصًا مثلك،"),
    "d7": ("but something stops us.", "لكن هناك شيء يمنعنا."),
    "credits": ("THE END\n\n\nTHE DREAM\n\n\nProgrammer\nAmeer\n\nEditing\nAmeer\n\nImages\nAmeer\n\nSound\nAmeer\n\nStory\nAmeer\n\nMusic\nDry Hands - C418 (Minecraft)\n\n\nMade with GitHub\non an iPhone 11\nno computer\n\n\nThank you for playing\n\n\n© tik tok : @amlxt\nAmeer\n\n\n",
                "النهاية\n\n\nالحلم\n\n\nالمبرمج\nأمير\n\nالمونتاج\nأمير\n\nالصور\nأمير\n\nالمؤثرات الصوتية\nأمير\n\nالقصة\nأمير\n\nالموسيقى\nDry Hands - C418 (Minecraft)\n\n\nتم تطويرها باستخدام GitHub\nبواسطة جهاز iPhone 11\nبدون كمبيوتر\n\n\nشكرًا لأنك لعبت\n\n\n© tik tok : @amlxt\nأمير\n\n\n")
]
func T2(_ k: String) -> String { let v = TXT2[k]!; return lang == "ar" ? v.1 : v.0 }

var statuesPlayer: AVPlayer?

extension GameView {
    // third place: the long corridor with a statue at the end, like the reference picture
    func build9(_ sc: SCNScene) {
        let R = sc.rootNode, gray = UIColor(white: 0.6, alpha: 1)
        sc.background.contents = gray; sc.fogColor = gray; sc.fogStartDistance = 40; sc.fogEndDistance = 150; bx = 1.8; bz = 60
        let path = SCNNode(geometry: SCNPlane(width: 8, height: 150)); path.geometry?.firstMaterial = tmat("dirt", "jpg", 4, 75)
        path.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0); path.position = SCNVector3(0, 0, -65); R.addChildNode(path)
        for s: Float in [-1, 1] {
            let w = SCNNode(geometry: SCNPlane(width: 150, height: 16)); w.geometry?.firstMaterial = tmat("treewall", "jpg", 30, 1)
            w.eulerAngles = SCNVector3(0, -s * Float.pi / 2, 0); w.position = SCNVector3(s * 4, 8, -65); R.addChildNode(w)
        }
        let h: CGFloat = 2.1, w = h * tex[0].size.width / tex[0].size.height
        let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = tex[0]
        let st = SCNNode(geometry: SCNPlane(width: w, height: h)); st.geometry?.firstMaterial = m; st.position = SCNVector3(0, 1.05, -52)
        let bc = SCNBillboardConstraint(); bc.freeAxes = .Y; st.constraints = [bc]; R.addChildNode(st); monster = st
        // the hidden door behind the statue, with light coming out of it
        let dn = SCNNode()
        let dm = SCNNode(geometry: SCNPlane(width: 2, height: 3)); dm.geometry?.firstMaterial = mat(.white, lit: false); dm.position = SCNVector3(0, 1.5, -57.5)
        let gl = SCNNode(geometry: SCNPlane(width: 10, height: 10)); let gm = mat(.white, lit: false)
        if let im = img("glow", "png") { gm.diffuse.contents = im }
        gm.blendMode = .add; gl.geometry?.firstMaterial = gm; gl.position = SCNVector3(0, 1.5, -57.4)
        dn.addChildNode(dm); dn.addChildNode(gl); dn.isHidden = true; R.addChildNode(dn); xn["door"] = dn
        addLight(.ambient, 800, .white, to: R, at: SCNVector3Zero)
        rig.position = SCNVector3(0, 1.6, 0)
    }
    // the statue says "don't be afraid", steps aside, and the hidden door lights up
    func statueSpeaks() {
        xf["spoke"] = 1; state = 2; jv = .zero
        showSub(T2("fear"), 3)
        after(3.2) {
            self.monster?.runAction(.moveBy(x: -2.4, y: 0, z: 0, duration: 1.2))
            if let d = self.xn["door"] { d.isHidden = false; d.opacity = 0; d.runAction(.fadeIn(duration: 1.2)) }
            self.cam.camera?.bloomIntensity = 1.0
            _ = Snd.play("sting", 0.6)
        }
        after(4.8) { self.xf["open"] = 1; self.state = 1 }
    }
    // walking into the door: everything lights up
    func enterLight() {
        state = 2; jv = .zero; cover.backgroundColor = .white
        UIView.animate(withDuration: 1.4) { self.cover.alpha = 1 }
        after(1.7) { self.night = 10; self.begin() }
    }

    // last place: his statues video (a still picture at first, with the dialogue), then only the song and the credits
    func build10(_ sc: SCNScene) {
        sc.background.contents = UIColor.black; bx = 0; bz = 0
        rig.position = SCNVector3(0, 1.6, 0)
    }
    func startDialogue() {
        cover.backgroundColor = .black; cover.alpha = 1
        bgm?.stop(); bgm = nil
        sv.isHidden = true; photo.isHidden = false; photo.layer.contents = nil
        if let u = Bundle.main.url(forResource: "statues", withExtension: "mp4") {
            let p = AVPlayer(url: u); p.volume = min(1, vol * 1.4); statuesPlayer = p
            let pl = AVPlayerLayer(player: p); pl.frame = photo.bounds; pl.videoGravity = .resizeAspectFill
            photo.layer.addSublayer(pl)
            NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: p.currentItem, queue: .main) { [weak self] _ in self?.startEnding() }
            p.play()
        } else { after(30) { self.startEnding() } }
        UIView.animate(withDuration: 1.5) { self.cover.alpha = 0 }
        let lines: [(Double, String, Double)] = [(1.8, "d1", 2.4), (4.8, "d2", 2.4), (7.8, "d3", 2), (10.4, "d4", 4.2), (15, "d5", 3.4), (18.8, "d6", 2.6), (21.6, "d7", 2.4)]
        for (t, k, d) in lines { after(t) { self.showSub(T2(k), d) } }
    }
    // the video ends: only the second song (no video) and long credits rolling up
    func startEnding() {
        if xf["end"] != nil { return }
        xf["end"] = 1
        statuesPlayer?.pause(); statuesPlayer = nil
        photo.layer.sublayers?.forEach { if $0 is AVPlayerLayer { $0.removeFromSuperlayer() } }
        photo.isHidden = true; sub.alpha = 0
        bgm?.stop()
        cover.backgroundColor = .black; cover.alpha = 0; cover.clipsToBounds = true
        UIView.animate(withDuration: 1.5) { self.cover.alpha = 1 }
        var dur = 40.0
        if let u = Bundle.main.url(forResource: "song2", withExtension: "m4a"), let p = try? AVAudioPlayer(contentsOf: u) {
            p.volume = min(1, vol * 1.4); bgm = p; p.play(); dur = max(p.duration, 30)
        }
        let lbl = UILabel(); lbl.numberOfLines = 0; lbl.textAlignment = .center; lbl.textColor = .white
        lbl.font = UIFont(name: "Courier-Bold", size: 17) ?? .boldSystemFont(ofSize: 17); lbl.text = T2("credits")
        let wd = cover.bounds.width - 40, sz = lbl.sizeThatFits(CGSize(width: wd, height: .greatestFiniteMagnitude))
        lbl.frame = CGRect(x: 20, y: cover.bounds.height, width: wd, height: sz.height); cover.addSubview(lbl)
        UIView.animate(withDuration: dur, delay: 1, options: [.curveLinear]) { lbl.frame.origin.y = -sz.height }
        after(dur + 3) { self.quit() }
    }
}
