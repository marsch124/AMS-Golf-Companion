import SwiftUI
import MapKit
import Network
import GolfCore

// The picture of a hole (since 0.3): Apple's satellite picture with the way from tee to green as a white line.
// On the hole screen it is a card (tee on the left, green on the right); a tap shows it over the whole screen
// (tee at the bottom), where it can be moved and pinched.

extension Spot {
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
    init(_ c: CLLocationCoordinate2D) { self.init(lat: c.latitude, lon: c.longitude) }
}

/// A word on the picture: white on dark, readable on grass, sand and water.
struct MapWord: View {
    var text: String
    var symbol: String?
    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.caption.weight(.bold)).accessibilityHidden(true) }
            Text(text).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(.black.opacity(0.62), in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

/// The satellite picture of one hole with its line, the words "Tee" and "Green", and — when asked — the blue dot
/// where the player stands.
struct HoleMap: View {
    let line: HoleLine
    var way: HoleLine.Way
    /// The whole-screen picture can be moved and pinched; the card cannot.
    var interactive = false
    var showsPlayer = false
    /// Counts up to put the camera back on the whole hole.
    var reset = 0
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        GeometryReader { geo in
            Map(position: $position, interactionModes: interactive ? [.pan, .zoom, .rotate] : []) {
                MapPolyline(coordinates: line.points.map(\.coordinate))
                    .stroke(.white, style: StrokeStyle(lineWidth: interactive ? 4 : 3, lineCap: .round, lineJoin: .round))
                // The green's edge, where it is known: front and back are measured to this ring.
                if line.greenShape.count >= 3 {
                    MapPolygon(coordinates: line.greenShape.map(\.coordinate))
                        .foregroundStyle(.clear)
                        .stroke(.white, lineWidth: interactive ? 2 : 1.5)
                }
                Annotation("Tee", coordinate: line.tee.coordinate, anchor: .bottom) { end("Tee") }
                    .annotationTitles(.hidden)
                Annotation("Green", coordinate: line.green.coordinate, anchor: .bottom) { end("Green") }
                    .annotationTitles(.hidden)
                if showsPlayer {
                    if let f = Whereabouts.testFraction {
                        // Pictures: a dot on the way, where the real blue dot would be.
                        Annotation("You", coordinate: HoleMap.along(line, f).coordinate) {
                            Circle().fill(.blue).frame(width: 14, height: 14).overlay(Circle().stroke(.white, lineWidth: 3))
                        }
                        .annotationTitles(.hidden)
                    } else {
                        UserAnnotation()
                    }
                }
            }
            .mapStyle(.imagery(elevation: .flat))
            .mapControlVisibility(.hidden)
            .onChange(of: geo.size, initial: true) { _, size in frame(size) }
            .onChange(of: line) { _, _ in frame(geo.size) }
            .onChange(of: reset) { _, _ in frame(geo.size) }
        }
    }

    /// The word above a small white dot that sits on the end of the line.
    private func end(_ word: String) -> some View {
        VStack(spacing: 2) {
            MapWord(text: word)
            Circle().fill(.white).frame(width: 8, height: 8)
        }
        .accessibilityHidden(true)
    }

    private func frame(_ size: CGSize) {
        guard size.width > 10, size.height > 10 else { return }
        let c = line.camera(way, aspect: size.width / size.height)
        position = .camera(MapCamera(centerCoordinate: c.centre.coordinate, distance: c.distance, heading: c.heading, pitch: 0))
    }

    /// The place a part of the way from tee to green, as the crow flies (pictures only).
    static func along(_ line: HoleLine, _ fraction: Double) -> Spot {
        Spot(lat: line.tee.lat + (line.green.lat - line.tee.lat) * fraction, lon: line.tee.lon + (line.green.lon - line.tee.lon) * fraction)
    }
}

/// "148 m to the middle of the green" on a hole's picture — or the button that switches it on.
/// iPhone and iPad only: a Mac does not go round the course.
struct DistancePill: View {
    let line: HoleLine
    @ObservedObject private var where_ = Whereabouts.shared

    var body: some View {
        if Whereabouts.canShow {
            Group {
                switch where_.mode {
                case .off:
                    Button { where_.turnOn() } label: { MapWord(text: "Show my distance", symbol: "location.fill") }
                        .buttonStyle(.plain)
                        .accessibilityHint("Asks whether the app may know where you stand, then shows the metres to the green")
                case .asking:
                    MapWord(text: "Waiting for your answer…", symbol: "location.fill")
                case .refused:
                    Button { openSettings() } label: { MapWord(text: "Location is off: allow it in Settings", symbol: "location.slash.fill") }
                        .buttonStyle(.plain)
                case .rough:
                    Button { openSettings() } label: { MapWord(text: "Switch on Precise Location in Settings", symbol: "location.slash.fill") }
                        .buttonStyle(.plain)
                case .on:
                    MapWord(text: text, symbol: "location.fill")
                }
            }
            .accessibilityIdentifier("hole-distance")
        }
    }

    private var text: String {
        if let f = Whereabouts.testFraction { return GreenDistance.line(here: HoleMap.along(line, f), green: line.green, shape: line.greenShape) }
        guard let here = where_.here else { return "Finding where you stand…" }
        return GreenDistance.line(here: here, green: line.green, accuracy: where_.accuracy, shape: line.greenShape)
    }

    private func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        #endif
    }
}

/// Whether this device has internet — a satellite picture that was not loaded before cannot load without it.
@MainActor
final class Net: ObservableObject {
    static let shared = Net()
    @Published private(set) var offline = false
    private let monitor = NWPathMonitor()
    private init() {
        // For pictures and tests of the word: `-demo -offline`.
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-offline"), args.contains("-demo") || args.contains("-uiTesting") { offline = true; return }
        monitor.pathUpdateHandler = { [weak self] path in
            let off = path.status != .satisfied
            Task { @MainActor in if let self, self.offline != off { self.offline = off } }
        }
        monitor.start(queue: DispatchQueue(label: "net", qos: .utility))
    }
}

/// On a satellite picture while there is no internet: why it may be empty. Nothing is shown with internet.
/// Two words only: at the bottom right it must stay clear of Apple's "Legal" at the bottom left.
struct OfflineWord: View {
    @ObservedObject private var net = Net.shared
    var body: some View {
        if net.offline {
            MapWord(text: "No internet", symbol: "wifi.slash")
                .accessibilityLabel("No internet: the picture may stay empty")
                .allowsHitTesting(false)
                .accessibilityIdentifier("map-offline")
        }
    }
}

/// The card on the hole screen: the hole from the side, as high as the room that is left. A tap shows it bigger.
struct HoleMapCard: View {
    let number: Int
    let line: HoleLine
    var open: () -> Void
    @ObservedObject private var where_ = Whereabouts.shared

    var body: some View {
        ZStack(alignment: .top) {
            HoleMap(line: line, way: .sideways, showsPlayer: where_.mode == .on)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            // The whole picture is the button; the words on it lie above.
            Button(action: open) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel("Picture of hole \(number)")
                .accessibilityHint("Shows it bigger")
                .accessibilityIdentifier("hole-map")
            HStack(alignment: .top) {
                DistancePill(line: line)
                Spacer(minLength: 4)
                MapWord(text: "Bigger", symbol: "arrow.up.left.and.arrow.down.right")
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .padding(6)
            // Bottom right: Apple's mark and "Legal" sit at the bottom left of a map, on iPhone and on the Mac.
            OfflineWord().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(6)
        }
        .frame(minHeight: 130, maxHeight: 400)
        .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .onAppear { where_.watch(true) }
        .onDisappear { where_.watch(false) }
    }
}

/// What the whole-screen picture is given.
struct HolePicture: Identifiable {
    let number: Int
    /// "Par 4 · Index 4 · 361 m"
    let facts: String
    let line: HoleLine
    let note: String
    /// "Tee and green: © OpenStreetMap contributors" — nil when the places were set by hand.
    let credit: String?
    var id: Int { number }
}

/// One hole over the whole screen: tee at the bottom, green at the top. It can be moved and pinched.
struct HoleMapBig: View {
    let picture: HolePicture
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var where_ = Whereabouts.shared
    @State private var reset = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // What the hole is, above the picture — so the picture begins under the bar and the green at its
                // top is never hidden by it.
                Text(picture.facts).font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Theme.edge).padding(.vertical, 6)
                    .background(Theme.page)
                    .accessibilityIdentifier("holemap-facts")
                ZStack(alignment: .topLeading) {
                    HoleMap(line: picture.line, way: .up, interactive: true, showsPlayer: where_.mode == .on, reset: reset)
                        .accessibilityIdentifier("holemap-picture")
                    DistancePill(line: picture.line).padding(6)
                    OfflineWord().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(6)
                }
                .clipped()
                VStack(alignment: .leading, spacing: 6) {
                    if !picture.note.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "note.text").foregroundStyle(Theme.play).accessibilityHidden(true)
                            Text(picture.note).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: Theme.gap) {
                        Button { reset += 1 } label: { Label("Whole hole", systemImage: "arrow.down.right.and.arrow.up.left") }
                            .buttonStyle(TintButtonStyle(colour: Theme.play, height: 40))
                            .accessibilityIdentifier("holemap-whole")
                        if Whereabouts.canShow, where_.mode != .off, Whereabouts.testFraction == nil {
                            Button { where_.turnOff() } label: { Label("Hide my distance", systemImage: "location.slash.fill") }
                                .buttonStyle(TintButtonStyle(colour: Theme.play, height: 40))
                                .accessibilityIdentifier("holemap-hide-distance")
                        }
                    }
                    Text("Move and pinch the picture to look closer." + (picture.credit.map { " " + $0 + "." } ?? ""))
                        .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("holemap-credit")
                }
                .padding(Theme.edge)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.page)
            }
            .navigationTitle("Hole \(picture.number)")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.semibold).keyboardShortcut(.cancelAction).accessibilityIdentifier("holemap-done")
                }
            }
        }
        .tint(Theme.play)
        .macSheet(width: 560, height: 620)
        .screenID("holemap-screen")
        .onAppear { where_.watch(true) }
        .onDisappear { where_.watch(false) }
    }
}

extension View {
    /// Over the whole screen on iPhone and iPad; a sheet on the Mac (a Mac has no "whole screen" page).
    func bigPage<Item: Identifiable, Content: View>(item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Content) -> some View {
        #if os(iOS)
        return fullScreenCover(item: item, content: content)
        #else
        return sheet(item: item, content: content)
        #endif
    }
    func bigPage<Content: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) -> some View {
        #if os(iOS)
        return fullScreenCover(isPresented: isPresented, content: content)
        #else
        return sheet(isPresented: isPresented, content: content)
        #endif
    }
}

/// The player's own note for one hole of a course: a box where Enter makes a new line. Cancel and Save.
struct HoleNoteSheet: View {
    let courseID: String
    let number: Int
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var ready = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.gap) {
                TextEditor(text: $text)
                    .font(.body)
                    .focused($focused)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .background(Theme.cardBack, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                    .frame(minHeight: 140)
                    .accessibilityIdentifier("holenote-text")
                Text("Where to aim, which club, what to keep away from. It shows every time you play hole \(number)\(courseName.isEmpty ? "" : " at \(courseName)"). An empty box removes the note.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.leading, 4).fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.edge)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Theme.page)
            .navigationTitle("Note for hole \(number)")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("holenote-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if store.setHoleNote(course: courseID, hole: number, text) { dismiss() }
                        else if store.notSaved == nil { dismiss() }      // the course is gone: nothing to keep the note on
                    }
                    .fontWeight(.semibold).accessibilityIdentifier("holenote-save")
                }
            }
        }
        .tint(Theme.play)
        .macSheet(height: 360)
        .notSavedAlert()
        .onAppear {
            guard !ready else { return }
            ready = true
            text = store.data.course(courseID)?.hole(number)?.note ?? ""
            focused = true
        }
    }

    private var courseName: String { store.data.course(courseID)?.name ?? "" }
}
