import SpriteKit
import UIKit

/// One animal in the water. Its place is counted from the top left, like on the screen; the scene turns it over.
@MainActor private final class Swimmer {
    let id: String
    var key: String
    let animal: SeaAnimal
    let body = SKSpriteNode()
    var size = CGSize.zero
    var at = CGPoint.zero
    var speed = CGVector.zero
    var goal = CGPoint.zero
    /// Seconds until it picks another goal by itself.
    var bored: CGFloat = 0
    /// The way it looks (1 right, -1 left), and the same while it turns.
    var way: CGFloat
    var turned: CGFloat
    /// Where its feet are on the sand, from the bottom.
    let feet: CGFloat
    let phase = CGFloat.random(in: 0...6)
    var wag: CGFloat = 0
    var full: CGFloat = 0, gulp: CGFloat = 0, trick: CGFloat = 0
    var dropping = false, leaving = false
    /// A finger carries it.
    var held = false
    weak var flake: Flake?

    init(id: String, key: String, animal: SeaAnimal) {
        self.id = id
        self.key = key
        self.animal = animal
        way = animal.face == 0 ? 1 : animal.face
        turned = way
        feet = animal.move == .sit ? .random(in: 84...106) : .random(in: 98...136)
    }

    func show(_ image: UIImage) {
        let k = animal.size / max(image.size.width, image.size.height, 1)
        size = CGSize(width: image.size.width * k, height: image.size.height * k)
        body.texture = SKTexture(image: image)
        body.size = size
    }

    func covers(_ p: CGPoint) -> Bool {
        abs(p.x - at.x) < size.width * 0.46 && abs(p.y - at.y) < size.height * 0.46
    }

    var mouth: CGPoint {
        CGPoint(x: at.x + (animal.face == 0 ? 0 : way * size.width * 0.4), y: at.y + size.height * animal.mouth)
    }
}

@MainActor private final class Flake {
    let node: SKSpriteNode
    var at: CGPoint
    let fall = CGFloat.random(in: 38...58), phase = CGFloat.random(in: 0...6)
    var life: CGFloat = 26
    var eaten = false
    weak var hunter: Swimmer?
    init(node: SKSpriteNode, at: CGPoint) { self.node = node; self.at = at }
}

/// The tank: the animals swim about, come to a finger and to the food. The pictures bend like a flag, so tails and arms wave.
/// The short side is always 768 points.
final class AquariumScene: SKScene {
    /// A tap on an animal that is still white: the id of its sheet.
    var onWhite: ((String) -> Void)?
    /// One of her own animals was dropped on the bin: its id.
    var onBin: ((String) -> Void)?

    private var swimmers: [Swimmer] = []
    private var flakes: [Flake] = []
    private var bubbles: [(node: SKSpriteNode, rise: CGFloat, phase: CGFloat)] = []
    private var weeds: [(node: SKSpriteNode, pace: Double)] = []
    private let back = SKSpriteNode()
    private let ring = SKSpriteNode(texture: AquariumScene.round(120, line: 9, fill: 0))
    private var clock: Double = 0
    private var last: TimeInterval = 0
    private var finger: CGPoint?
    private var touch: UITouch?
    private var touchedAt: TimeInterval = 0
    /// Her own animal under the finger: a tap is its trick, a drag carries it, and the bin takes it.
    private struct Grab {
        let swimmer: Swimmer
        let start: CGPoint
        let offset: CGVector
    }
    private var grab: Grab?
    private var binOpen = false
    private let bin = SKSpriteNode(texture: AquariumScene.binPicture())

    private static let bubble = AquariumScene.round(44, line: 5, fill: 0.33)
    private static let food = [0xF9AE62, 0xEF7C78, 0xFBD562].map { AquariumScene.flake(UInt32($0)) }
    private static let heart = SKTexture(imageNamed: "fn_heart")

    override init() {
        super.init(size: CGSize(width: 1024, height: 768))
        scaleMode = .fill
        backgroundColor = UIColor(hex: 0x8FD0EC)
        back.anchorPoint = .zero
        back.zPosition = -10
        addChild(back)
        bin.zPosition = 70
        bin.isHidden = true
        addChild(bin)
        ring.zPosition = 90
        ring.isHidden = true
        addChild(ring)
        arrange()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Animals in the water, flakes, "white" while they are not her own, and where the first of her own is
    /// (thousandths of the screen, "-" for none).
    var state: String {
        let here = swimmers.filter { !$0.leaving }
        let white = here.contains { $0.id.hasPrefix("white:") }
        let first = white ? nil : here.first { !$0.dropping }
        let place = first.map { "\(Int($0.at.x / size.width * 1000)),\(Int($0.at.y / size.height * 1000))" } ?? "-"
        return "\(here.count) \(flakes.count) \(white ? "white" : "own") \(place)"
    }

    // MARK: Pictures

    private static func round(_ side: CGFloat, line: CGFloat, fill: CGFloat) -> SKTexture {
        SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { ctx in
            let circle = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: line, dy: line))
            circle.lineWidth = line
            UIColor.white.withAlphaComponent(fill).setFill()
            circle.fill()
            UIColor.white.withAlphaComponent(0.85).setStroke()
            circle.stroke()
        })
    }

    private static func flake(_ colour: UInt32) -> SKTexture {
        SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 40, height: 32)).image { _ in
            let oval = UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 34, height: 26))
            oval.lineWidth = 5
            UIColor(hex: colour).setFill()
            oval.fill()
            UIColor(hex: Cartoon.inkHex).setStroke()
            oval.stroke()
        })
    }

    /// The red bin, like the one of the Firkalény meadow.
    private static func binPicture() -> SKTexture {
        SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 76, height: 76)).image { _ in
            let plate = UIBezierPath(roundedRect: CGRect(x: 2, y: 2, width: 72, height: 72), cornerRadius: 24)
            plate.lineWidth = 4
            UIColor(hex: 0xFBA09C).setFill()
            plate.fill()
            UIColor(hex: Cartoon.inkHex).setStroke()
            plate.stroke()
            UIImage(named: "fn_trash")?.draw(in: CGRect(x: 13, y: 13, width: 50, height: 50))
        })
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        arrange()
    }

    /// The background and the weeds for this shape of screen; whoever is outside now comes back in.
    private func arrange() {
        guard back.parent != nil else { return } // the first call comes from super.init
        let picture = SKTexture(imageNamed: size.width > size.height ? "aqua_land" : "aqua_port")
        back.texture = picture
        let own = picture.size(), k = max(size.width / max(own.width, 1), size.height / max(own.height, 1))
        back.size = CGSize(width: own.width * k, height: own.height * k)
        back.position = CGPoint(x: (size.width - back.size.width) / 2, y: 0)

        weeds.forEach { $0.node.removeFromParent() }
        weeds = []
        let w = size.width
        weed("far", CGPoint(x: w * 0.2 + 45, y: 178), scale: 0.62, z: 2, pace: 6.5)
        weed("far", CGPoint(x: w * 0.67, y: 156), scale: 0.55, z: 2, pace: 5)
        weed("green", CGPoint(x: 40, y: 68), scale: 1.25, z: 60, pace: 5)
        weed("light", CGPoint(x: 104, y: 78), scale: 0.8, z: 60, pace: 6.5)
        weed("green", CGPoint(x: w - 34, y: 78), scale: 1.3, z: 60, pace: 6)
        for s in swimmers where !s.leaving && !s.dropping {
            if s.animal.low { s.at.y = size.height - s.feet - s.size.height / 2 }
            stayInside(s)
            wander(s)
        }
        for f in flakes { f.at = CGPoint(x: min(f.at.x, size.width - 20), y: min(f.at.y, sand)) }
        bin.position = flip(binPlace)
        finger = nil
        letGo(at: nil)
    }

    /// Under the back button.
    private var binPlace: CGPoint { CGPoint(x: size.width - 66, y: 156) }

    private func weed(_ name: String, _ root: CGPoint, scale: CGFloat, z: CGFloat, pace: Double) {
        let node = SKSpriteNode(imageNamed: "aqua_weed_\(name)")
        node.anchorPoint = CGPoint(x: 0.5, y: 0.01)
        node.position = root
        node.setScale(scale)
        node.zPosition = z
        addChild(node)
        weeds.append((node, pace))
    }

    /// Where the flakes come to rest.
    private var sand: CGFloat { size.height - 96 }

    // MARK: Who is in the water

    func has(_ id: String, key: String) -> Bool { swimmers.contains { $0.id == id && $0.key == key && !$0.leaving } }

    /// Deleted drawings, and the white animals once she has her own.
    func keep(only ids: Set<String>) {
        for s in swimmers where !ids.contains(s.id) { s.body.removeFromParent() }
        swimmers.removeAll { !ids.contains($0.id) }
    }

    func put(_ id: String, key: String, animal: SeaAnimal, image: UIImage, drop: Bool) {
        // She painted on it again: the same animal in its new colours.
        if let s = swimmers.first(where: { $0.id == id && !$0.leaving }) {
            s.key = key
            s.show(image)
            return
        }
        for s in swimmers where s.id == id { s.body.removeFromParent() }
        swimmers.removeAll { $0.id == id }
        let s = Swimmer(id: id, key: key, animal: animal)
        s.show(image)
        let feet = size.height - s.feet - s.size.height / 2
        if drop {
            s.dropping = true
            s.at = CGPoint(x: animal.low ? .random(in: size.width * 0.3...size.width * 0.7) : size.width / 2, y: -s.size.height / 2 - 10)
            PackSound.splash.play(else: .twinkle)
        } else {
            // The starfish sits left or right, so the crab has room.
            var x = CGFloat.random(in: 0.14...0.86)
            if animal.move == .sit { x = Bool.random() ? CGFloat.random(in: 0.2...0.3) : CGFloat.random(in: 0.68...0.78) }
            s.at = CGPoint(x: size.width * x, y: animal.low ? feet : .random(in: size.height * 0.18...size.height * 0.62))
        }
        wander(s)
        addChild(s.body)
        swimmers.append(s)
        order()
    }

    /// Who swims in front of whom.
    private func order() {
        for (n, one) in swimmers.enumerated() where !one.held {
            one.body.zPosition = (one.animal.move == .sit ? 4 : one.animal.move == .walk ? 6 : 10) + CGFloat(n) * 0.05
        }
    }

    /// Up and out of the water.
    func leave(_ id: String) {
        for s in swimmers where s.id == id {
            s.leaving = true
            s.dropping = false
        }
    }

    // MARK: Food, bubbles, hearts

    func feed() {
        PackSound.food.play()
        let n = 12
        for i in 0..<n {
            let node = SKSpriteNode(texture: Self.food[i % Self.food.count], size: CGSize(width: 19, height: 15))
            node.zPosition = 30
            let step = (size.width - 140) / CGFloat(n - 1), shift = CGFloat.random(in: -28...28)
            let x = 70 + step * CGFloat(i) + shift
            let flake = Flake(node: node, at: CGPoint(x: x, y: .random(in: -70...10)))
            addChild(node)
            flakes.append(flake)
        }
        while flakes.count > 40 { flakes.removeFirst().node.removeFromParent() }
    }

    private func bubble(_ p: CGPoint, _ count: Int = 1) {
        for _ in 0..<count where bubbles.count < 80 {
            let side = CGFloat.random(in: 9...24)
            let node = SKSpriteNode(texture: Self.bubble, size: CGSize(width: side, height: side))
            node.position = flip(CGPoint(x: p.x + .random(in: -12...12), y: p.y + .random(in: -8...8)))
            node.zPosition = 40
            addChild(node)
            bubbles.append((node, .random(in: 50...95), .random(in: 0...6)))
        }
    }

    private func heart(_ s: Swimmer) {
        let node = SKSpriteNode(texture: Self.heart, size: CGSize(width: 38, height: 38))
        node.position = flip(CGPoint(x: s.at.x, y: max(s.at.y - s.size.height / 2 - 8, 40)))
        node.zPosition = 50
        addChild(node)
        node.run(.sequence([.group([.moveBy(x: 0, y: 36, duration: 1.1), .sequence([.wait(forDuration: 0.6), .fadeOut(withDuration: 0.5)])]),
                            .removeFromParent()]))
    }

    private func flip(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: size.height - p.y) }

    // MARK: Fingers

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touch == nil, let one = touches.first else { return }
        let p = flip(one.location(in: self))
        // The one that was drawn last lies on top.
        let hit = swimmers.filter { !$0.leaving && !$0.dropping && $0.covers(p) }
            .max { $0.body.zPosition < $1.body.zPosition }
        if let hit, hit.id.hasPrefix("white:") {
            Sound.tap.play()
            onWhite?(String(hit.id.dropFirst("white:".count)))
            return
        }
        touch = one
        touchedAt = clock
        if let hit {
            PackSound.jump.play(else: .pop)
            if hit.trick <= 0 { hit.trick = 1 }
            grab = Grab(swimmer: hit, start: p, offset: CGVector(dx: hit.at.x - p.x, dy: hit.at.y - p.y))
            bubble(CGPoint(x: hit.at.x, y: hit.at.y - hit.size.height * 0.3), 5)
        } else {
            Sound.pop.play()
            finger = p
            bubble(p, 3)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch, touches.contains(touch) else { return }
        let p = flip(touch.location(in: self))
        if let grab, !grab.swimmer.leaving {
            let s = grab.swimmer
            if !s.held {
                guard hypot(p.x - grab.start.x, p.y - grab.start.y) > 14 else { return }
                s.held = true
                s.trick = 0
                s.speed = .zero
                s.body.zPosition = 80
                finger = nil
                Sound.tap.play()
            }
            s.at = CGPoint(x: p.x + grab.offset.dx, y: p.y + grab.offset.dy)
            stayInside(s)
            binOver(overBin(p))
        } else if finger != nil {
            finger = p
        }
    }

    private func overBin(_ p: CGPoint) -> Bool { hypot(p.x - binPlace.x, p.y - binPlace.y) < 80 }

    private func binOver(_ on: Bool) {
        guard on != binOpen else { return }
        binOpen = on
        bin.removeAllActions()
        bin.run(.scale(to: on ? 1.25 : 1, duration: 0.15))
    }

    /// The finger lets the carried animal go: into the bin, or it swims on from there. nil: the touch was taken away.
    private func letGo(at p: CGPoint?) {
        guard let s = grab?.swimmer else { return }
        grab = nil
        guard s.held else { return }
        s.held = false
        binOver(false)
        guard !s.leaving, swimmers.contains(where: { $0 === s }) else { return }
        if let p, overBin(p) {
            // It shrinks into the bin.
            swimmers.removeAll { $0 === s }
            Sound.clear.play()
            s.body.run(.sequence([.group([.move(to: flip(binPlace), duration: 0.35), .scale(to: 0.05, duration: 0.35),
                                          .fadeOut(withDuration: 0.35)]), .removeFromParent()]))
            onBin?(s.id)
            return
        }
        Sound.pop.play()
        order()
        if s.animal.low { s.dropping = true } // it sinks back to the sand
        wander(s)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches, cancelled: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches, cancelled: true) }

    private func lift(_ touches: Set<UITouch>, cancelled: Bool) {
        guard let touch, touches.contains(touch) else { return }
        letGo(at: cancelled ? nil : flip(touch.location(in: self)))
        self.touch = nil
        finger = nil
    }

    // MARK: Time

    override func update(_ now: TimeInterval) {
        let dt = CGFloat(min(max(now - last, 0), 0.05))
        last = now
        clock += Double(dt)
        // A touch that ended while another screen came over this one.
        if let touch, touch.phase == .ended || touch.phase == .cancelled { self.touch = nil; finger = nil; letGo(at: touch.phase == .ended ? flip(touch.location(in: self)) : nil) }
        // A finger that stays on an animal calls the others too.
        if let touch, finger == nil, grab?.swimmer.held != true, clock - touchedAt > 0.35 { finger = flip(touch.location(in: self)) }

        for (n, s) in swimmers.enumerated() { move(s, n, dt) }
        bin.isHidden = !swimmers.contains { !$0.leaving && !$0.id.hasPrefix("white:") }
        for s in swimmers where s.leaving && s.at.y < -s.size.height { s.body.removeFromParent() }
        swimmers.removeAll { $0.leaving && $0.at.y < -$0.size.height }
        for s in swimmers { draw(s, dt) }
        moveFlakes(dt)
        moveBubbles(dt)
        for (i, weed) in weeds.enumerated() {
            weed.node.zRotation = CGFloat(sin(clock * 2 * .pi / (weed.pace * 2) + Double(i) * 1.9)) * 0.07
        }
        if let finger {
            ring.isHidden = false
            ring.position = flip(finger)
            let side = 64 + CGFloat(sin(clock * 6)) * 10
            ring.size = CGSize(width: side, height: side)
            if .random(in: 0...1) < dt * 9 { bubble(finger) }
        } else {
            ring.isHidden = true
        }
    }

    private func moveFlakes(_ dt: CGFloat) {
        for f in flakes {
            let floats = f.at.y < sand
            f.at.y = min(f.at.y + f.fall * dt, sand + f.phase * 3)
            if floats { f.at.x += CGFloat(sin(clock * 2 + Double(f.phase))) * 9 * dt }
            f.life -= dt
            f.node.position = flip(f.at)
            f.node.zRotation = floats ? f.phase + CGFloat(clock) : f.phase
            f.node.alpha = min(1, max(0, f.life))
            if f.eaten || f.life <= 0 { f.node.removeFromParent() }
        }
        flakes.removeAll { $0.eaten || $0.life <= 0 }
    }

    private func moveBubbles(_ dt: CGFloat) {
        // The chest breathes too.
        if .random(in: 0...1) < dt * 0.5 { bubble(CGPoint(x: size.width / 2 + 48, y: size.height - 214)) }
        for b in bubbles {
            b.node.position.y += b.rise * dt
            b.node.position.x += CGFloat(sin(clock * 3 + Double(b.phase))) * 14 * dt
            if b.node.position.y > size.height - 14 { b.node.removeFromParent() }
        }
        bubbles.removeAll { $0.node.parent == nil }
    }

    private func wander(_ s: Swimmer) {
        let deep = s.animal.move == .float ? size.height - 288 : size.height - 228
        s.goal = CGPoint(x: .random(in: 90...max(91, size.width - 90)), y: .random(in: 110...max(111, deep)))
        s.bored = .random(in: 3...8)
    }

    private func stayInside(_ s: Swimmer) {
        let w = s.size.width * 0.42, h = s.size.height / 2
        s.at.x = min(max(s.at.x, w), size.width - w)
        if !s.animal.low { s.at.y = min(max(s.at.y, h + 16), max(h + 16, size.height - 138 - h)) }
    }

    /// The flake it wants: the nearest one that nobody else is after.
    private func hunt(_ s: Swimmer) -> (flake: Flake, way: CGFloat)? {
        var best: (flake: Flake, way: CGFloat)?
        let mouth = s.mouth
        for f in flakes where !f.eaten && f.at.y > 20 {
            // The crab eats what has fallen down, the others what still floats.
            let down = f.at.y > size.height - (s.animal.low ? 168 : 128)
            guard s.animal.low == down else { continue }
            // The crab cannot step up or down, so it only has to stand over its food.
            var d = hypot(f.at.x - mouth.x, s.animal.low ? 0 : f.at.y - mouth.y)
            if let other = f.hunter, other !== s, other.flake === f { d *= 9 }
            if d < best?.way ?? .infinity { best = (f, d) }
        }
        if let best, best.way > 420, !s.animal.low { return nil }
        return best
    }

    private func move(_ s: Swimmer, _ n: Int, _ dt: CGFloat) {
        let animal = s.animal
        s.bored -= dt
        s.full = max(0, s.full - dt)
        s.trick = max(0, s.trick - dt / 0.9)
        s.gulp = max(0, s.gulp - dt / 0.45)
        if s.leaving {
            s.speed.dy -= 320 * dt
            s.at.y += s.speed.dy * dt
            s.at.x += s.speed.dx * dt
            return
        }
        if s.held { return }
        if s.dropping {
            // Down through the water with bubbles, slower and slower; onto the sand at one pace.
            let end = animal.low ? size.height - s.feet - s.size.height / 2 : size.height * 0.4
            s.at.y += (animal.low ? 230 : max(60, (end - s.at.y) * 1.9)) * dt
            if .random(in: 0...1) < dt * 14 { bubble(s.at) }
            if s.at.y >= end - 18 {
                if animal.low { s.at.y = end }
                s.dropping = false
                s.trick = 1
                heart(s)
            }
            return
        }
        guard animal.move != .sit else { return }

        var pace: CGFloat
        switch animal.move {
        case .fish: pace = 75
        case .paddle: pace = 52
        case .float: pace = 36
        case .walk: pace = 46
        case .sit: pace = 0
        }
        var goal = s.goal, prey: Flake?
        if let finger {
            // Around the finger, each at its own side.
            let side = CGFloat(n) * 2.4, r = 70 + s.size.width * 0.5
            goal = CGPoint(x: finger.x + cos(side) * r, y: finger.y + sin(side) * r * 0.85)
            pace *= 2.6
        } else if s.full <= 0, let found = hunt(s) {
            prey = found.flake
            found.flake.hunter = s
            let mouth = s.mouth
            goal = CGPoint(x: found.flake.at.x - (mouth.x - s.at.x) * 0.8, y: found.flake.at.y - (mouth.y - s.at.y))
            pace *= 2.1
            if found.way < 34 {
                found.flake.eaten = true
                s.full = .random(in: 0.6...1.6)
                s.gulp = 1
                heart(s)
                PackSound.eat.play(else: .pop, volume: 0.6) // up to twelve animals eat at the same time
            }
        } else if s.bored <= 0 || hypot(goal.x - s.at.x, animal.low ? 0 : goal.y - s.at.y) < 40 {
            wander(s)
            goal = s.goal
        }
        s.flake = prey

        let dx = goal.x - s.at.x, dy = animal.low ? 0 : goal.y - s.at.y
        let far = max(hypot(dx, dy), 1), go = min(1, far / 70)
        var ax = dx / far * pace * go, ay = dy / far * pace * go * (finger == nil ? 0.75 : 1)
        if !animal.low {
            for o in swimmers where o !== s && !o.leaving && !o.animal.low {
                let ex = s.at.x - o.at.x, ey = s.at.y - o.at.y, e = max(hypot(ex, ey), 1), room = (s.size.width + o.size.width) * 0.52
                if e < room {
                    ax += ex / e * (1 - e / room) * 190
                    ay += ey / e * (1 - e / room) * 170
                }
            }
        }
        let soft = min(1, dt * 2.6)
        s.speed.dx += (ax - s.speed.dx) * soft
        s.speed.dy += (ay - s.speed.dy) * soft
        s.at.x += s.speed.dx * dt
        s.at.y += s.speed.dy * dt
        if animal.low { s.at.y = size.height - s.feet - s.size.height / 2 }
        stayInside(s)

        if animal.face != 0 {
            let look = finger.map { $0.x - s.at.x } ?? prey.map { $0.at.x - s.at.x } ?? s.speed.dx
            if abs(look) > (finger != nil || prey != nil ? 24 : 9) { s.way = look > 0 ? 1 : -1 }
        }
        s.turned += min(max(s.way - s.turned, -dt * 5), dt * 5)
        if .random(in: 0...1) < dt * 0.07 { bubble(s.mouth) }
    }

    // MARK: Drawing

    /// Angles here are counter-clockwise, and up is up.
    private func draw(_ s: Swimmer, _ dt: CGFloat) {
        let animal = s.animal, t = CGFloat(clock) + s.phase
        let run = hypot(s.speed.dx, s.speed.dy)
        s.wag += (1 + min(1.4, run / 90)) * dt
        var place = s.at, angle: CGFloat = 0
        var grow: CGFloat = 1 + sin(s.gulp * .pi) * 0.1
        if s.trick > 0 {
            if animal.move == .walk { place.y -= sin(s.trick * .pi) * 70 } else { angle -= (1 - s.trick) * 2 * .pi * s.way }
        }
        var across: CGFloat = 1, up: CGFloat = 1
        switch animal.move {
        case .walk:
            place.y -= abs(sin(t * 7)) * min(6, abs(s.speed.dx) * 0.15)
            angle += sin(t * 7) * 0.03 * min(1, abs(s.speed.dx) / 20)
        case .sit:
            angle += sin(t * 1.3) * 0.05
        case .float:
            up = 1 + sin(t * 2.2) * 0.03
            across = 2 - up
        case .fish, .paddle:
            break
        }
        if animal.face != 0 {
            let mirrored = s.turned * animal.face
            across *= abs(mirrored) < 0.12 ? (mirrored < 0 ? -0.12 : 0.12) : mirrored
            angle -= min(max(s.speed.dy / 170, -0.3), 0.3) * s.way
        }
        if s.held { angle += sin(t * 22) * 0.05 }
        if s.leaving { grow = 1 }
        s.body.position = flip(place)
        s.body.zRotation = angle
        s.body.xScale = across * grow
        s.body.yScale = up * grow
        s.body.warpGeometry = bend(s, t)
    }

    private static let strips = 14

    private static let flatAcross: [SIMD2<Float>] = (0...1).flatMap { y in (0...strips).map { SIMD2(Float($0) / Float(strips), Float(y)) } }
    private static let flatUp: [SIMD2<Float>] = (0...strips).flatMap { y in (0...1).map { SIMD2(Float($0), Float(y) / Float(strips)) } }

    /// A wave through the picture: from the head to the tail of a fish, from the head down the arms of the floating ones.
    private func bend(_ s: Swimmer, _ t: CGFloat) -> SKWarpGeometryGrid? {
        switch s.animal.move {
        case .fish, .paddle:
            let high: CGFloat = s.animal.move == .fish ? 0.18 : 0.067
            let to = Self.flatAcross.map { p -> SIMD2<Float> in
                let tail = s.animal.face > 0 ? 1 - CGFloat(p.x) : CGFloat(p.x)
                return SIMD2(p.x, p.y + Float(sin(s.wag * 7 - tail * 3.4) * high * tail * tail))
            }
            return SKWarpGeometryGrid(columns: Self.strips, rows: 1, sourcePositions: Self.flatAcross, destinationPositions: to)
        case .float:
            let wide: CGFloat = s.animal.sheet == "viz-06b-csikohal" ? 0.05 : 0.075
            let to = Self.flatUp.map { p -> SIMD2<Float> in
                let arm = max(0, 1 - CGFloat(p.y) - 0.35) / 0.65
                return SIMD2(p.x + Float(sin(t * 2.4 - arm * 4) * wide * arm), p.y)
            }
            return SKWarpGeometryGrid(columns: 1, rows: Self.strips, sourcePositions: Self.flatUp, destinationPositions: to)
        case .walk, .sit:
            return nil
        }
    }
}
