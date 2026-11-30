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

// everything from the second part of the game (stage 7 and up) lives here
extension GameView {
    func buildExtra(_ sc: SCNScene) {
        switch night {
        case 7: build7(sc)
        case 8: build8(sc); spawnBig()
        default: break
        }
    }
    func extraEntry(_ quick: Bool) {
        if quick { cover.alpha = 0; state = 1 } else {
            UIView.animate(withDuration: 1) { self.cover.alpha = 0 }
            after(1) { self.state = 1 }
        }
    }
    func clampZ(_ o: Float, _ raw: Float) -> Float { night == 7 ? min(o, raw) : raw }
    func stageTick(_ nz: Float, _ dt: Float) {
        if night == 7 && nz < -37.5 { pull() }
        if night == 8 {
            if let m = monster { leadBig(m, dt) }
            if nz < -41 && state == 1 { arrive() }
        }
    }

    // the look changes from stage to stage
    func applyProfile() {
        var tOp: Float = 0.45, scn: Float = 1, fr: CGFloat = 0.6, bl: CGFloat = 0.45, sat: CGFloat = 1.35, gr: CGFloat = 0.25, vg: CGFloat = 0.5, rw: CGFloat = 420
        switch night {
        case 7: tOp = 0; scn = 0; fr = 0; bl = 0.1; sat = 1.05; gr = 0.1; vg = 0.2; rw = 520
        case 8: tOp = 0; scn = 0; fr = 0; bl = 0.12; sat = 1.2; gr = 0.15; vg = 0.15; rw = 440
        default: break
        }
        let k: CGFloat = fxOn ? 1 : 0
        tint.opacity = tOp; scan.opacity = scn
        if let c = cam.camera {
            c.saturation = 1 + (sat - 1) * k; c.grainIntensity = gr * k; c.colorFringeStrength = fr * k
            c.vignettingIntensity = vg * k; c.bloomIntensity = bl * k
        }
        renderW = rw; setNeedsLayout()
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
        func flat(_ name: String, _ h: CGFloat, _ x: Float, _ z: Float) {
            let im = img(name, "png"), w = h * (im?.size.width ?? 1) / (im?.size.height ?? 1)
            let n = SCNNode(geometry: SCNPlane(width: w, height: h)); n.geometry?.firstMaterial = mat(.white, lit: false)
            if let i = im { n.geometry?.firstMaterial?.diffuse.contents = i }
            n.position = SCNVector3(x, hgt(x, z) + Float(h) / 2 - 0.2, z)
            let bc = SCNBillboardConstraint(); bc.freeAxes = .Y; n.constraints = [bc]; R.addChildNode(n)
        }
        for _ in 0..<90 { let sg: Float = rnd() < 0.5 ? -1 : 1; flat("pine2", CGFloat(9 + rnd() * 5), sg * (6 + rnd() * 62), -6 - rnd() * 100) }
        for _ in 0..<40 { flat("pine2", CGFloat(10 + rnd() * 5), -60 + rnd() * 120, -80 - rnd() * 40) }
        flat("lone", 6.5, 0, -40)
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

    // the big thin monster starts far behind you and runs after you
    func spawnBig() {
        let h: CGFloat = 9, im = img("bigm", "png"), w = h * (im?.size.width ?? 1) / (im?.size.height ?? 2)
        let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = im ?? UIColor.brown
        let n = SCNNode(geometry: SCNPlane(width: w, height: h)); n.geometry?.firstMaterial = m
        n.position = SCNVector3(0, 4.5, 38)
        let bc = SCNBillboardConstraint(); bc.freeAxes = .Y; n.constraints = [bc]
        sv.scene?.rootNode.addChildNode(n); monster = n; mdir = 1
        chase = Snd.play("chase", 0, loop: true)
    }
    func leadBig(_ m: SCNNode, _ dt: Float) {
        ft += dt; cf = min(1, cf + dt * 0.25)
        let p = rig.position
        let z = m.position.z - 4.6 * dt
        m.position = SCNVector3(p.x * 0.3, 4.5 + abs(sin(ft * 8)) * 0.25, z)
        let gap = z - p.z
        near = max(0, min(1, 1 - gap / 30))
        chase?.volume = vol * cf * near
        if gap < 3 { caught() }
    }

    // at the lone tree the white figure steps out and pulls him inside, to the second place
    func pull() {
        state = 2; jv = .zero; _ = Snd.play("sting", 0.8)
        let h: CGFloat = 1.9, w = h * tex[0].size.width / tex[0].size.height
        let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = tex[0]
        let n = SCNNode(geometry: SCNPlane(width: w, height: h)); n.geometry?.firstMaterial = m
        n.position = SCNVector3(0.9, 0.95, -38.8)
        let bc = SCNBillboardConstraint(); bc.freeAxes = .Y; n.constraints = [bc]
        sv.scene?.rootNode.addChildNode(n)
        after(0.9) { self.rig.runAction(.move(to: SCNVector3(0.2, 1.4, -39.5), duration: 1.3)) }
        after(1.7) { UIView.animate(withDuration: 0.7) { self.cover.alpha = 1 } }
        after(2.8) { self.night = 8; self.begin() }
    }
    // reaching the hut: the third picture with a calm sound, then the end card
    func arrive() {
        state = 2; chase?.stop(); jv = .zero; near = 0
        UIView.animate(withDuration: 1) { self.cover.alpha = 1 }
        after(1.2) {
            self.pic.image = img("beak", "jpg"); self.pic.frame = self.cover.frame; self.pic.alpha = 0
            UIView.animate(withDuration: 1.5) { self.pic.alpha = 1 }
            self.bgm?.stop(); self.bgm = Snd.play("calm", 0.8, loop: true)
        }
        after(10) { self.finish() }
    }
    func finish() {
        UIView.animate(withDuration: 1) { self.pic.alpha = 0 }
        after(1.2) { self.label.textColor = .white; self.card(T("end")) }
        after(5) { self.quit() }
    }
}
