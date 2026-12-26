import SwiftUI
import MapKit
import GolfCore

/// "Place the holes" (orange): where each hole of a course lies, tapped on Apple's satellite picture — the middle of
/// the tee, then the middle of the green, then any bend. The hole screen then shows the hole's picture and the
/// metres to the green. Cancel and Save.
struct PlaceHolesScreen: View {
    let courseID: String
    /// The hole to begin with (from the hole screen); else the first hole that is not on the map yet.
    var startAt: Int?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var net = Net.shared
    /// The course's holes as they are being placed; nothing is kept before Save.
    @State private var holes: [Hole] = []
    /// As they were when the page opened: Save writes only the holes that were changed here, and Cancel asks
    /// first when there is something to lose.
    @State private var started: [Hole] = []
    @State private var leaving = false
    @State private var number = 1
    @State private var position: MapCameraPosition = .automatic
    @State private var search = ""
    @State private var finding = false
    @State private var findProblem: String?
    @State private var ready = false
    /// A tap waits a moment before it counts: two quick taps are the map's "look closer", not two places.
    @State private var waitingTap: Task<Void, Never>?
    @FocusState private var searching: Bool

    private var current: Hole? { holes.first { $0.number == number } }
    private var placed: Int { holes.filter { HoleLine($0) != nil }.count }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(spacing: Theme.gap) {
                        TextField("Name of the course or the place", text: $search)
                            .textFieldStyle(.roundedBorder)
                            .focused($searching)
                            .submitLabel(.search)
                            .onSubmit { find() }
                            .accessibilityIdentifier("place-search")
                        Button { find() } label: { Label("Find", systemImage: "magnifyingglass").padding(.horizontal, 10) }
                            .buttonStyle(TintButtonStyle(colour: Theme.courses, height: 36))
                            .fixedSize()
                            .disabled(finding || search.trimmingCharacters(in: .whitespaces).isEmpty)
                            .accessibilityIdentifier("place-find")
                    }
                    if finding {
                        Text("Looking for the place…").font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("place-finding")
                    } else if let findProblem {
                        Text(findProblem).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                            .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("place-problem")
                    }
                    // What the next tap does — always on the screen, in the part's colour.
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(number)")
                            .font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Theme.courses, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(instruction).font(.headline).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("place-instruction")
                            Text("On the map: \(placed) of \(holes.count) holes").font(.subheadline).foregroundStyle(.secondary)
                                .accessibilityIdentifier("place-count")
                        }
                    }
                    if net.offline {
                        Label("No internet: the picture may stay empty.", systemImage: "wifi.slash")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.storage, scheme))
                            .accessibilityIdentifier("place-offline")
                    }
                }
                .padding(Theme.edge)
                .background(Theme.page)

                MapReader { proxy in
                    Map(position: $position) {
                        ForEach(holes.filter { $0.number != number }) { h in
                            if let line = HoleLine(h) {
                                MapPolyline(coordinates: line.points.map(\.coordinate))
                                    .stroke(.white.opacity(0.6), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                                Annotation("Hole \(h.number)", coordinate: line.tee.coordinate) { numberDot(h.number, strong: false) }
                                    .annotationTitles(.hidden)
                            }
                        }
                        if let h = current {
                            let points = [h.tee].compactMap { $0 } + HoleLine.inOrder(h.bends, tee: h.tee ?? Spot(lat: 0, lon: 0), green: h.green ?? h.tee ?? Spot(lat: 0, lon: 0)) + [h.green].compactMap { $0 }
                            if points.count > 1 {
                                MapPolyline(coordinates: points.map(\.coordinate))
                                    .stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                            }
                            if let tee = h.tee {
                                Annotation("Tee", coordinate: tee.coordinate, anchor: .bottom) { end("Tee") }.annotationTitles(.hidden)
                            }
                            if let green = h.green {
                                Annotation("Green", coordinate: green.coordinate, anchor: .bottom) { end("Green") }.annotationTitles(.hidden)
                            }
                            ForEach(Array(h.bends.enumerated()), id: \.offset) { _, bend in
                                Annotation("Bend", coordinate: bend.coordinate) {
                                    Circle().fill(.white).frame(width: 10, height: 10).overlay(Circle().stroke(Theme.courses, lineWidth: 2))
                                        .allowsHitTesting(false)
                                }
                                .annotationTitles(.hidden)
                            }
                        }
                    }
                    .mapStyle(.imagery(elevation: .flat))
                    // Beside the map's own gestures (moving, pinching), not instead of them.
                    .simultaneousGesture(SpatialTapGesture(coordinateSpace: .local).onEnded { tap in
                        searching = false
                        if waitingTap != nil {
                            // The second of two quick taps: the map zooms in, nothing is placed.
                            waitingTap?.cancel(); waitingTap = nil
                        } else if let c = proxy.convert(tap.location, from: .local) {
                            waitingTap = Task {
                                try? await Task.sleep(nanoseconds: 300_000_000)
                                guard !Task.isCancelled else { return }
                                waitingTap = nil
                                tapped(Spot(c))
                            }
                        }
                    })
                    .accessibilityIdentifier("place-map")
                }

                HStack(spacing: Theme.gap) {
                    Button { step(-1) } label: { Label("Hole \(neighbour(-1))", systemImage: "chevron.left") }
                        .buttonStyle(TintButtonStyle(colour: Theme.courses, height: 50))
                        .accessibilityIdentifier("place-previous")
                    Button { undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                        .buttonStyle(TintButtonStyle(colour: Theme.courses, height: 50))
                        .disabled(!canUndo).opacity(canUndo ? 1 : 0.45)
                        .accessibilityHint("Takes the last tap on this hole away")
                        .accessibilityIdentifier("place-undo")
                    Button { step(1) } label: {
                        HStack(spacing: 5) { Text("Hole \(neighbour(1))"); Image(systemName: "chevron.right") }
                    }
                    .buttonStyle(MainButtonStyle(colour: Theme.courses))
                    .accessibilityIdentifier("place-next")
                }
                .padding(Theme.edge)
                .background(Theme.page)
            }
            .navigationTitle("Place the holes")
            .inlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if touched.isEmpty { dismiss() } else { leaving = true } }
                        .keyboardShortcut(.cancelAction).accessibilityIdentifier("place-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if store.savePlaces(course: courseID, touched) || store.notSaved == nil { dismiss() }
                    }
                    .fontWeight(.semibold).accessibilityIdentifier("place-save")
                }
            }
        }
        .tint(Theme.courses)
        .macSheet(width: 720, height: 620)
        // An alert, not a list of choices: both answers must be on the screen (a list hides its "cancel" on iPhone).
        .alert("Leave without saving?", isPresented: $leaving) {
            Button("Leave without saving", role: .destructive) { dismiss() }
            Button("Go on placing", role: .cancel) {}
        } message: {
            Text("The places you tapped on this page are not kept.")
        }
        .interactiveDismissDisabled()
        .notSavedAlert()
        .screenID("place-screen")
        .onAppear { begin() }
    }

    /// The holes whose place was changed on this page.
    private var touched: [Hole] {
        holes.filter { h in
            guard let was = started.first(where: { $0.number == h.number }) else { return true }
            return was.tee != h.tee || was.green != h.green || was.bends != h.bends
        }
    }

    // MARK: What a tap does

    private var instruction: String {
        guard let h = current else { return "This course has no holes yet. Type them in \"Change this course\" first." }
        if h.tee == nil { return "Hole \(number): tap the middle of the tee" }
        if h.green == nil { return "Hole \(number): now tap the middle of the green" }
        return "Hole \(number) is on the map. Tap where it bends, or go on to hole \(neighbour(1))."
    }

    private func tapped(_ spot: Spot) {
        guard let i = holes.firstIndex(where: { $0.number == number }), spot.isValid else { return }
        if holes[i].tee == nil { holes[i].tee = spot }
        else if holes[i].green == nil { holes[i].green = spot }
        else { holes[i].bends.append(spot) }
    }

    private var canUndo: Bool { current.map { $0.tee != nil || $0.green != nil || !$0.bends.isEmpty } ?? false }
    /// The last tap on this hole is taken back: a bend, then the green, then the tee.
    private func undo() {
        guard let i = holes.firstIndex(where: { $0.number == number }) else { return }
        if !holes[i].bends.isEmpty { holes[i].bends.removeLast() }
        else if holes[i].green != nil { holes[i].green = nil }
        else { holes[i].tee = nil }
    }

    /// The hole before or after this one, round the course.
    private func neighbour(_ by: Int) -> Int {
        guard !holes.isEmpty else { return number }
        let numbers = holes.map(\.number)
        let i = numbers.firstIndex(of: number) ?? 0
        return numbers[(i + by + numbers.count) % numbers.count]
    }
    private func step(_ by: Int) {
        number = neighbour(by)
        // A hole that is on the map already is shown whole; for one that is not, the picture stays where it is —
        // the next tee lies near the last green.
        if let h = current, let line = HoleLine(h) { show(line) }
    }

    // MARK: Where the picture looks

    private func begin() {
        guard !ready else { return }
        ready = true
        guard let course = store.data.course(courseID) else { return }
        holes = course.sortedHoles
        started = holes
        number = startAt.flatMap { n in holes.first { $0.number == n }?.number }
            ?? holes.first { HoleLine($0) == nil }?.number ?? holes.first?.number ?? 1
        search = [course.name, course.place].filter { !$0.isEmpty }.joined(separator: ", ")
        if let h = current, let line = HoleLine(h) { show(line) }
        else if let any = holes.compactMap({ HoleLine($0) }).first { show(any, wide: true) }
        // Not in a test run: nothing is asked of Apple's map there.
        else if !store.isTestRun { find() }
    }

    /// The camera on one hole, north at the top (the way a map is read while placing).
    private func show(_ line: HoleLine, wide: Bool = false) {
        let c = line.camera(.up, aspect: 1)
        position = .camera(MapCamera(centerCoordinate: c.centre.coordinate, distance: c.distance * (wide ? 3 : 1.5), heading: 0, pitch: 0))
    }

    /// Looks the typed name up on Apple's map and moves the picture there. The name goes to Apple, as in Maps.
    private func find() {
        let text = search.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !finding else { return }
        finding = true; findProblem = nil; searching = false
        Task {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = text
            let found = try? await MKLocalSearch(request: request).start()
            finding = false
            if let item = found?.mapItems.first {
                position = .camera(MapCamera(centerCoordinate: item.location.coordinate, distance: 2500, heading: 0, pitch: 0))
            } else {
                findProblem = "\"\(text)\" was not found — or there is no internet right now. Try the name of the town, or move the picture there yourself."
            }
        }
    }

    // MARK: Marks on the picture

    private func end(_ word: String) -> some View {
        VStack(spacing: 2) {
            MapWord(text: word)
            Circle().fill(.white).frame(width: 8, height: 8)
        }
        // A tap on a mark is a tap on the picture under it.
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func numberDot(_ n: Int, strong: Bool) -> some View {
        Text("\(n)").font(.caption.weight(.bold)).foregroundStyle(.white)
            .frame(minWidth: 22, minHeight: 22)
            .background(Theme.courses.opacity(strong ? 1 : 0.85), in: Circle())
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
