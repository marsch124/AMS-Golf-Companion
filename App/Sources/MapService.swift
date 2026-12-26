import Foundation
import GolfCore

/// Asks OpenStreetMap's question service where the holes of a course lie (since 0.5). There is no key and no
/// account: only the course's place, to about a hundred metres, goes there — never where the player stands.
enum MapService {
    enum Problem: Error, Equatable { case offline, busy, noAnswer, unreadable }

    /// One plain line for a problem.
    static func sentence(_ p: Problem) -> String {
        switch p {
        case .offline: "No internet right now, so the holes could not be fetched from \(MapHoles.service)."
        case .busy: "\(MapHoles.service)'s service is busy right now. Try again in a minute."
        case .noAnswer: "\(MapHoles.service)'s service did not answer. Try again later."
        case .unreadable: "\(MapHoles.service)'s service answered something the app could not read."
        }
    }

    /// Every hole and green drawn near a place. `sample` = an invented answer, never the internet (test runs);
    /// `pars` are then the pars its holes get, so they fit the course on the page.
    static func holes(near p: Spot, pars: [Int], sample: Bool) async throws -> MapHoles.Answer {
        if sample {
            try? await Task.sleep(nanoseconds: 300_000_000)
            switch LaunchArg.value("-map") {
            case "offline": throw Problem.offline
            case "busy": throw Problem.busy
            case "none": return MapHoles.Answer()
            default: break
            }
            guard let answer = MapHoles.read(MapHoles.Sample.answer(near: p, pars: pars)) else { throw Problem.unreadable }
            return answer
        }
        guard let question = MapHoles.question(near: p), let url = URL(string: MapHoles.address), url.scheme == "https", url.host == MapHoles.host else { throw Problem.unreadable }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // Everything but plain letters and digits is written as %xx: the question is one form field.
        var plain = CharacterSet.alphanumerics
        plain.insert(charactersIn: "-._~")
        request.httpBody = Data(("data=" + (question.addingPercentEncoding(withAllowedCharacters: plain) ?? "")).utf8)
        func problem(_ error: Error) -> Problem {
            if let p = error as? Problem { return p }
            guard let e = error as? URLError else { return .noAnswer }
            switch e.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .cannotFindHost, .dnsLookupFailed: return .offline
            default: return .noAnswer
            }
        }
        let bytes: URLSession.AsyncBytes, response: URLResponse
        do { (bytes, response) = try await session.bytes(for: request) } catch { throw problem(error) }
        guard let http = response as? HTTPURLResponse else { bytes.task.cancel(); throw Problem.noAnswer }
        switch http.statusCode {
        case 200:
            // Taken in as it comes and stopped the moment it is too long — never loaded whole first.
            guard http.expectedContentLength <= Int64(most) else { bytes.task.cancel(); throw Problem.unreadable }
            var data = Data()
            do {
                for try await byte in bytes {
                    data.append(byte)
                    if data.count > most { bytes.task.cancel(); throw Problem.unreadable }
                }
            } catch { throw problem(error) }
            // The service gave up half-way (out of time or room): busy, not "nothing is drawn here".
            if MapHoles.gaveUp(data) { throw Problem.busy }
            guard let answer = MapHoles.read(data) else { throw Problem.unreadable }
            return answer
        case 429, 503, 504: bytes.task.cancel(); throw Problem.busy
        default: bytes.task.cancel(); throw Problem.noAnswer
        }
    }

    /// The holes and greens of a few courses are some hundred thousand letters; anything far longer is not taken in.
    private static let most = 4_000_000

    /// Nothing is kept from one question to the next. It gives up when nothing has come for 30 seconds, and after
    /// 45 in all (the service itself stops working on a question at 25).
    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 30
        c.timeoutIntervalForResource = 45
        c.waitsForConnectivity = false
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c, delegate: StayHere(), delegateQueue: nil)
    }()

    /// An answer that sends the app on to another address is not followed.
    private final class StayHere: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}
