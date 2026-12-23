import CoreGraphics
import Foundation

/// The way of a drawn railway ("Rajzvasút"): the shaky line of a finger becomes a soft track that a train can follow.
/// The points lie `step` apart. No bend is tighter than `bend`, however wild the scribble was, so the train never
/// jumps or turns on the spot. A line that ends near its start becomes a ring.
struct RailWay {
    static let step: CGFloat = 6
    /// The smallest radius of a bend.
    static let bend: CGFloat = 30
    /// The shortest ring, and the shortest track with two ends: the train needs room to move.
    static let shortestRing: CGFloat = 380
    static let shortest: CGFloat = 360

    let points: [CGPoint]
    let ring: Bool

    var length: CGFloat { CGFloat(points.count - (ring ? 0 : 1)) * Self.step }

    /// The points as they are.
    init(points: [CGPoint], ring: Bool) {
        self.points = points
        self.ring = ring
    }

    func reversed() -> RailWay { RailWay(points: points.backwards, ring: ring) }

    /// `known`: whether it is a ring, when that is known already (joined tracks). `short`: a short track stays short.
    init(drawn: [CGPoint], in area: CGRect, ring known: Bool? = nil, short: Bool = false) {
        var way = Self.even(drawn)
        if way.count < 4 { // only a tap: a straight track through it
            let at = drawn.first ?? CGPoint(x: area.midX, y: area.midY)
            way = Self.even([CGPoint(x: at.x - 170, y: at.y), CGPoint(x: at.x + 170, y: at.y)])
        }
        var ring = false
        if let known {
            ring = known
            if ring { way = Self.spaced(way, ring: true) }
        } else if let part = Self.ringPart(way) {
            ring = true
            way = Self.spaced(Array(way[part]), ring: true)
        }
        way = Self.spaced(Self.softened(way, ring: ring, passes: 24), ring: ring)
        way = Self.relaxed(way, ring: ring)
        if ring, CGFloat(way.count) * Self.step < Self.shortestRing { ring = false }
        if !ring, !short { way = Self.lengthened(way) }
        self.points = Self.moved(way, into: area)
        self.ring = ring
    }

    /// The point `s` along the way. A ring goes round, a track with ends stops there.
    func point(_ s: CGFloat) -> CGPoint {
        let n = points.count
        var i = s / Self.step
        if ring {
            i = i.truncatingRemainder(dividingBy: CGFloat(n))
            if i < 0 { i += CGFloat(n) }
        } else {
            i = min(max(i, 0), CGFloat(n) - 1.001)
        }
        let whole = Int(i)
        let a = points[whole % n], b = points[(whole + 1) % n], part = i - CGFloat(whole)
        return CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part)
    }

    /// The middle and the direction of a carriage whose middle is `s` along the way: it stands on two axles.
    func pose(_ s: CGFloat) -> (point: CGPoint, angle: CGFloat) {
        let a = point(s - 20), b = point(s + 20)
        return (CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), atan2(b.y - a.y, b.x - a.x))
    }

    /// The place on the way that is nearest to `spot`.
    func nearest(_ spot: CGPoint) -> (s: CGFloat, distance: CGFloat) {
        var best = (s: CGFloat(0), distance: CGFloat.infinity)
        for (i, p) in points.enumerated() {
            let d = p.distance(to: spot)
            if d < best.distance { best = (CGFloat(i) * Self.step, d) }
        }
        return best
    }

    /// The place that lies beside this way as `spot` lies beside `old`: at the same distance and on the same side.
    /// `old` is the same track on the iPad before it was turned; `turn` brings a point of it over to this screen.
    func beside(_ spot: CGPoint, of old: RailWay, turn: (CGPoint) -> CGPoint) -> CGPoint {
        let was = old.nearest(spot).s, from = old.point(was), a = old.pose(was).angle
        let x = spot.x - from.x, y = spot.y - from.y
        let along = x * cos(a) + y * sin(a), aside = y * cos(a) - x * sin(a)
        let s = nearest(turn(from)).s, to = point(s), b = pose(s).angle
        return CGPoint(x: to.x + along * cos(b) - aside * sin(b), y: to.y + along * sin(b) + aside * cos(b))
    }

    /// The end of the track that lies near `spot`.
    func end(near spot: CGPoint) -> CGPoint? {
        guard !ring else { return nil }
        return [points[0], points[points.count - 1]].filter { $0.distance(to: spot) < 62 }.min { $0.distance(to: spot) < $1.distance(to: spot) }
    }

    /// A free place beside the way, near its middle, for a thing at which the train stops.
    func freePlace(in area: CGRect) -> CGPoint? {
        for part in [CGFloat(0.5), 0.6, 0.4, 0.7, 0.3] {
            let at = pose(part * length)
            let sides = [CGFloat(-88), 88].map { CGPoint(x: at.point.x - sin(at.angle) * $0, y: at.point.y + cos(at.angle) * $0) }
            // Above the track first: there the thing covers nothing.
            for spot in sides.sorted(by: { $0.y < $1.y }) where area.contains(spot) && nearest(spot).distance > 70 { return spot }
        }
        return nil
    }

    // MARK: From a scribble to a way

    /// The same line with a point after every `step`.
    static func even(_ line: [CGPoint]) -> [CGPoint] {
        guard var last = line.first else { return [] }
        var out = [last], need = step
        for next in line.dropFirst() {
            var d = last.distance(to: next)
            while d >= need, d > 0 {
                let t = need / d
                last = CGPoint(x: last.x + (next.x - last.x) * t, y: last.y + (next.y - last.y) * t)
                out.append(last)
                d = last.distance(to: next)
                need = step
            }
            need -= d
            last = next
        }
        return out
    }

    private static func spaced(_ way: [CGPoint], ring: Bool) -> [CGPoint] {
        guard ring, let first = way.first else { return even(way) }
        var out = even(way + [first])
        if out.count > 3, let last = out.last, last.distance(to: first) < step / 2 { out.removeLast() }
        return out
    }

    /// The part of the line that makes a ring. A child seldom ends exactly where she began: short ends are cut off.
    private static func ringPart(_ way: [CGPoint]) -> ClosedRange<Int>? {
        let n = way.count
        guard CGFloat(n) * step >= 420 else { return nil }
        let most = min(n / 4, 20)
        var best: ClosedRange<Int>?, least = CGFloat.infinity
        for i in 0...most {
            for j in (n - 1 - most)..<n where CGFloat(j - i) * step >= 420 {
                let gap = way[i].distance(to: way[j])
                let cost = gap + CGFloat(i + n - 1 - j) * 1.5
                if gap < 100, cost < least { least = cost; best = i...j }
            }
        }
        return best
    }

    /// Every point moves towards its neighbours. With `only`, just the marked points move.
    private static func softened(_ way: [CGPoint], ring: Bool, passes: Int, only: [Bool]? = nil) -> [CGPoint] {
        let n = way.count
        guard n > 2 else { return way }
        var now = way
        for _ in 0..<passes {
            let old = now
            for i in 0..<n where (ring || (i > 0 && i < n - 1)) && (only?[i] ?? true) {
                let a = old[(i - 1 + n) % n], b = old[(i + 1) % n], q = old[i]
                now[i] = CGPoint(x: (a.x + 2 * q.x + b.x) / 4, y: (a.y + 2 * q.y + b.y) / 4)
            }
        }
        return now
    }

    /// Softens only the bends that are too tight, until none is left. A sharp corner gets round, and a line drawn there
    /// and back at the same place shrinks into a gentle one.
    private static func relaxed(_ start: [CGPoint], ring: Bool) -> [CGPoint] {
        let reach = 3
        let limit = 2 * asin(CGFloat(reach) * step / 2 / bend)
        var way = start
        for _ in 0..<150 {
            let n = way.count
            guard n >= 12 else { break }
            var tight = [Bool](repeating: false, count: n), found = false
            for i in 0..<n where ring || (i >= reach && i + reach < n) {
                let a = way[(i - reach + n) % n], q = way[i], b = way[(i + reach) % n]
                let ux = q.x - a.x, uy = q.y - a.y, vx = b.x - q.x, vy = b.y - q.y
                guard abs(atan2(ux * vy - uy * vx, ux * vx + uy * vy)) > limit else { continue }
                found = true
                for j in (i - 8)...(i + 8) {
                    if ring { tight[(j + n) % n] = true } else if j >= 0, j < n { tight[j] = true }
                }
            }
            guard found else { break }
            way = spaced(softened(way, ring: ring, passes: 12, only: tight), ring: ring)
        }
        return way
    }

    /// A short track grows straight on at both ends.
    private static func lengthened(_ way: [CGPoint]) -> [CGPoint] {
        let length = CGFloat(way.count - 1) * step
        guard length < shortest, let first = way.first, let last = way.last else { return way }
        let more = (shortest + 12 - length) / 2, m = min(8, way.count - 1)
        func beyond(_ end: CGPoint, from: CGPoint, other: CGFloat) -> CGPoint {
            let d = from.distance(to: end)
            guard d >= 1 else { return CGPoint(x: end.x + other * more, y: end.y) }
            return CGPoint(x: end.x + (end.x - from.x) / d * more, y: end.y + (end.y - from.y) / d * more)
        }
        let long = [beyond(first, from: way[m], other: -1)] + way + [beyond(last, from: way[way.count - 1 - m], other: 1)]
        let done = relaxed(even(long), ring: false)
        if CGFloat(done.count - 1) * step >= shortest * 0.75 { return done }
        // A line there and back over itself shrinks to almost nothing: a straight track where it was drawn.
        let n = CGFloat(way.count)
        let middle = CGPoint(x: way.map(\.x).reduce(0, +) / n, y: way.map(\.y).reduce(0, +) / n)
        let far = way.max { $0.distance(to: middle) < $1.distance(to: middle) } ?? middle
        let d = far.distance(to: middle), half = shortest / 2 + 6
        let dx = d < 1 ? half : (far.x - middle.x) / d * half, dy = d < 1 ? 0 : (far.y - middle.y) / d * half
        return even([CGPoint(x: middle.x - dx, y: middle.y - dy), CGPoint(x: middle.x + dx, y: middle.y + dy)])
    }

    private static func moved(_ way: [CGPoint], into area: CGRect) -> [CGPoint] {
        let xs = way.map(\.x), ys = way.map(\.y)
        guard let left = xs.min(), let right = xs.max(), let top = ys.min(), let bottom = ys.max() else { return way }
        func shift(_ low: CGFloat, _ high: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
            low < from ? from - low : (high > to ? to - high : 0)
        }
        let dx = shift(left, right, area.minX, area.maxX), dy = shift(top, bottom, area.minY, area.maxY)
        return way.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
    }
}

/// The train on one track: an engine, two carriages and a wagon for every animal that got on. On a ring it goes round,
/// on a track with ends it goes back from each end. It waits a little at every thing that stands beside the track.
struct RailTrain {
    /// How far the middle of the engine and of each carriage is behind the nose.
    private static let cars: [CGFloat] = [20, 98, 164]
    /// From one wagon to the next.
    private static let wagon: CGFloat = 66
    /// How far from the end of the track it turns back.
    static let end: CGFloat = 24
    static let mostWagons = 6
    private static let speed: CGFloat = 105

    struct Stop: Equatable {
        let thing: UUID
        let s: CGFloat
    }

    /// The nose, along the way.
    var s: CGFloat
    var forward = true
    var wait = 0.9
    private var v: CGFloat = 0
    /// The things it has just stopped at: it does not stop there again before it has left them.
    private var greeted: Set<UUID> = []
    /// The animals that ride along, each in its own wagon.
    private(set) var wagons = 0
    /// The way it goes now, when that is not simply the first route of its track.
    private(set) var leg: RailWay?
    /// When it last took each route, there and back.
    private var taken: [Int: Int] = [:]
    private var trips = 0

    init(on way: RailWay) { s = way.ring ? 0 : Self.room(0) }

    var count: Int { Self.cars.count + wagons }

    /// How far the middle of a car is behind the nose.
    func car(_ i: Int) -> CGFloat {
        i < Self.cars.count ? Self.cars[i] : Self.cars[Self.cars.count - 1] + Self.wagon * CGFloat(i - Self.cars.count + 1)
    }

    /// The nose of a train that stands at the start of the track.
    private static func room(_ wagons: Int) -> CGFloat { 182 + wagon * CGFloat(wagons) }
    private var room: CGFloat { Self.room(wagons) }

    /// How many wagons it may pull: it must have room to move on the shortest route.
    static func most(on ways: [RailWay]) -> Int {
        let free = ways.map { $0.ring ? $0.length * 0.8 : $0.length - end - 60 }.min() ?? 0
        return min(max(Int((free - room(0)) / wagon), 0), mostWagons)
    }

    /// A thing within this distance of the track makes the train stop.
    static let sight: CGFloat = 125

    /// Where trains stop on `way`: the engine stands beside the thing. Things far from the track are no stops.
    func stops(_ things: [(id: UUID, at: CGPoint)], on way: RailWay) -> [Stop] {
        things.compactMap { thing in
            let near = way.nearest(thing.at)
            guard near.distance < Self.sight else { return nil }
            var s = near.s + Self.cars[0]
            if way.ring {
                if s >= way.length { s -= way.length }
            } else {
                // One wagon more: an animal may get on here.
                s = min(max(s, Self.room(wagons + 1) + 1), way.length - Self.end - 1)
            }
            return Stop(thing: thing.id, s: s)
        }
    }

    /// The way got another shape (a new piece, a turned iPad): the train goes on from the same place.
    mutating func move(to s: CGFloat, on way: RailWay) {
        self.s = way.ring ? min(max(s, 0), way.length - 1) : min(max(s, room), way.length - Self.end)
        if way.ring { forward = true }
    }

    /// An animal got on or off.
    mutating func pull(_ count: Int, on ways: [RailWay]) {
        guard count != wagons else { return }
        wagons = count
        move(to: s, on: leg ?? ways[0])
    }

    /// The tracks were laid anew: the way it went is gone.
    mutating func leaveLeg() { leg = nil }

    /// The track became a part of a bigger one: the train goes on there from the same place, in the same direction.
    mutating func change(to ways: [RailWay], nose: CGPoint, angle: CGFloat) {
        guard var way = ways.min(by: { $0.nearest(nose).distance < $1.nearest(nose).distance }) else { return }
        let to = way.pose(way.nearest(nose).s).angle
        if cos(to - angle) < 0 { way = way.reversed() }
        leg = way
        taken = [:]
        move(to: way.nearest(nose).s, on: way)
    }

    /// At the end of a track with more than one route: the train goes back over the track it stands on, and from there
    /// along the route that it has not taken for the longest time.
    mutating func turn(on ways: [RailWay]) {
        let now = (leg ?? ways[0]).points, nose = min(Int((s / RailWay.step).rounded()), now.count - 1)
        let low = forward ? 0 : max(0, nose - Int(room / RailWay.step))
        let stands = Array(forward ? now[...nose] : now[low...])
        guard stands.count > 4 else { return }
        let tip = forward ? stands[stands.count - 1] : stands[0], inner = forward ? stands[stands.count - 4] : stands[3]
        let d = max(tip.distance(to: inner), 0.001), out = CGPoint(x: (tip.x - inner.x) / d, y: (tip.y - inner.y) / d)

        // A route that ends right here is no use.
        func worth(_ rest: [CGPoint], _ last: Int) -> Int { (rest.count > 5 ? 1_000_000 : 0) - last }
        var best: (key: Int, last: Int, rest: [CGPoint])?
        for (r, way) in ways.enumerated() {
            for there in [true, false] {
                var at: Int?, least: CGFloat = 18
                for (i, p) in way.points.enumerated() {
                    let gap = p.distance(to: tip)
                    guard gap < least else { continue }
                    let along = way.direction(i), same = along.x * out.x + along.y * out.y
                    if (there ? same : -same) > 0.9 { at = i; least = gap }
                }
                guard let at else { continue }
                let rest: [CGPoint] = there ? Array(way.points[(at + 1)...]) : Array(way.points[..<at]).backwards
                let key = 2 * r + (there ? 1 : 0), last = taken[key] ?? -1
                if let best, worth(rest, last) <= worth(best.rest, best.last) { continue }
                // Two routes over the same track can lie a little beside each other: go over softly.
                let dx = tip.x - way.points[at].x, dy = tip.y - way.points[at].y
                let soft = rest.enumerated().map { (k, p) -> CGPoint in
                    let part = max(0, 1 - CGFloat(k + 1) / 12)
                    return CGPoint(x: p.x + dx * part, y: p.y + dy * part)
                }
                best = (key, last, soft)
            }
        }
        guard let best else { return }
        trips += 1
        taken[best.key] = trips
        if forward {
            leg = RailWay(points: stands + best.rest, ring: false)
        } else {
            leg = RailWay(points: best.rest.backwards + stands, ring: false)
            s += CGFloat(best.rest.count - low) * RailWay.step
        }
    }

    /// Goes on for `dt` seconds. Returns the things it has just reached (two can stand at the same place).
    mutating func go(_ dt: Double, on way: RailWay, stops: [Stop]) -> [UUID] {
        if wait > 0 {
            wait -= dt
            v = 0
            return []
        }
        v = min(Self.speed, v + CGFloat(dt) * 120)
        let length = way.length
        /// The way from the nose to a stop, the short way round on a ring.
        func ahead(_ stop: Stop, from s: CGFloat) -> CGFloat {
            var d = stop.s - s
            if way.ring {
                d = d.truncatingRemainder(dividingBy: length)
                if d < 0 { d += length }
                if d > length / 2 { d -= length }
            }
            return d
        }
        let before = s, moved = v * CGFloat(dt)
        s += forward ? moved : -moved
        var reached: [UUID] = []
        for stop in stops where !greeted.contains(stop.thing) {
            let d = ahead(stop, from: before) * (forward ? 1 : -1)
            if d >= 0, d <= moved { reached.append(stop.thing) }
        }
        if !reached.isEmpty { wait = 1.7 }
        let near = stops.filter { abs(ahead($0, from: before)) <= 70 }.map(\.thing)
        greeted = greeted.intersection(near).union(reached)
        if way.ring {
            if s >= length { s -= length }
        } else if forward, s >= length - Self.end {
            s = length - Self.end
            forward = false
            wait = max(wait, 1)
        } else if !forward, s <= room {
            s = room
            forward = true
            wait = max(wait, 1)
        }
        return reached
    }
}

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat { hypot(x - other.x, y - other.y) }
}
