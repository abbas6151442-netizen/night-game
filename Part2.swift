import UIKit
import SceneKit
import AVFoundation

// ground made from a height function: gentle slopes instead of round blobs
func terrain(_ w: Float, _ l: Float, _ nx: Int, _ nz: Int, _ uv: Float, _ f: (Float, Float) -> Float) -> SCNGeometry {
    var v = [SCNVector3](), n = [SCNVector3](), t = [CGPoint](), idx = [Int32]()
    for j in 0...nz {
        for i in 0...nx {
            let x = -w / 2 + w * Float(i) / Float(nx), z = 10 - l * Float(j) / Float(nz)
            let dx = f(x + 0.5, z) - f(x - 0.5, z), dz = f(x, z + 0.5) - f(x, z - 0.5)
            let k = 1 / sqrt(dx * dx + 1 + dz * dz)
            v.append(SCNVector3(x, f(x, z), z)); n.append(SCNVector3(-dx * k, k, -dz * k))
            t.append(CGPoint(x: CGFloat(Float(i) / Float(nx) * uv), y: CGFloat(Float(j) / Float(nz) * uv)))
        }
    }
    for j in 0..<nz {
        for i in 0..<nx {
            let a = Int32(j * (nx + 1) + i), c = a + Int32(nx + 1)
            idx += [a, c, a + 1, a + 1, c, c + 1]
        }
    }
    return SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(normals: n), SCNGeometrySource(textureCoordinates: t)],
                       elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
}

// stages 7 and up: 7 forest, 8 field with the big monster, 9 corridor (Part3), 10 dialogue and credits (Part3)
extension GameView {
    func buildExtra(_ sc: SCNScene) {
        xn = [:]; xf = [:]
        switch night {
        case 7: build7(sc)
        case 8: build8(sc); spawnBig()
        case 9: build9(sc)
        case 10: build10(sc)
        default: break
        }
    }
    func extraEntry(_ quick: Bool) {
        if night == 10 { startDialogue(); return }
        if quick { cover.alpha = 0; state = 1 } else {
            UIView.animate(withDuration: 1) { self.cover.alpha = 0 }
            after(1) { self.state = 1 }
        }
    }
    func clampZ(_ o: Float, _ raw: Float) -> Float { night == 7 ? min(o, raw) : raw }
    func stageTick(_ nz: Float, _ dt: Float) {
        if night == 7 && nz < -38.3 { pull() }
        if night == 8 {
            if let m = monster { leadBig(m, dt) }
            if nz < -42.2 && state == 1 { arrive() }
        }
        if night == 9 {
            if nz < -50 && xf["spoke"] == nil && state == 1 { statueSpeaks() }
            if nz < -56.8 && xf["open"] != nil && state == 1 { enterLight() }
        }
    }

    // the look changes from stage to stage
    func applyProfile() {
        var tOp: Float = 0.45, scn: Float = 1, fr: CGFloat = 0.6, bl: CGFloat = 0.45, sat: CGFloat = 1.35, gr: CGFloat = 0.25, vg: CGFloat = 0.5, rw: CGFloat = 420
        switch night {
        case 7: tOp = 0; scn = 0; fr = 0; bl = 0.1; sat = 1.05; gr = 0.1; vg = 0.2; rw = 520
        case 8: tOp = 0; scn = 0; fr = 0; bl = 0.12; sat = 1.2; gr = 0.15; vg = 0.15; rw = 440
        case 9: tOp = 0.1; scn = 0.4; fr = 0.4; bl = 0.25; sat = 0.8; gr = 0.3; vg = 0.8; rw = 300
        case 10: tOp = 0; scn = 0; fr = 0; bl = 0.2; sat = 1; gr = 0.1; vg = 0.1; rw = 420
        default: break
        }
        let k: CGFloat = fxOn ? 1 : 0
        tint.opacity = tOp; scan.opacity = scn
        if let c = cam.camera {
            c.saturation = 1 + (sat - 1) * k; c.grainIntensity = gr * k; c.colorFringeStrength = fr * k
            c.vignettingIntensity = vg * k; c.bloomIntensity = bl * k
        }
        ui.layer.borderWidth = night == 9 ? 6 : 0; ui.layer.borderColor = UIColor(red: 0.5, green: 0.04, blue: 0.06, alpha: 1).cgColor
        renderW = rw; setNeedsLayout()
        stageExtras()
    }

    // first place: forest valley with real slopes, his conifers behind, his oak as the one flat tree
    func build7(_ sc: SCNScene) {
        let R = sc.rootNode
        sc.background.contents = UIColor(red: 0.71, green: 0.62, blue: 0.87, alpha: 1); sc.fogEndDistance = 0; bx = 1.2; bz = 60
        func hgt(_ x: Float, _ z: Float) -> Float {
            let s = max(0, abs(x) - 3.5)
            var y = 0.18 * s + 0.0035 * s * s
            y += 1.3 * sin(z * 0.09 + x * 0.05) * min(1, s / 6)
            if z < -75 { y += (-75 - z) * 0.3 }
            return min(y, 16)
        }
        let gm = tmat("moss", "jpg", 1, 1); gm.diffuse.magnificationFilter = .nearest
        let g = SCNNode(geometry: terrain(170, 170, 68, 68, 42, hgt)); g.geometry?.firstMaterial = gm; R.addChildNode(g)
        var sd: UInt32 = 11
        func rnd() -> Float { sd = sd &* 1664525 &+ 1013904223; return Float(sd >> 8) / Float(1 << 24) }
        @discardableResult func flat(_ name: String, _ h: CGFloat, _ x: Float, _ z: Float) -> SCNNode {
            let im = img(name, "png"), w = h * (im?.size.width ?? 1) / (im?.size.height ?? 1)
            let n = SCNNode(geometry: SCNPlane(width: w, height: h)); n.geometry?.firstMaterial = mat(.white, lit: false)
            if let i = im { n.geometry?.firstMaterial?.diffuse.contents = i }
            n.position = SCNVector3(x, hgt(x, z) + Float(h) / 2 - 0.2, z)
            let bc = SCNBillboardConstraint(); bc.freeAxes = .Y; n.constraints = [bc]; R.addChildNode(n)
            return n
        }
        for _ in 0..<90 { let sg: Float = rnd() < 0.5 ? -1 : 1; flat("pine2", CGFloat(9 + rnd() * 5), sg * (6 + rnd() * 62), -6 - rnd() * 100) }
        for _ in 0..<40 { flat("pine2", CGFloat(10 + rnd() * 5), -60 + rnd() * 120, -80 - rnd() * 40) }
        xn["tree"] = flat("lone", 6.5, 0, -40)
        addLight(.ambient, 900, .white, to: R, at: SCNVector3Zero)
        rig.position = SCNVector3(0, 1.6, 0)
    }

    // second place: a bright grass field with a small brick hut far away
    func build8(_ sc: SCNScene) {
        let R = sc.rootNode
        sc.background.contents = UIColor(red: 0.08, green: 0.27, blue: 0.92, alpha: 1); sc.fogEndDistance = 0; bx = 40; bz = 60
        let gm = tmat("grass2", "jpg", 200, 200); gm.diffuse.magnificationFilter = .nearest
        let g = SCNNode(geometry: SCNPlane(width: 400, height: 400)); g.geometry?.firstMaterial = gm
        g.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0); g.position = SCNVector3(0, 0, -40); R.addChildNode(g)
        blk(R, 5, 3, 4, 0, 1.5, -45, tmat("brick", "jpg", 3, 2))
        blk(R, 5.5, 0.25, 4.5, 0, 3.1, -45, col(0.8, 0.7, 0.5))
        blk(R, 1.1, 2.0, 0.1, 0, 1.0, -42.95, tmat("wood", "jpg", 1, 2))
        blk(R, 1.5, 0.2, 0.15, 0, 2.15, -42.9, col(0.85, 0.75, 0.6))
        addLight(.ambient, 900, .white, to: R, at: SCNVector3Zero)
        rig.position = SCNVector3(0, 1.6, 0)
    }

    // the big thin monster starts far behind you and runs after you, with giant footsteps
    func spawnBig() {
        let h: CGFloat = 9, im = img("bigm", "png"), w = h * (im?.size.width ?? 1) / (im?.size.height ?? 2)
        let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = im ?? UIColor.brown
        let n = SCNNode(geometry: SCNPlane(width: w, height: h)); n.geometry?.firstMaterial = m
        n.position = SCNVector3(0, 4.5, 38)
        let bc = SCNBillboardConstraint(); bc.freeAxes = .Y; n.constraints = [bc]
        sv.scene?.rootNode.addChildNode(n); monster = n; mdir = 1
    }
    func leadBig(_ m: SCNNode, _ dt: Float) {
        ft += dt
        let p = rig.position
        let z = m.position.z - 4.6 * dt
        m.position = SCNVector3(p.x * 0.3, 4.5 + abs(sin(ft * 8)) * 0.25, z)
        let gap = z - p.z
        near = max(0, min(1, 1 - gap / 30))
        xf["stp"] = (xf["stp"] ?? 0) - dt
        if (xf["stp"] ?? 0) <= 0 { xf["stp"] = 0.42; _ = Snd.play("giant", min(1, 0.2 + near)); shake = max(shake, 0.02 + near * 0.05) }
        xf["hb"] = (xf["hb"] ?? 0) - dt
        if near > 0.25 && (xf["hb"] ?? 0) <= 0 { xf["hb"] = 1.0 - near * 0.5; _ = Snd.play("heart", min(1, near + 0.2)) }
        if gap < 3 { caught() }
    }

    // at the lone tree: it is pulled inward with its sound, the long-necked creature comes out, it gets dark, it bites and drags him in
    func pull() {
        state = 2; jv = .zero
        _ = Snd.play("treesnd", 1)
        xn["tree"]?.runAction(.scale(to: 0.03, duration: 1.6))
        after(1.8) {
            let h: CGFloat = 1.8, im = img("snake", "png"), w = h * (im?.size.width ?? 1) / (im?.size.height ?? 2)
            let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = im ?? UIColor.red
            let n = SCNNode(geometry: SCNPlane(width: w, height: h)); n.geometry?.firstMaterial = m
            n.position = SCNVector3(0, 0.9, -40); n.scale = SCNVector3(0.2, 0.2, 0.2)
            let bc = SCNBillboardConstraint(); bc.freeAxes = .Y; n.constraints = [bc]
            self.sv.scene?.rootNode.addChildNode(n); self.xn["snake"] = n
            n.runAction(.scale(to: 1, duration: 0.5))
            _ = Snd.play("sting", 1)
            UIView.animate(withDuration: 3) { self.cover.alpha = 0.9 }
        }
        after(3.6) {
            self.xn["snake"]?.runAction(.group([.move(to: SCNVector3(0, 1.0, self.rig.position.z - 0.9), duration: 0.45), .scale(to: 1.3, duration: 0.45)]))
            self.shake = 0.12; _ = Snd.play("thud", 1)
        }
        after(4.2) {
            UIView.animate(withDuration: 0.5) { self.cover.alpha = 1 }
            self.rig.runAction(.move(to: SCNVector3(0, 1.4, -40.5), duration: 0.8))
        }
        after(5.4) { self.night = 8; self.begin() }
    }
    // reaching the hut door: the third picture with a calm sound, then the corridor
    func arrive() {
        state = 2; chase?.stop(); jv = .zero; near = 0
        _ = Snd.play("dooropen", 0.9)
        UIView.animate(withDuration: 1) { self.cover.alpha = 1 }
        after(1.2) {
            self.pic.image = img("beak", "jpg"); self.pic.frame = self.cover.frame; self.pic.alpha = 0
            UIView.animate(withDuration: 1.5) { self.pic.alpha = 1 }
            self.bgm?.stop(); self.bgm = Snd.play("calm", 0.8, loop: true)
        }
        after(8) { self.pic.alpha = 0; self.night = 9; self.begin() }
    }
}
