import UIKit
import SceneKit
import AVFoundation

var roomTick: AVAudioPlayer?
var skipBtn: UIButton?

// old, slightly ruined bedroom, extra sounds, extra dialogue lines and the skip button
extension GameView {
    func decor(_ P: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ rx: Float, _ ry: Float, _ rz: Float) {
        let n = SCNNode(geometry: SCNPlane(width: w, height: h))
        let m = SCNMaterial(); m.lightingModel = .lambert; m.isDoubleSided = true; m.diffuse.contents = img(name, "png")
        m.diffuse.magnificationFilter = .linear
        n.geometry?.firstMaterial = m; n.position = SCNVector3(x, y, z); n.eulerAngles = SCNVector3(rx, ry, rz); P.addChildNode(n)
    }
    func framed(_ P: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ rx: Float, _ ry: Float, _ rz: Float) {
        let g = SCNNode(); g.position = SCNVector3(x, y, z); g.eulerAngles = SCNVector3(rx, ry, rz); P.addChildNode(g)
        let f = SCNNode(geometry: SCNBox(width: w + 0.07, height: h + 0.07, length: 0.03, chamferRadius: 0)); f.geometry?.firstMaterial = col(0.22, 0.14, 0.09); g.addChildNode(f)
        decor(g, name, w, h, 0, 0, 0.018, 0, 0, 0)
    }

    func decorRoom() {
        guard let R = sv.scene?.rootNode else { return }
        let pi = Float.pi
        // peeling wallpaper, stains and cracks
        decor(R, "peel", 1.6, 1.3, -1.2, 1.9, -2.985, 0, 0, 0)
        decor(R, "peel", 1.1, 1.5, 0.2, 1.2, -2.985, 0, 0, 0.1)
        decor(R, "stain", 1.4, 1.4, 1.0, 2.3, -2.984, 0, 0, 0)
        decor(R, "crack", 1.0, 2.0, -0.3, 1.5, -2.983, 0, 0, 0)
        decor(R, "peel", 1.8, 1.4, -2.985, 1.7, -0.5, 0, pi / 2, 0)
        decor(R, "stain", 1.6, 1.6, -2.984, 2.2, 1.5, 0, pi / 2, 0)
        decor(R, "crack", 1.0, 1.8, -2.983, 1.2, 0.8, 0, pi / 2, 0.1)
        decor(R, "peel", 1.5, 1.2, 2.985, 1.9, -1.8, 0, -pi / 2, 0)
        decor(R, "stain", 1.4, 1.4, 2.984, 2.2, 1.8, 0, -pi / 2, 0)
        decor(R, "stain", 2.2, 2.2, 0.8, 2.985, -1.2, pi / 2, 0, 0)
        decor(R, "stain", 2.0, 2.0, -1.5, 0.014, 0.8, -pi / 2, 0, 0.3)
        decor(R, "crack", 2.0, 2.0, 0.6, 0.015, 1.4, -pi / 2, 0, 1.0)
        decor(R, "web", 1.0, 1.0, -2.5, 2.5, -2.98, 0, 0, 0)
        decor(R, "web", 1.0, 1.0, 2.5, 2.5, -2.98, 0, pi, 0)
        decor(R, "web", 0.9, 0.9, -2.55, 2.55, 2.98, 0, pi, 0)
        // pictures on the bed
        framed(R, "photo1", 0.28, 0.36, -2.55, 1.55, -2.965, 0, 0, 0.08)
        framed(R, "photo3", 0.34, 0.26, -1.85, 1.68, -2.965, 0, 0, -0.1)
        decor(R, "photo2", 0.3, 0.4, -2.0, 0.672, -1.1, -pi / 2, 0, 0.5)
        decor(R, "page", 0.3, 0.4, -2.45, 0.673, -1.55, -pi / 2, 0, -0.4)
        // pictures and notes on the wardrobe door
        decor(R, "crack", 1.1, 2.1, 2.3, 1.1, -2.34, 0, 0, 0)
        let notes: [(String, Float, Float, Float)] = [("photo1", 1.95, 1.65, 0.05), ("photo4", 2.45, 1.4, -0.12), ("photo2", 2.1, 1.0, 0.1), ("photo3", 2.6, 1.85, -0.06), ("page", 2.5, 0.8, 0.15)]
        for (nm, x, y, r) in notes { decor(R, nm, 0.26, 0.34, x, y, -2.335, 0, 0, r) }
        // pictures and papers on the desk
        framed(R, "photo4", 0.2, 0.26, 1.85, 0.93, -0.55, -0.12, 0.2, 0.05)
        decor(R, "page", 0.3, 0.4, 2.4, 0.78, -0.45, -pi / 2, 0, 0.5)
        decor(R, "photo2", 0.22, 0.3, 2.1, 0.781, -0.62, -pi / 2, 0, -0.3)
        // a fallen picture on the floor
        framed(R, "photo1", 0.3, 0.4, 0.6, 0.03, -1.4, -pi / 2, 0, 0.6)
        // sickly dim light and a flickering lamp
        R.enumerateChildNodes { n, _ in
            if let l = n.light {
                if l.type == .ambient { l.intensity = 190; l.color = UIColor(red: 0.62, green: 0.6, blue: 0.5, alpha: 1) }
                else if l.type == .omni && n.position.x < 0 {
                    l.color = UIColor(red: 1, green: 0.72, blue: 0.4, alpha: 1)
                    n.runAction(.repeatForever(.sequence([.wait(duration: 0.3, withRange: 0.4), .run { nd in nd.light?.intensity = CGFloat.random(in: 350...760) }])))
                }
            }
        }
        // floating dust
        let ps = SCNParticleSystem(); ps.birthRate = 10; ps.particleLifeSpan = 8; ps.particleSize = 0.012
        ps.particleVelocity = 0.05; ps.particleVelocityVariation = 0.04; ps.emitterShape = SCNBox(width: 5.5, height: 2.6, length: 5.5, chamferRadius: 0)
        ps.birthLocation = .volume; ps.particleColor = UIColor(white: 1, alpha: 0.35); ps.isAffectedByGravity = false
        let pn = SCNNode(); pn.position = SCNVector3(0, 1.4, 0); pn.addParticleSystem(ps); R.addChildNode(pn)
    }

    @objc func skipScene() { if state == 3 && introT < endT { introT = endT } }
    func setupSkip(_ on: Bool) {
        if skipBtn?.superview !== self {
            let b = UIButton(type: .system); b.setTitle("⏭", for: .normal); b.setTitleColor(UIColor(white: 1, alpha: 0.6), for: .normal)
            b.titleLabel?.font = UIFont.systemFont(ofSize: 24); b.addTarget(self, action: #selector(skipScene), for: .touchUpInside)
            addSubview(b); skipBtn = b
        }
        skipBtn?.frame = CGRect(x: bounds.width - 56, y: 8, width: 44, height: 44); skipBtn?.isHidden = !on
    }

    func lineAt(_ t: Double, _ k: String, _ d: Double) { after(t) { self.showSub(T2(k), d) } }
    func roomEvents(_ n: Int, _ names: [String]) {
        after(Double.random(in: 5...11)) {
            guard self.night == n else { return }
            _ = Snd.play(names.randomElement() ?? "creak", Float.random(in: 0.3...0.6))
            self.roomEvents(n, names)
        }
    }
    func stageSong(_ name: String, _ v: Float) { after(0.05) { self.bgm?.stop(); self.bgm = Snd.play(name, v, loop: true) } }

    // called for every stage: decorations, ambience, extra dialogue lines
    func stageExtras() {
        let home = night == 0 || night == 3 || night == 5
        if home { decorRoom(); roomTick = Snd.play("tick", 0.22, loop: true); roomEvents(night, ["creak", "knock", "drip"]) } else { roomTick?.stop() }
        setupSkip(home || night == 6)
        switch night {
        case 0: lineAt(2.2, "x0", 2.6); lineAt(20.4, "x1", 2.6)
        case 5: lineAt(0.8, "x2", 2.6)
        case 3: lineAt(11.6, "x3", 2.4); lineAt(14, "x4", 1.8)
        case 6: lineAt(2, "x5", 3); lineAt(9, "x6", 3)
        case 1: roomEvents(1, ["chime"])
        case 7: lineAt(1.6, "f1", 3.2); stageSong("forest", 0.7)
        case 8: lineAt(1.5, "g1", 2.4); stageSong("field", 0.6)
        case 9: lineAt(1.8, "c1", 3); stageSong("corridor", 0.7)
        default: break
        }
    }
}
