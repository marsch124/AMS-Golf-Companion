import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import ImageIO
import Vision
import GolfCore
#if os(iOS)
import VisionKit
#endif

/// How often the editor's page was filled from elsewhere. One object for the editor's life, so a photo that is
/// still being read can tell that the page is no longer the one it was started on.
final class PageFills { var count = 0 }

/// "Read the card from a photo" in the course editor (orange): takes or chooses a photo of the paper card and fills
/// the hole rows, so he only checks and presses Save. It saves nothing itself, and Cancel throws it all away.
/// The words are found by Apple's own text recognition on this device; the photo is not kept.
struct CardPhotoSection: View {
    @Binding var course: Course
    @Binding var holes: [Hole]
    @Binding var teeID: String
    let isNew: Bool
    /// Counts the times the page was filled from elsewhere (a course from the internet).
    var fills: PageFills?
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme

    @State private var asking = false
    @State private var choosingPhoto = false
    @State private var choosingFile = false
    @State private var scanning = false
    @State private var picked: PhotosPickerItem?
    @State private var busy = false
    @State private var said: String?
    /// The rows of metres that are no tee's name, and which one he chose for a tee.
    @State private var openRows: [CardReading.MetresRow] = []
    @State private var openTees: Set<String> = []
    @State private var chosen: [String: CardReading.MetresRow] = [:]
    @State private var sampleShown = false

    var body: some View {
        VStack(spacing: Theme.gap) {
            Button {
                // A number still being typed is handed over first; left open it would overwrite what is read.
                Keyboard.endEditing()
                asking = true
            } label: { Label("Read the card from a photo", systemImage: "doc.viewfinder") }
                .buttonStyle(TintButtonStyle(colour: Theme.courses))
                .disabled(busy)
                .accessibilityIdentifier("editor-read-card")
                .confirmationDialog("Read the card from a photo", isPresented: $asking, titleVisibility: .visible) {
                    #if os(iOS)
                    if VNDocumentCameraViewController.isSupported { Button("Take a photo") { scanning = true } }
                    #endif
                    Button("Choose a photo") { choosingPhoto = true }
                    #if os(macOS)
                    Button("Choose a file") { choosingFile = true }
                    #endif
                    Button("Cancel", role: .cancel) {}
                } message: { Text("The photo is read on this device and is not kept.") }

            if busy {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Reading the card…").font(.subheadline)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("editor-reading")
            } else if let said {
                Card(wash: Theme.courses) {
                    Text(said).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.courses, scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("editor-read-result")
                if !openRows.isEmpty {
                    ForEach(course.tees.filter { openTees.contains($0.id) }) { tee in rowMenu(tee) }
                }
            }
        }
        .photosPicker(isPresented: $choosingPhoto, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil   // so the same photo can be chosen again
            read {
                guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
                return CardPhoto.image(data).map { [$0] }
            }
        }
        #if os(macOS)
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.image]) { result in
            read {
                guard case .success(let url) = result else { return nil }
                let open = url.startAccessingSecurityScopedResource()
                defer { if open { url.stopAccessingSecurityScopedResource() } }
                return (try? Data(contentsOf: url)).flatMap(CardPhoto.image).map { [$0] }
            }
        }
        #else
        .fullScreenCover(isPresented: $scanning) {
            CardCamera { result in
                scanning = false
                switch result {
                case .pages(let pages): read { pages }
                case .cancelled: break
                case .failed: show("The camera could not be used. Allow it for this app in the Settings app, or choose a photo.")
                }
            }
            .ignoresSafeArea()
        }
        #endif
        .onAppear {
            // An invented reading for the screen test: no camera, no photo.
            // (Not again after the page was filled from the internet: this section is then made anew.)
            if store.isTestRun, !sampleShown, (fills?.count ?? 0) == 0, LaunchArg.value("-readCard") == "sample" { sampleShown = true; use(.sample) }
        }
    }

    /// Which printed row is this tee? Asked, never picked for him.
    private func rowMenu(_ tee: Tee) -> some View {
        Card {
            HStack(spacing: 8) {
                Text("Metres row for \(tee.name.isEmpty ? "the tee" : tee.name)").font(.subheadline)
                Spacer(minLength: 4)
                Menu {
                    ForEach(openRows) { r in Button(r.shown) { choose(r, for: tee) } }
                } label: { Text(chosen[tee.id]?.shown ?? "Choose").font(.subheadline.weight(.semibold)) }
                #if os(macOS)
                .menuStyle(.borderlessButton)
                .foregroundStyle(Theme.ink(Theme.courses, scheme))
                #endif
                .fixedSize()
                .accessibilityIdentifier("editor-read-row-\(tee.name)")
            }
        }
    }

    private func choose(_ row: CardReading.MetresRow, for tee: Tee) {
        Keyboard.endEditing()
        holes = CardReading.fill(holes, count: course.holeCount, teeID: tee.id, from: row, instead: chosen[tee.id])
        chosen[tee.id] = row
        teeID = tee.id
    }

    /// Gets the pages, reads them away from the screen, then fills the rows. nil = the photo could not be opened.
    private func read(_ pages: @escaping @Sendable () async -> [CGImage]?) {
        guard !busy else { return }
        busy = true
        let before = fills?.count
        Task { @MainActor in
            let reading = await Task.detached(priority: .userInitiated) { () -> CardReading? in
                guard let images = await pages(), !images.isEmpty else { return nil }
                return CardPhoto.read(images)
            }.value
            // The page was filled from the internet while this photo was read: it is dropped, never written over
            // the new numbers (the editor has taken this section's line away too).
            guard fills?.count == before else { return }
            busy = false
            if let reading { use(reading) } else { show("This photo could not be opened. Choose another one.") }
        }
    }

    private func show(_ text: String) { said = text; openRows = []; openTees = []; chosen = [:] }

    private func use(_ reading: CardReading) {
        Keyboard.endEditing()
        var more = ""
        if let n = reading.holeCount, !reading.isEmpty, n != course.holeCount {
            // A course he already has keeps its number of holes: that is his to change.
            if isNew { course.holeCount = n; more = " The course is set to \(n) holes, like the card." }
            else { more = " The card has \(n) holes; this course stays at \(course.holeCount)." }
        }
        let filled = reading.fill(holes, count: course.holeCount, tees: course.tees)
        holes = filled.holes
        show(filled.sentence + more)
        openRows = reading.rows.filter { !filled.rowOfTee.values.contains($0.id) }
        openTees = Set(course.tees.map(\.id)).subtracting(filled.rowOfTee.keys)
        // Show the metres that came in, not a tee that got none.
        if filled.rowOfTee[teeID] == nil, let t = course.tees.first(where: { filled.rowOfTee[$0.id] != nil }) { teeID = t.id }
    }
}

/// From a photo to words, on this device only.
enum CardPhoto {
    /// Upright, and no larger than the recogniser needs (a 48-megapixel photo would only be slow).
    static func image(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4000,
        ] as CFDictionary)
    }

    static func read(_ pages: [CGImage]) -> CardReading {
        // A wide card is often photographed with the phone upright: when nothing is read, the photo is turned.
        // The first turn that reads the whole card is taken; else the turn that read the most numbers.
        var best = CardReading(), most = 0
        for way in [CGImagePropertyOrientation.up, .right, .left, .down] {
            let r = CardReader.read(pages: pages.map { words($0, way) })
            if let n = r.holeCount, r.par.count == n, r.index.count == n { return r }
            let count = r.par.count + r.index.count + r.rows.reduce(0) { $0 + $1.metres.count }
            if count > most { best = r; most = count }
        }
        return best
    }

    private static func words(_ image: CGImage, _ way: CGImagePropertyOrientation) -> [CardWord] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Numbers and names, not sentences: a "correction" could only change a number.
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US", "sv-SE"]
        try? VNImageRequestHandler(cgImage: image, orientation: way, options: [:]).perform([request])
        return (request.results ?? []).flatMap { found -> [CardWord] in
            guard let line = found.topCandidates(1).first else { return [] }
            // One line may hold several columns: each word gets its own box. Vision measures from the bottom left.
            return line.string.split(separator: " ").compactMap { word in
                guard let box = try? line.boundingBox(for: word.startIndex..<word.endIndex)?.boundingBox else { return nil }
                return CardWord(String(word), x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)
            }
        }
    }
}

#if os(iOS)
/// Apple's document camera: finds the card's edges and gives a straightened page.
private struct CardCamera: UIViewControllerRepresentable {
    enum Result { case pages([CGImage]), cancelled, failed }
    let done: (Result) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(done) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let c = VNDocumentCameraViewController(); c.delegate = context.coordinator; return c
    }
    func updateUIViewController(_ c: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let done: (Result) -> Void
        init(_ done: @escaping (Result) -> Void) { self.done = done }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            // Front and back are one card; more than four pages are not.
            let pages = (0..<min(4, scan.pageCount)).compactMap { i -> CGImage? in
                let page = scan.imageOfPage(at: i)
                if page.imageOrientation == .up { return page.cgImage }
                return UIGraphicsImageRenderer(size: page.size).image { _ in page.draw(at: .zero) }.cgImage
            }
            done(.pages(pages))
        }
        func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) { done(.cancelled) }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError error: Error) { done(.failed) }
    }
}
#endif
