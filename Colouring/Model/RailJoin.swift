import CoreGraphics
import Foundation

/// Joins a new line to the tracks of the same colour that it touches ("Rajzvasút").
///
/// The result is again a way that a train can follow. Two rings become one round trip: first all of the one, then all of
/// the other. A line with ends that touches a ring goes round it on the way. Only two tracks with ends that meet need
/// more than one route: the train takes another one each time it turns back (`RailTrain.turn`).
extension RailWay {
    struct Joined {
        /// Not smoothed yet: `RailWay` makes the sharp corners at the meeting place round.
        var routes: [[CGPoint]]
        var ring: Bool
    }

    /// Tracks nearer than this touch each other (a track is 51 wide).
    private static let touch: CGFloat = 45
    /// An end shorter than this many points beyond the meeting place is cut off.
    private static let stub = 12
    private static let mostRoutes = 8
    private static let mostPoints = 1600

    /// `net` is one ring, or one or more routes with ends. Nil when the line does not touch it, or the two make no good track.
    static func join(_ net: [RailWay], with line: RailWay, in area: CGRect) -> Joined? {
        var out: Joined?
        if net.count == 1, net[0].ring {
            out = net[0].takeIn(line, in: area)
        } else if line.ring {
            let near = net.indices.compactMap { i in net[i].contact(with: line).map { (i: i, distance: $0.distance) } }
            guard let k = near.min(by: { $0.distance < $1.distance })?.i else { return nil }
            out = line.takeIn(net[k], in: area)
            if net.count > 1 {
                if out?.ring == true { return nil }
                out?.routes += net.indices.filter { $0 != k }.map { net[$0].points }
            }
        } else {
            out = branch(net, line, in: area)
        }
        guard let out, out.routes.count <= mostRoutes, out.routes.allSatisfy({ $0.count <= mostPoints }) else { return nil }
        return out
    }

    // MARK: Where two ways meet

    /// The direction at a point, one long.
    func direction(_ i: Int) -> CGPoint {
        let n = points.count
        let a = points[ring ? (i - 3 + n) % n : max(0, i - 3)], b = points[ring ? (i + 3) % n : min(n - 1, i + 3)]
        let d = max(a.distance(to: b), 0.001)
        return CGPoint(x: (b.x - a.x) / d, y: (b.y - a.y) / d)
    }

    /// The best place to go over from one way to the other: near, and with the smallest turn.
    private func contact(with other: RailWay) -> (i: Int, j: Int, distance: CGFloat)? {
        var best: (i: Int, j: Int, distance: CGFloat)?, least = CGFloat.infinity
        for (i, p) in points.enumerated() {
            for (j, q) in other.points.enumerated() where abs(p.x - q.x) < Self.touch && abs(p.y - q.y) < Self.touch {
                let d = p.distance(to: q)
                guard d < Self.touch, d < least else { continue }
                let a = direction(i), b = other.direction(j)
                let cost = d + 30 * (1 - abs(a.x * b.x + a.y * b.y))
                if cost < least { least = cost; best = (i, j, d) }
            }
        }
        return best
    }

    private func nearestIndex(_ spot: CGPoint) -> Int? {
        guard let i = points.indices.min(by: { points[$0].distance(to: spot) < points[$1].distance(to: spot) }),
              points[i].distance(to: spot) < Self.touch else { return nil }
        return i
    }

    /// Once round the ring, from point `i` back to it.
    private func round(from i: Int) -> [CGPoint] { Array(points[i...] + points[...i]) }

    /// The one that keeps more of its length when it is made smooth: a turn that is too sharp would eat a part of it.
    private static func better(_ a: [CGPoint], _ b: [CGPoint], ring: Bool, in area: CGRect) -> Joined? {
        func kept(_ line: [CGPoint]) -> CGFloat { RailWay(drawn: line, in: area, ring: ring, short: true).length / (CGFloat(line.count) * step) }
        let x = kept(a), y = kept(b)
        return max(x, y) < 0.7 ? nil : Joined(routes: [y > x ? b : a], ring: ring)
    }

    // MARK: A ring and another way

    private func takeIn(_ other: RailWay, in area: CGRect) -> Joined? {
        if other.ring {
            guard let c = contact(with: other) else { return nil }
            let own = round(from: c.i), more = other.round(from: c.j)
            return Self.better(own + more, own + more.backwards, ring: true, in: area)
        }
        let line = other.points, n = points.count
        if let i = nearestIndex(line[0]), let j = nearestIndex(line[line.count - 1]) {
            // Both ends of the line are on the ring: round the ring, over the line, and on along the ring.
            if min(abs(i - j), n - abs(i - j)) <= 10 {
                return Self.better(round(from: i) + line, round(from: i).backwards + line, ring: true, in: area)
            }
            func trip(_ way: RailWay, _ i: Int, _ j: Int) -> [CGPoint] {
                way.round(from: i) + line + Array(way.round(from: j).prefix((i - j + n) % n + 1))
            }
            return Self.better(trip(self, i, j), trip(reversed(), n - 1 - i, n - 1 - j), ring: true, in: area)
        }
        guard let c = contact(with: other) else { return nil }
        var before = Array(line[...c.j]), after = Array(line[c.j...])
        // The line only comes up to the ring: round it, and back the same way.
        if before.count < Self.stub { before = after.backwards } else if after.count < Self.stub { after = before.backwards }
        let loop = round(from: c.i)
        return Self.better(before + loop + after, before + loop.backwards + after, ring: false, in: area)
    }

    // MARK: Two tracks with ends

    private static func branch(_ net: [RailWay], _ line: RailWay, in area: CGRect) -> Joined? {
        let near = net.indices.compactMap { k in net[k].contact(with: line).map { (k: k, c: $0) } }
        guard let (k, c) = near.min(by: { $0.c.distance < $1.c.distance }) else { return nil }
        let own = net[k].points
        var routes = net.indices.filter { $0 != k }.map { net[$0].points }

        if let i = net[k].nearestIndex(line.points[0]), let j = net[k].nearestIndex(line.points[line.points.count - 1]), abs(i - j) > 10 {
            // Both ends of the line are on the track: a second way between two of its places.
            let over = i < j ? line.points : line.points.backwards
            let start = Array(own[...min(i, j)]), middle = Array(own[min(i, j)...max(i, j)]), end = Array(own[max(i, j)...])
            switch (start.count < stub, end.count < stub) {
            case (true, true):
                return net.count == 1 ? Joined(routes: [middle + over.backwards], ring: true) : nil
            case (true, false):
                let there: [CGPoint] = end.backwards + middle.backwards
                routes.append(there + over + end)
            case (false, true):
                let there: [CGPoint] = start + middle
                routes.append(there + over.backwards + start.backwards)
            case (false, false):
                routes += [own, start + over + end]
            }
            return Joined(routes: routes, ring: false)
        }

        /// The pieces from the ends to the meeting place.
        func arms(_ points: [CGPoint], _ i: Int) -> [[CGPoint]] {
            [Array(points[...i]), Array(points[i...]).backwards].filter { $0.count >= stub }
        }
        let a = arms(own, c.i), b = arms(line.points, c.j)
        if a.count == 2 { routes.append(own) }
        if b.count == 2 { routes.append(line.points) }
        let crossing = a.count == 2 && b.count == 2
        var joined = false
        for (x, from) in a.enumerated() {
            for (y, to) in b.enumerated() where !crossing || x != y {
                let route = from + to.backwards
                guard route.count >= 64,
                      RailWay(drawn: route, in: area, ring: false, short: true).length > CGFloat(route.count) * step * 0.8 else { continue }
                routes.append(route)
                joined = true
            }
        }
        return joined ? Joined(routes: routes, ring: false) : nil
    }

    // MARK: Drawing

    /// The pieces to draw. Where routes run over the same track, it is drawn once.
    static func pieces(_ ways: [RailWay]) -> [(points: [CGPoint], ring: Bool)] {
        struct Laid { let way: Int, i: Int, at: CGPoint, direction: CGPoint }
        struct Cell: Hashable { let x: Int, y: Int }
        var laid: [Cell: [Laid]] = [:], out: [(points: [CGPoint], ring: Bool)] = []
        for (w, way) in ways.enumerated() {
            let n = way.points.count
            var run: [CGPoint] = [], whole = true
            func close() {
                if run.count > 1 { out.append((run, false)) }
                run = []
            }
            for (i, p) in way.points.enumerated() {
                let d = way.direction(i), x = Int((p.x / 8).rounded(.down)), y = Int((p.y / 8).rounded(.down))
                let there = (x - 1...x + 1).contains { cx in
                    (y - 1...y + 1).contains { cy in
                        (laid[Cell(x: cx, y: cy)] ?? []).contains { old in
                            let gap = abs(old.i - i)
                            guard old.way != w || (way.ring ? min(gap, n - gap) : gap) > 14 else { return false }
                            return old.at.distance(to: p) < 7 && abs(old.direction.x * d.y - old.direction.y * d.x) < 0.3
                        }
                    }
                }
                if there {
                    whole = false
                    if !run.isEmpty { run.append(p) }
                    close()
                    continue
                }
                if run.isEmpty, i > 0 { run.append(way.points[i - 1]) }
                run.append(p)
                laid[Cell(x: x, y: y), default: []].append(Laid(way: w, i: i, at: p, direction: d))
            }
            if whole {
                out.append((way.points, way.ring))
                run = []
            } else {
                if way.ring, !run.isEmpty { run.append(way.points[0]) }
                close()
            }
        }
        return out
    }
}

extension [CGPoint] {
    /// The same line, drawn from its other end.
    var backwards: [CGPoint] { Array(reversed()) }
}
