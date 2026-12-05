import Foundation

// An error the screens show as it is.
struct BackendError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

func messageOf(_ error: Error) -> String {
    (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
}

// Percent-encodes a value for a URL path or query part (like encodeURIComponent).
func enc(_ s: String) -> String {
    s.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? s
}

private let isoFractional: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
}()
private let isoPlain = ISO8601DateFormatter()

func parseISO(_ s: String?) -> Date? {
    guard let s else { return nil }
    return isoFractional.date(from: s) ?? isoPlain.date(from: s)
}

// "3h", "2d", "just now" for lists.
func shortAge(_ date: Date?, now: Date = Date()) -> String {
    guard let date else { return "" }
    let seconds = max(0, Int(now.timeIntervalSince(date).rounded()))
    if seconds < 60 { return "just now" }
    let minutes = Int((Double(seconds) / 60).rounded())
    if minutes < 60 { return "\(minutes)m" }
    let hours = Int((Double(minutes) / 60).rounded())
    if hours < 24 { return "\(hours)h" }
    let days = Int((Double(hours) / 24).rounded())
    if days < 30 { return "\(days)d" }
    let months = Int((Double(days) / 30).rounded())
    if months < 12 { return "\(months)mo" }
    return "\(Int((Double(months) / 12).rounded()))y"
}

// "3h ago" for sentences.
func agoPhrase(_ date: Date?) -> String {
    let s = shortAge(date)
    return s.isEmpty || s == "just now" ? "just now" : "\(s) ago"
}
