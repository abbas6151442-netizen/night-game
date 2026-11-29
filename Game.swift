import UIKit
import SceneKit
import AVFoundation

/// Drop-in sequence controller for THE DREAM.
/// Add the files in Assets/ to the app target and call updatePlayerPosition()
/// from the game's existing per-frame update loop.
@MainActor
final class DreamSequenceController {

    enum Language {
        case english
        case arabic
    }

    private enum Phase {
        case forest
        case treeAttack
        case temple
        case ending
    }

    private weak var sceneView: SCNView?
    private let playerNode: SCNNode
    private let cameraNode: SCNNode?
    private let language: Language
    private let environmentRoot = SCNNode()
    private var phase: Phase = .forest
    private var didTriggerTree = false
    private var didSpeakToStatue = false
    private var didStartEnding = false
    private var treeNode: SCNNode?
    private var statueNode: SCNNode?
    private var hiddenDoorNode: SCNNode?
    private var monsterNode: SCNNode?
    private var overlay: UIView?
    private var messageLabel: UILabel?
    private var musicPlayer: AVAudioPlayer?

    // Coordinates are relative to the player's existing SceneKit world.
    private let treePosition = SCNVector3(0, 0, -5)
    private let statuePosition = SCNVector3(0, 0, -5)
    private let doorPosition = SCNVector3(0, 0, -7.4)

    init(sceneView: SCNView,
         playerNode: SCNNode,
         cameraNode: SCNNode? = nil,
         language: Language = .english) {
        self.sceneView = sceneView
        self.playerNode = playerNode
        self.cameraNode = cameraNode
        self.language = language

        if sceneView.scene == nil {
            sceneView.scene = SCNScene()
        }
        sceneView.scene?.rootNode.addChildNode(environmentRoot)
        buildForest()
    }

    /// Call this from renderer(_:updateAtTime:) or the existing game update loop.
    func updatePlayerPosition() {
        guard let sceneView else { return }
        let playerPosition = playerNode.presentation.worldPosition

        switch phase {
        case .forest:
            if !didTriggerTree && distance(playerPosition, treePosition) < 2.0 {
                triggerTreeEncounter()
            }
        case .temple:
            if !didSpeakToStatue,
               let statueNode,
               distance(playerPosition, statueNode.presentation.worldPosition) < 2.2 {
                speakToStatue()
            }

            if didSpeakToStatue,
               let hiddenDoorNode,
               distance(playerPosition, hiddenDoorNode.presentation.worldPosition) < 1.8 {
                beginEnding()
            }
        case .treeAttack, .ending:
            break
        }
        _ = sceneView
    }

    // MARK: - Forest

    private func buildForest() {
        guard let scene = sceneView?.scene else { return }
        environmentRoot.childNodes.forEach { $0.removeFromParentNode() }

        scene.background.contents = UIColor(red: 0.70, green: 0.61, blue: 0.82, alpha: 1)
        scene.lightingEnvironment.intensity = 0.72

        let ambient = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.color = UIColor(red: 0.48, green: 0.47, blue: 0.58, alpha: 1)
        ambientLight.intensity = 360
        ambient.light = ambientLight
        environmentRoot.addChildNode(ambient)

        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.light?.intensity = 520
        sun.eulerAngles = SCNVector3(-0.85, 0.35, 0)
        environmentRoot.addChildNode(sun)

        let ground = makeTerrain()
        environmentRoot.addChildNode(ground)

        // Dense pine tree line around the rim of the valley, with the central tree left alone.
        for i in 0..<34 {
            let t = Float(i) / 34.0 * Float.pi * 2
            let radiusX: Float = 10.5 + Float((i * 7) % 5) * 0.45
            let radiusZ: Float = 15.0 + Float((i * 3) % 4) * 0.55
            let x = cos(t) * radiusX
            let z = -13.5 + sin(t) * radiusZ
            addBillboard("pine", width: 2.0 + Float(i % 3) * 0.25,
                         height: 4.2 + Float(i % 4) * 0.35,
                         position: SCNVector3(x, 1.9, z),
                         to: environmentRoot)
        }

        let loneTree = makeBillboard("tree", width: 2.0, height: 3.0)
        loneTree.position = treePosition
        loneTree.name = "approachTree"
        environmentRoot.addChildNode(loneTree)
        treeNode = loneTree

        // Low atmospheric haze, not a bright circular effect.
        let fog = SCNNode()
        let fogPlane = SCNPlane(width: 24, height: 7)
        let fogMaterial = SCNMaterial()
        fogMaterial.diffuse.contents = UIColor(white: 0.72, alpha: 0.055)
        fogMaterial.isDoubleSided = true
        fogMaterial.lightingModel = .constant
        fogPlane.materials = [fogMaterial]
        fog.geometry = fogPlane
        fog.position = SCNVector3(0, 1.0, -12)
        fog.constraints = [SCNBillboardConstraint()]
        environmentRoot.addChildNode(fog)
    }

    private func makeTerrain() -> SCNNode {
        let columns = 41
        let rows = 51
        var vertices: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var indices: [UInt32] = []

        for row in 0..<rows {
            let z = Float(row) / Float(rows - 1) * 27.0 - 25.0
            for col in 0..<columns {
                let x = Float(col) / Float(columns - 1) * 28.0 - 14.0
                let side = max(0, abs(x) - 7.0)
                let back = max(0, (-z - 17.0)) * 0.12
                let ripple = sin(x * 0.55 + z * 0.21) * 0.09
                    + cos(z * 0.48 - x * 0.17) * 0.07
                let y = side * 0.48 + back + ripple
                vertices.append(SCNVector3(x, y - 0.35, z))
                uvs.append(CGPoint(x: CGFloat(x / 4.0), y: CGFloat(z / 4.0)))
            }
        }

        for row in 0..<(rows - 1) {
            for col in 0..<(columns - 1) {
                let a = UInt32(row * columns + col)
                let b = a + 1
                let c = a + UInt32(columns)
                let d = c + 1
                indices.append(contentsOf: [a, c, b, b, c, d])
            }
        }

        let vertexSource = SCNGeometrySource(vertices: vertices)
        let uvSource = SCNGeometrySource(textureCoordinates: uvs)
        let data = indices.withUnsafeBufferPointer { Data(buffer: $0) }
        let element = SCNGeometryElement(data: data,
                                         primitiveType: .triangles,
                                         primitiveCount: indices.count / 3,
                                         bytesPerIndex: MemoryLayout<UInt32>.size)
        let geometry = SCNGeometry(sources: [vertexSource, uvSource], elements: [element])
        let material = SCNMaterial()
        material.diffuse.contents = UIImage(named: "moss")
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        material.lightingModel = .lambert
        geometry.materials = [material]
        let node = SCNNode(geometry: geometry)
        node.name = "valleyGround"
        return node
    }

    // MARK: - Tree encounter and attack

    private func triggerTreeEncounter() {
        guard !didTriggerTree, let treeNode else { return }
        didTriggerTree = true
        phase = .treeAttack

        playSound("creak")
        treeNode.runAction(.sequence([
            .group([
                .moveBy(x: 0, y: -2.8, z: 0, duration: 1.25),
                .rotateBy(x: 0.12, y: 0, z: 0.08, duration: 1.25)
            ]),
            .removeFromParentNode()
        ]))

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) { [weak self] in
            guard let self else { return }
            self.showMonster()
        }
    }

    private func showMonster() {
        guard phase == .treeAttack else { return }
        playSound("chase")

        let monster = makeBillboard("bigm", width: 2.8, height: 5.4)
        monster.position = SCNVector3(0, 1.7, -3.6)
        monster.constraints = [SCNBillboardConstraint()]
        environmentRoot.addChildNode(monster)
        monsterNode = monster
        monster.opacity = 0
        monster.runAction(.group([
            .fadeIn(duration: 0.22),
            .moveBy(x: 0, y: 0, z: 2.25, duration: 0.82),
            .scale(to: 1.28, duration: 0.82)
        ]))

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            self?.performBiteAndDrop()
        }
    }

    private func performBiteAndDrop() {
        guard phase == .treeAttack else { return }
        playSound("thud")
        let black = makeOverlay(color: .black)
        black.alpha = 0
        UIView.animate(withDuration: 2.2, delay: 0,
                       options: [.curveEaseInOut]) {
            black.alpha = 1
        } completion: { [weak self] _ in
            guard let self else { return }
            self.monsterNode?.removeFromParentNode()
            self.environmentRoot.childNodes.forEach { $0.removeFromParentNode() }
            self.phase = .temple
            self.buildTemple()
            self.playerNode.position = SCNVector3(0, 0, 0)
            UIView.animate(withDuration: 1.8, delay: 0.25,
                           options: [.curveEaseInOut]) {
                black.alpha = 0
            } completion: { _ in
                black.removeFromSuperview()
                self.overlay = nil
            }
        }
    }

    // MARK: - Temple and hidden door

    private func buildTemple() {
        guard let scene = sceneView?.scene else { return }
        environmentRoot.childNodes.forEach { $0.removeFromParentNode() }
        scene.background.contents = UIColor.black

        let roomWidth: CGFloat = 12
        let roomHeight: CGFloat = 5
        let roomDepth: CGFloat = 18

        addTexturedBox(size: SCNVector3(roomWidth, 0.35, roomDepth),
                       image: "brick",
                       position: SCNVector3(0, -0.25, -7),
                       name: "templeFloor")

        addTexturedBox(size: SCNVector3(roomWidth, roomHeight, 0.35),
                       image: "wall",
                       position: SCNVector3(0, 2.25, -16),
                       name: "backWall")
        addTexturedBox(size: SCNVector3(0.35, roomHeight, roomDepth),
                       image: "wall",
                       position: SCNVector3(-6, 2.25, -7),
                       name: "leftWall")
        addTexturedBox(size: SCNVector3(0.35, roomHeight, roomDepth),
                       image: "wall",
                       position: SCNVector3(6, 2.25, -7),
                       name: "rightWall")
        addTexturedBox(size: SCNVector3(roomWidth, 0.35, roomDepth),
                       image: "wall",
                       position: SCNVector3(0, 4.85, -7),
                       name: "templeCeiling")

        let statue = makeBillboard("entity", width: 1.55, height: 2.9)
        statue.position = statuePosition
        statue.name = "silentStatue"
        environmentRoot.addChildNode(statue)
        statueNode = statue

        // Door is deliberately almost invisible until the statue dialogue completes.
        let door = SCNNode(geometry: SCNBox(width: 1.7, height: 3.2,
                                            length: 0.16, chamferRadius: 0))
        let doorMaterial = SCNMaterial()
        doorMaterial.diffuse.contents = UIColor(white: 0.025, alpha: 1)
        doorMaterial.emission.contents = UIColor(white: 0.02, alpha: 1)
        door.geometry?.materials = [doorMaterial]
        door.position = doorPosition
        door.opacity = 0.06
        door.name = "hiddenLightDoor"
        environmentRoot.addChildNode(door)
        hiddenDoorNode = door
        let doorLight = SCNNode()
        let glowLight = SCNLight()
        glowLight.type = .omni
        glowLight.color = UIColor(red: 1.0, green: 0.82, blue: 0.58, alpha: 1)
        glowLight.intensity = 0
        glowLight.attenuationStartDistance = 0
        glowLight.attenuationEndDistance = 9
        doorLight.light = glowLight
        doorLight.position = SCNVector3(0, 1.5, -7.0)
        doorLight.name = "hiddenDoorGlow"
        environmentRoot.addChildNode(doorLight)
    }

    private func speakToStatue() {
        didSpeakToStatue = true
        showMessage(language == .arabic ? "لا تخاف" : "Do not be afraid",
                    duration: 2.5)
        playSound("nostalgia")

        guard let hiddenDoorNode else { return }
        let glow = SCNAction.customAction(duration: 1.7) { node, elapsed in
            let amount = CGFloat(elapsed / 1.7)
            node.opacity = 0.12 + amount * 0.88
            node.geometry?.firstMaterial?.emission.contents =
                UIColor(red: 0.95, green: 0.88, blue: 0.68, alpha: amount)
        }
        hiddenDoorNode.runAction(glow)
        if let doorLight = environmentRoot.childNode(withName: "hiddenDoorGlow", recursively: true) {
            doorLight.runAction(.customAction(duration: 1.7) { node, elapsed in
                node.light?.intensity = CGFloat(elapsed / 1.7) * 950
            })
        }
    }

    // MARK: - Ending

    private func beginEnding() {
        guard !didStartEnding else { return }
        didStartEnding = true
        phase = .ending
        playSound("glitch")

        let lines: [String]
        if language == .arabic {
            lines = [
                "من أنتم؟",
                "نحن مثلك",
                "كيف؟",
                "لقد مرضنا نفس مرضك، ولكن ما اكتشفناه كان سحراً يحوّلك إلى تمثال من دون إحساس",
                "حاولنا مساعدة أشخاص مثلك، ولكن هناك شيئاً يمنعنا"
            ]
        } else {
            lines = [
                "Who are you?",
                "We are like you",
                "How?",
                "We suffered from the same illness, but what we discovered was a magic that turns you into a statue without feeling",
                "We tried to help people like you, but something is stopping us"
            ]
        }

        showDialogue(lines, index: 0)
    }

    private func showDialogue(_ lines: [String], index: Int) {
        guard index < lines.count else {
            startCredits()
            return
        }
        showMessage(lines[index], duration: 2.8)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.showDialogue(lines, index: index + 1)
        }
    }

    private func startCredits() {
        guard let sceneView else { return }
        let black = makeOverlay(color: .black)
        black.alpha = 1

        let musicURL = Bundle.main.url(forResource: "ending_music", withExtension: "m4a")
        if let musicURL {
            do {
                musicPlayer = try AVAudioPlayer(contentsOf: musicURL)
                musicPlayer?.numberOfLoops = 0
                musicPlayer?.volume = 0.9
                musicPlayer?.prepareToPlay()
                musicPlayer?.play()
            } catch {
                print("THE DREAM: Could not play ending_music.m4a: \(error)")
            }
        }

        let credits = UILabel()
        credits.numberOfLines = 0
        credits.textAlignment = .center
        credits.textColor = .white
        credits.font = UIFont.monospacedSystemFont(ofSize: 22, weight: .medium)
        credits.text = language == .arabic
            ? """
              النهاية

              THE END

              البرمجة
              أمير

              تطوير اللعبة
              أمير

              المونتاج
              أمير

              الصور والتصميم
              أمير

              تم تطوير هذه اللعبة باستخدام GitHub

              تمت البرمجة والتطوير بواسطة جهاز iPhone 11

              الحساب الرسمي
              @amlxt

              شكراً لكل من وصل إلى النهاية

              هذه كانت رحلتي داخل الحلم
              """
            : """
              THE END

              PROGRAMMER
              AMIR

              GAME DEVELOPMENT
              AMIR

              VIDEO EDITING
              AMIR

              IMAGES & VISUAL DESIGN
              AMIR

              DEVELOPED USING GITHUB

              CODED AND BUILT ON AN IPHONE 11

              OFFICIAL TIKTOK
              @amlxt

              THANK YOU FOR PLAYING

              THIS WAS MY DREAM
              """
        credits.frame = CGRect(x: 24, y: sceneView.bounds.height,
                               width: sceneView.bounds.width - 48,
                               height: max(720, sceneView.bounds.height * 1.8))
        black.addSubview(credits)

        UIView.animate(withDuration: 25,
                       delay: 0.2,
                       options: [.curveLinear]) {
            credits.frame.origin.y = -credits.frame.height
        }
    }

    // MARK: - Scene and UI helpers

    private func addBillboard(_ name: String, width: Float, height: Float,
                              position: SCNVector3, to parent: SCNNode) {
        let node = makeBillboard(name, width: width, height: height)
        node.position = position
        node.constraints = [SCNBillboardConstraint()]
        parent.addChildNode(node)
    }

    private func makeBillboard(_ name: String, width: Float, height: Float) -> SCNNode {
        let plane = SCNPlane(width: CGFloat(width), height: CGFloat(height))
        let material = SCNMaterial()
        material.diffuse.contents = UIImage(named: name)
        material.transparent.contents = UIImage(named: name)
        material.isDoubleSided = true
        material.lightingModel = .constant
        plane.materials = [material]
        return SCNNode(geometry: plane)
    }

    private func addTexturedBox(size: SCNVector3, image: String,
                                position: SCNVector3, name: String) {
        let box = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y),
                         length: CGFloat(size.z), chamferRadius: 0)
        let material = SCNMaterial()
        material.diffuse.contents = UIImage(named: image)
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        material.lightingModel = .lambert
        box.materials = [material]
        let node = SCNNode(geometry: box)
        node.position = position
        node.name = name
        environmentRoot.addChildNode(node)
    }

    @discardableResult
    private func makeOverlay(color: UIColor) -> UIView {
        guard let sceneView else { return UIView() }
        let view = UIView(frame: sceneView.bounds)
        view.backgroundColor = color
        view.isUserInteractionEnabled = false
        sceneView.addSubview(view)
        overlay = view
        return view
    }

    private func showMessage(_ message: String, duration: TimeInterval) {
        guard let sceneView else { return }
        let label = messageLabel ?? UILabel()
        messageLabel = label
        label.removeFromSuperview()
        label.frame = CGRect(x: 24, y: sceneView.bounds.height * 0.68,
                             width: sceneView.bounds.width - 48, height: 100)
        label.text = message
        label.textAlignment = .center
        label.textColor = .white
        label.font = UIFont.systemFont(ofSize: 25, weight: .semibold)
        label.numberOfLines = 0
        label.shadowColor = .black
        label.shadowOffset = CGSize(width: 1.5, height: 1.5)
        sceneView.addSubview(label)
        label.alpha = 0
        UIView.animate(withDuration: 0.35, animations: { label.alpha = 1 }) { _ in
            UIView.animate(withDuration: 0.5, delay: duration,
                           options: [.curveEaseIn], animations: {
                label.alpha = 0
            }, completion: { _ in label.removeFromSuperview() })
        }
    }

    private func playSound(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
            print("THE DREAM: Missing sound \(name).wav")
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()
            // AVAudioPlayer is retained by the audio session for short one-shot effects.
            SoundKeeper.shared.players.append(player)
            SoundKeeper.shared.players.removeAll { !$0.isPlaying }
        } catch {
            print("THE DREAM: Could not play \(name).wav: \(error)")
        }
    }

    private func distance(_ a: SCNVector3, _ b: SCNVector3) -> Float {
        let dx = a.x - b.x
        let dy = a.y - b.y
        let dz = a.z - b.z
        return sqrt(dx * dx + dy * dy + dz * dz)
    }
}

private final class SoundKeeper {
    static let shared = SoundKeeper()
    var players: [AVAudioPlayer] = []
}
