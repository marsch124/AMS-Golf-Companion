import Foundation
import GolfCore

// A course from the internet (since 0.4): the key of the course service, and the two questions the app asks it.
// What is sent: the words typed into the search (or the id of the course tapped) and the key — to
// api.golfcourseapi.com, over https, and nowhere else. No round, no handicap, no position, no name.
// 🚨 The key is never in this repository and never inside the app as built: it is a small text file in the app's
//    own folder (in iCloud, so every device has it), written by "Course search" in Settings.

/// The key of the course search: one line of text in "Course search key.txt" in the app's folder.
enum CourseKeyFile {
    static let fileName = "Course search key.txt"
    /// What a look for the key finds. `coming` = iCloud has the file, but it is not on this device yet.
    enum Found: Equatable { case key(String), none, coming }

    /// One touch of the file at a time, never on the screen's thread (iCloud may take its time).
    private static let queue = DispatchQueue(label: "com.schabbauer.AMSGolfCompanion.courseKey", qos: .userInitiated)

    static func read(in home: URL) async -> Found {
        await withCheckedContinuation { c in queue.async { c.resume(returning: readNow(home)) } }
    }

    /// Writes the key (read back before it counts); nil removes the file. False when it could not be done.
    static func write(_ key: String?, in home: URL) async -> Bool {
        await withCheckedContinuation { c in queue.async { c.resume(returning: writeNow(key, home)) } }
    }

    /// The app's folder is the one in iCloud (not the one on this device only, used when iCloud is off).
    static func inCloud(_ home: URL) -> Bool { home.path.contains("Mobile Documents") }

    private static func readNow(_ home: URL) -> Found {
        let fm = FileManager.default
        let url = home.appendingPathComponent(fileName)
        let cloud = inCloud(home)
        func onDevice() -> Bool {
            guard fm.fileExists(atPath: url.path) else { return false }
            // Asked of a NEW address each time: one address keeps the answer it gave before, and the wait below
            // would never see the file arrive.
            let fresh = URL(fileURLWithPath: url.path)
            guard cloud, let status = (try? fresh.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus else { return true }
            return status == .current
        }
        if !onDevice() {
            // In iCloud but not here: asked for, and waited for a few seconds (it is a file of one line).
            let standIn = home.appendingPathComponent("." + fileName + ".icloud")
            guard cloud, fm.fileExists(atPath: url.path) || fm.fileExists(atPath: standIn.path) else { return .none }
            try? fm.startDownloadingUbiquitousItem(at: url)
            let until = Date().addingTimeInterval(6)
            while !onDevice() {
                if Date() > until { return .coming }
                Thread.sleep(forTimeInterval: 0.3)
            }
        }
        var raw: Data?
        let err = coordinate(url, writing: false) { raw = try? Data(contentsOf: $0) }
        guard err == nil, let raw else { return cloud ? .coming : .none }
        guard raw.count <= 1000, let text = String(data: raw, encoding: .utf8), let key = CourseSearch.key(text) else { return .none }
        return .key(key)
    }

    private static func writeNow(_ key: String?, _ home: URL) -> Bool {
        let fm = FileManager.default
        let url = home.appendingPathComponent(fileName)
        try? fm.createDirectory(at: home, withIntermediateDirectories: true)
        var ok = false
        if let key {
            guard let clean = CourseSearch.key(key) else { return false }
            let err = coordinate(url, writing: true) { u in
                guard (try? Data(clean.utf8).write(to: u, options: .atomic)) != nil else { return }
                ok = (try? Data(contentsOf: u)) == Data(clean.utf8)
            }
            return err == nil && ok
        }
        guard fm.fileExists(atPath: url.path) else { return true }
        let err = coordinate(url, writing: true) { u in ok = (try? fm.removeItem(at: u)) != nil }
        return err == nil && ok
    }

    /// One coordinated read or write, given up after 10 seconds (iCloud not answering must not hold the page).
    private static func coordinate(_ url: URL, writing: Bool, _ body: (URL) -> Void) -> NSError? {
        let c = NSFileCoordinator(filePresenter: nil)
        let giveUp = DispatchWorkItem { c.cancel() }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 10, execute: giveUp)
        var err: NSError?
        if writing { c.coordinate(writingItemAt: url, options: .forReplacing, error: &err, byAccessor: body) }
        else { c.coordinate(readingItemAt: url, options: [.withoutChanges], error: &err, byAccessor: body) }
        giveUp.cancel()
        return err
    }
}

/// Where the answers come from: the service on the internet, or — in the app's own test runs — invented ones.
enum CourseService {
    enum Problem: Error, Equatable {
        case offline
        /// The service did not answer, or with an error of its own (the number, when it gave one).
        case noAnswer(Int?)
        case keyRefused
        case usedUp
        /// The course tapped is not there any more.
        case gone
        case unreadable
        /// More than the app takes in one answer.
        case tooLong
    }

    /// What a problem reads as on the page.
    static func sentence(_ p: Problem) -> String {
        switch p {
        case .offline: "No internet. The course search needs it."
        case .noAnswer(let code): "The course service did not answer\(code.map { " (error \($0))" } ?? ""). Try again in a moment."
        case .keyRefused: "The course service did not accept the key. Set the key again."
        case .usedUp: "Today's \(CourseSearch.perDay) questions are used up (each search is one, each course opened is one). Try again tomorrow."
        case .gone: "This course is not at the service any more. Search again."
        case .unreadable: "The answer of the course service could not be read. Try again later."
        case .tooLong: "The course service found too much for one answer. Type more of the name."
        }
    }

    /// The courses for the words typed. `sample` = an invented answer, never the internet (test runs).
    static func search(_ words: String, key: String, sample: Bool) async throws -> [CourseSearch.Found] {
        if sample {
            try await pretend()
            return try read { try CourseSearch.readSearch(CourseSearch.Sample.search(words)) }
        }
        var parts = URLComponents()
        parts.scheme = "https"; parts.host = CourseSearch.host; parts.path = "/v1/search"
        parts.queryItems = [URLQueryItem(name: "search_query", value: words)]
        guard let url = parts.url else { throw Problem.unreadable }
        let raw = try await ask(url, key: key)
        return try read { try CourseSearch.readSearch(raw) }
    }

    /// One course with its tees and holes.
    static func course(_ id: String, key: String, sample: Bool) async throws -> CourseSearch.Detail {
        guard CourseSearch.isID(id) else { throw Problem.gone }
        if sample {
            try await pretend()
            guard let raw = CourseSearch.Sample.course(id) else { throw Problem.gone }
            return try read { try CourseSearch.readCourse(raw) }
        }
        var parts = URLComponents()
        parts.scheme = "https"; parts.host = CourseSearch.host; parts.path = "/v1/courses/" + id
        guard let url = parts.url else { throw Problem.unreadable }
        let raw: Data
        // One course is never "too much": an answer that long is not a course.
        do { raw = try await ask(url, key: key) } catch Problem.tooLong { throw Problem.unreadable }
        return try read { try CourseSearch.readCourse(raw) }
    }

    private static func read<T>(_ body: () throws -> T) throws -> T {
        do { return try body() } catch { throw Problem.unreadable }
    }

    /// Test runs: `-find used|offline|refused|down` shows that problem instead of an answer.
    private static func pretend() async throws {
        try? await Task.sleep(nanoseconds: 200_000_000)
        switch LaunchArg.value("-find") {
        case "used": throw Problem.usedUp
        case "offline": throw Problem.offline
        case "refused": throw Problem.keyRefused
        case "down": throw Problem.noAnswer(503)
        default: break
        }
    }

    /// A course is a few thousand letters, a list of thirty a few more; anything far longer is not taken in.
    private static let most = 2_000_000

    /// Nothing is kept from one question to the next: no cookies, no cache. A question gives up when nothing has
    /// come for 15 seconds, and after 25 in all.
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 15
        c.timeoutIntervalForResource = 25
        c.waitsForConnectivity = false
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c, delegate: StayHere(), delegateQueue: nil)
    }()

    /// The key goes to the service's own address only: an answer that sends the app on to another address is not followed.
    private final class StayHere: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    private static func ask(_ url: URL, key: String) async throws -> Data {
        guard url.scheme == "https", url.host == CourseSearch.host else { throw Problem.unreadable }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        func problem(_ error: Error) -> Problem {
            if let p = error as? Problem { return p }
            guard let e = error as? URLError else { return .noAnswer(nil) }
            switch e.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .cannotFindHost, .dnsLookupFailed:
                return .offline
            default: return .noAnswer(nil)
            }
        }
        let bytes: URLSession.AsyncBytes, response: URLResponse
        do { (bytes, response) = try await session.bytes(for: request) } catch { throw problem(error) }
        guard let http = response as? HTTPURLResponse else { bytes.task.cancel(); throw Problem.noAnswer(nil) }
        switch http.statusCode {
        case 200:
            // The answer is taken in as it comes and stopped the moment it is too long — never loaded whole first.
            guard http.expectedContentLength <= Int64(most) else { bytes.task.cancel(); throw Problem.tooLong }
            var data = Data()
            data.reserveCapacity(max(0, min(most, Int(http.expectedContentLength))))
            do {
                for try await byte in bytes {
                    data.append(byte)
                    if data.count > most { bytes.task.cancel(); throw Problem.tooLong }
                }
            } catch { throw problem(error) }
            return data
        case 401, 403: bytes.task.cancel(); throw Problem.keyRefused
        case 404: bytes.task.cancel(); throw Problem.gone
        case 429: bytes.task.cancel(); throw Problem.usedUp
        default: bytes.task.cancel(); throw Problem.noAnswer(http.statusCode)
        }
    }
}
