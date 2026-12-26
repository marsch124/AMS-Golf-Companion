import Foundation

// Where a hole lies on the map (since 0.3). Pure sums: metres between two places, the direction from one to the
// other, and how the map's camera must stand to show a whole hole. No map, no screen — each one tested.

public enum Geo {
    /// The Earth's mean radius in metres.
    static let earth = 6_371_000.0

    /// Metres between two places, as the crow flies.
    public static func metres(_ a: Spot, _ b: Spot) -> Double {
        let la1 = a.lat * .pi / 180, la2 = b.lat * .pi / 180
        let dLat = la2 - la1, dLon = (b.lon - a.lon) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(la1) * cos(la2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earth * asin(min(1, sqrt(h)))
    }

    /// The compass direction from `a` to `b`: 0 = north, 90 = east, always 0 ..< 360.
    public static func bearing(_ a: Spot, _ b: Spot) -> Double {
        let la1 = a.lat * .pi / 180, la2 = b.lat * .pi / 180, dLon = (b.lon - a.lon) * .pi / 180
        let y = sin(dLon) * cos(la2), x = cos(la1) * sin(la2) - sin(la1) * cos(la2) * cos(dLon)
        return turn(atan2(y, x) * 180 / .pi)
    }

    /// Any angle brought into 0 ..< 360.
    public static func turn(_ degrees: Double) -> Double {
        let d = degrees.truncatingRemainder(dividingBy: 360)
        return d < 0 ? d + 360 : d
    }

    /// The place `east` and `north` metres away from `from` (small distances: a golf course).
    static func moved(_ from: Spot, east: Double, north: Double) -> Spot {
        Spot(lat: from.lat + north / earth * 180 / .pi, lon: from.lon + east / (earth * cos(from.lat * .pi / 180)) * 180 / .pi)
    }
    /// How far east and north of `from` a place lies, in metres (small distances).
    static func offset(_ p: Spot, from: Spot) -> (east: Double, north: Double) {
        ((p.lon - from.lon) * .pi / 180 * earth * cos(from.lat * .pi / 180), (p.lat - from.lat) * .pi / 180 * earth)
    }

    /// "148 m" — whole metres.
    public static func text(metres: Double) -> String { "\(Int(metres.rounded())) m" }

    /// Is the place inside a closed shape (given point by point round it; the first point need not come again)?
    public static func inside(_ p: Spot, _ shape: [Spot]) -> Bool {
        guard shape.count >= 3 else { return false }
        var isIn = false
        var j = shape.count - 1
        for i in shape.indices {
            let a = shape[i], b = shape[j]
            if (a.lat > p.lat) != (b.lat > p.lat), p.lon < (b.lon - a.lon) * (p.lat - a.lat) / (b.lat - a.lat) + a.lon { isIn.toggle() }
            j = i
        }
        return isIn
    }

    /// The middle of a closed shape: the centre of its area. nil when it has fewer than three points or no area.
    public static func middle(of shape: [Spot]) -> Spot? {
        guard shape.count >= 3, let first = shape.first else { return nil }
        let pts = shape.map { offset($0, from: first) }
        var area = 0.0, cx = 0.0, cy = 0.0
        for i in pts.indices {
            let a = pts[i], b = pts[(i + 1) % pts.count]
            let cross = a.east * b.north - b.east * a.north
            area += cross; cx += (a.east + b.east) * cross; cy += (a.north + b.north) * cross
        }
        guard abs(area) > 1 else { return nil }
        return moved(first, east: cx / (3 * area), north: cy / (3 * area))
    }

    /// Metres from a place to the nearest point of a shape's edge.
    static func metresToEdge(_ p: Spot, _ shape: [Spot]) -> Double {
        guard shape.count >= 2 else { return shape.first.map { metres(p, $0) } ?? .infinity }
        var least = Double.infinity
        for i in shape.indices {
            let a = offset(shape[i], from: p), b = offset(shape[(i + 1) % shape.count], from: p)
            let dx = b.east - a.east, dy = b.north - a.north, len = dx * dx + dy * dy
            let t = len == 0 ? 0 : max(0, min(1, -(a.east * dx + a.north * dy) / len))
            least = min(least, ((a.east + t * dx) * (a.east + t * dx) + (a.north + t * dy) * (a.north + t * dy)).squareRoot())
        }
        return least
    }
}

/// How far it is to the front and to the back of a green whose edge is known (since 0.5).
public enum GreenEnds {
    /// Along the straight line from where the player stands to the middle of the green: the metres to where that
    /// line first meets the green's edge (the front) and to where it leaves it again (the back).
    /// nil when the edge is not known, when the player stands on the green, or when the line does not cross it
    /// the way a green is crossed (the middle must lie between the two).
    public static func frontBack(here: Spot, green: Spot, shape: [Spot]) -> (front: Double, back: Double)? {
        guard shape.count >= 3, !Geo.inside(here, shape) else { return nil }
        let g = Geo.offset(green, from: here)
        let whole = (g.east * g.east + g.north * g.north).squareRoot()
        guard whole > 1 else { return nil }
        let ux = g.east / whole, uy = g.north / whole
        var hits: [Double] = []
        for i in shape.indices {
            let a = Geo.offset(shape[i], from: here), b = Geo.offset(shape[(i + 1) % shape.count], from: here)
            let ex = b.east - a.east, ey = b.north - a.north
            let det = ex * uy - ey * ux
            guard abs(det) > 1e-9 else { continue }
            // here + t·u = a + s·e
            let t = (ex * a.north - ey * a.east) / det, s = (ux * a.north - uy * a.east) / det
            if t > 0, s >= 0, s <= 1 { hits.append(t) }
        }
        guard let front = hits.min(), let back = hits.max(), back - front > 1, front <= whole + 0.5, back >= whole - 0.5 else { return nil }
        return (front, back)
    }
}

/// One hole as a line on the map: the tee, the points where it turns, the green.
public struct HoleLine: Equatable, Sendable {
    /// Tee first, green last.
    public let points: [Spot]
    /// The green's edge, when the hole has one (drawn round the green, and the front and the back are measured to it).
    public let greenShape: [Spot]
    public var tee: Spot { points[0] }
    public var green: Spot { points[points.count - 1] }

    /// nil when the hole has no tee or no green on the map yet.
    public init?(_ hole: Hole) {
        guard let tee = hole.tee, let green = hole.green, tee.isValid, green.isValid, tee != green else { return nil }
        points = [tee] + HoleLine.inOrder(hole.bends.filter(\.isValid), tee: tee, green: green) + [green]
        // An edge only counts when the green lies inside it: after the green was moved by hand it does not.
        let shape = hole.greenShape.filter(\.isValid)
        greenShape = shape.count >= 3 && Geo.inside(green, shape) ? shape : []
    }

    /// The bends in playing order, whatever order they were tapped in: sorted by how far along the way from tee
    /// to green they lie.
    public static func inOrder(_ bends: [Spot], tee: Spot, green: Spot) -> [Spot] {
        let axis = Geo.bearing(tee, green) * .pi / 180
        func along(_ p: Spot) -> Double { let o = Geo.offset(p, from: tee); return o.east * sin(axis) + o.north * cos(axis) }
        return bends.sorted { along($0) < along($1) }
    }

    /// Metres along the line, from the tee over the bends to the green.
    public var metres: Double { zip(points, points.dropFirst()).reduce(0) { $0 + Geo.metres($1.0, $1.1) } }

    public enum Way: Sendable {
        /// The tee on the left, the green on the right (the card on the hole screen).
        case sideways
        /// The tee at the bottom, the green at the top (the whole screen).
        case up
    }
    /// Where the map's camera stands to show the whole hole.
    public struct Camera: Equatable, Sendable {
        /// The middle of the picture.
        public var centre: Spot
        /// Metres from the camera straight down to the ground.
        public var distance: Double
        /// The compass direction at the top of the picture.
        public var heading: Double
    }

    /// How much of the picture's long side the hole fills, and the least ground a picture shows across the hole.
    static let fill = 0.78, leastAcross = 90.0
    /// Apple's map camera sees 30° from top to bottom: at `distance` metres above the ground the picture is
    /// distance × 2 × tan(15°) metres high.
    static let groundPerDistance = 2 * tan(15.0 * .pi / 180)

    /// The camera for a picture `aspect` times as wide as it is high.
    public func camera(_ way: Way, aspect: Double) -> Camera {
        let axisDegrees = Geo.bearing(tee, green), axis = axisDegrees * .pi / 180
        // Every point as "metres along the way to the green" and "metres to the right of it".
        var alongs: [Double] = [], acrosses: [Double] = []
        for p in points {
            let o = Geo.offset(p, from: tee)
            alongs.append(o.east * sin(axis) + o.north * cos(axis))
            acrosses.append(o.east * cos(axis) - o.north * sin(axis))
        }
        let alongSpan = alongs.max()! - alongs.min()!, acrossSpan = acrosses.max()! - acrosses.min()!
        let alongMid = (alongs.max()! + alongs.min()!) / 2, acrossMid = (acrosses.max()! + acrosses.min()!) / 2
        let centre = Geo.moved(tee, east: alongMid * sin(axis) + acrossMid * cos(axis), north: alongMid * cos(axis) - acrossMid * sin(axis))
        let ratio = max(0.2, min(5, aspect))
        let long = alongSpan / HoleLine.fill, short = max(HoleLine.leastAcross, acrossSpan / 0.6)
        // The picture's height in metres on the ground.
        let height = way == .sideways ? max(short, long / ratio) : max(long, short / ratio)
        return Camera(centre: centre, distance: height / HoleLine.groundPerDistance,
                      heading: Geo.turn(way == .sideways ? axisDegrees - 90 : axisDegrees))
    }
}

public extension Course {
    /// How many holes have their tee and green on the map.
    var holesPlaced: Int { holes.filter { HoleLine($0) != nil }.count }
    /// "Placed: 5 of 18 holes" — nil when none is.
    var placedLine: String? { holesPlaced == 0 ? nil : "On the map: \(holesPlaced) of \(holeCount) holes" }
    /// "© OpenStreetMap contributors" — nil when every place was set by hand.
    var creditLine: String? { layoutCredit.isEmpty ? nil : "Tee and green: © \(layoutCredit)" }
}

/// The line that says how far it is from where the player stands to the green.
public enum GreenDistance {
    /// Farther than this from the green, the player is not on this hole.
    public static let farthest = 1500.0
    /// Where the phone thinks it is may be this many metres off before the line says "about".
    public static let sure = 15.0
    /// A position that may be farther off than this is of no use: the line goes on finding (the first seconds,
    /// indoors, "Precise Location" off).
    public static let useless = 100.0
    public static func usable(accuracy: Double) -> Bool { accuracy >= 0 && accuracy <= useless }
    /// A position older than this many seconds is where the player was, not where they stand.
    public static let tooOld = 30.0
    /// Is a new position worth showing? The phone sends one every second, also while the player stands still: only
    /// a step of two metres, or a position that became good (or rough), changes the line.
    public static func isNews(from old: (here: Spot, accuracy: Double)?, to here: Spot, accuracy: Double) -> Bool {
        guard let old else { return true }
        return Geo.metres(old.here, here) >= 2 || (old.accuracy > sure) != (accuracy > sure)
    }

    /// "148 m to the middle of the green", "About 150 m to the middle of the green" when the position is rough,
    /// "You are not at this hole" from far away. With the green's edge (`shape`, since 0.5) and a good position:
    /// "Front 139 · Middle 148 · Back 157 m".
    public static func line(here: Spot, green: Spot, accuracy: Double? = nil, shape: [Spot] = []) -> String {
        let metres = Geo.metres(here, green)
        guard metres <= farthest else { return "You are not at this hole" }
        if let accuracy, accuracy > sure {
            // A rough position: the nearest ten, and the word "about". Front and back would only pretend.
            return "About \(Geo.text(metres: (metres / 10).rounded() * 10)) to the middle of the green"
        }
        if let ends = GreenEnds.frontBack(here: here, green: green, shape: shape) {
            let middle = Int(metres.rounded())
            // Never out of order after rounding.
            let front = min(middle, Int(ends.front.rounded())), back = max(middle, Int(ends.back.rounded()))
            return "Front \(front) · Middle \(middle) · Back \(back) m"
        }
        return "\(Geo.text(metres: metres)) to the middle of the green"
    }
}
