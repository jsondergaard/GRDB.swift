#if FullFoundation || !canImport(FoundationEssentials)
import Foundation
#else
import FoundationEssentials
#endif

/// ISO 8601 dates as RFC 3339 writes them (`2001-02-03T04:05:06Z`), for the
/// `iso8601` date encoding and decoding strategies.
enum InternetDateTime {
    #if FullFoundation || !canImport(FoundationEssentials)
    // Assume this non-Sendable instance can be used from multiple threads concurrently.
    nonisolated(unsafe) private static let formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = .withInternetDateTime
        return formatter
    }()
    
    static func string(from date: Date) -> String {
        formatter.string(from: date)
    }
    
    static func date(from string: String) -> Date? {
        formatter.date(from: string)
    }
    #else
    static func string(from date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle())
    }
    
    static func date(from string: String) -> Date? {
        try? Date.ISO8601FormatStyle().parse(string)
    }
    #endif
}
