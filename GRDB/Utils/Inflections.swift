#if FullFoundation || !canImport(FoundationEssentials)
import Foundation
#else
import FoundationEssentials
#endif

extension String {
    /// "player" -> "Player"
    var uppercasingFirstCharacter: String {
        guard let first else {
            return self
        }
        return String(first).uppercased() + dropFirst()
    }
    
    /// "player" -> "players"
    /// "players" -> "players"
    var pluralized: String {
        Inflections.default.pluralize(self)
    }
    
    /// "player" -> "player"
    /// "players" -> "player"
    var singularized: String {
        Inflections.default.singularize(self)
    }
    
    /// "bar" -> "bar"
    /// "foo12" -> "foo"
    var digitlessRadical: String {
        String(prefix(upTo: Inflections.endIndexOfDigitlessRadical(self)))
    }
}

/// A type that controls GRDB string inflections.
///
/// - note: [**🔥 EXPERIMENTAL**](https://github.com/groue/GRDB.swift/blob/master/README.md#what-are-experimental-features)
public struct Inflections: Sendable {
    #if FullFoundation || !canImport(FoundationEssentials)
    /// The options of an inflection pattern.
    public typealias PatternOptions = NSRegularExpression.Options
    #else
    /// The options of an inflection pattern, as `NSRegularExpression.Options`
    /// has them where full Foundation is.
    public struct PatternOptions: OptionSet, Sendable {
        public let rawValue: UInt
        
        public init(rawValue: UInt) {
            self.rawValue = rawValue
        }
        
        public static let caseInsensitive = PatternOptions(rawValue: 1 << 0)
    }
    #endif
    
    private var pluralizeRules: [(InflectionPattern, String)] = []
    private var singularizeRules: [(InflectionPattern, String)] = []
    private var uncountablesRegularExpressions: [String: InflectionPattern] = [:]
    
    // For testability
    var uncountables: Set<String> {
        Set(uncountablesRegularExpressions.keys)
    }
    
    // MARK: - Initialization
    
    public init() {
    }
    
    // MARK: - Configuration
    
    /// Appends a pluralization rule.
    ///
    ///     var inflections = Inflections()
    ///     inflections.plural("$", "s")
    ///     inflections.pluralize("player") // "players"
    ///
    /// - parameters:
    ///     - pattern: A regular expression pattern.
    ///     - options: Regular expression options (defaults to
    ///       `[.caseInsensitive]`).
    ///     - template: A replacement template string.
    public mutating func plural(
        _ pattern: String,
        options: PatternOptions = [.caseInsensitive],
        _ template: String)
    {
        let reg = InflectionPattern(pattern, options: options)
        pluralizeRules.append((reg, template))
    }
    
    /// Appends a singularization rule.
    ///
    ///     var inflections = Inflections()
    ///     inflections.singular("s$", "")
    ///     inflections.singularize("players") // "player"
    ///
    /// - parameters:
    ///     - pattern: A regular expression pattern.
    ///     - options: Regular expression options (defaults to
    ///       `[.caseInsensitive]`).
    ///     - template: A replacement template string.
    public mutating func singular(
        _ pattern: String,
        options: PatternOptions = [.caseInsensitive],
        _ template: String)
    {
        let reg = InflectionPattern(pattern, options: options)
        singularizeRules.append((reg, template))
    }
    
    /// Appends uncountable words.
    ///
    ///     var inflections = Inflections()
    ///     inflections.plural("$", "s")
    ///     inflections.uncountableWords(["foo"])
    ///     inflections.pluralize("foo") // "foo"
    ///     inflections.pluralize("bar") // "bars"
    public mutating func uncountableWords(_ words: [String]) {
        for word in words {
            uncountableWord(word)
        }
    }
    
    /// Appends an irregular singular/plural pair.
    ///
    ///     var inflections = Inflections()
    ///     inflections.plural("$", "s")
    ///     inflections.irregularSuffix("man", "men")
    ///     inflections.pluralize("man")      // "men"
    ///     inflections.singularizes("women") // "woman"
    ///
    /// - parameters:
    ///     - singular: The singular form.
    ///     - plural: The plural form.
    public mutating func irregularSuffix(_ singular: String, _ plural: String) {
        let s0 = singular.first!
        let srest = singular.dropFirst()
        
        let p0 = plural.first!
        let prest = plural.dropFirst()
        
        if s0.uppercased() == p0.uppercased() {
            self.plural("(\(s0))\(srest)$", options: [.caseInsensitive], "$1\(prest)")
            self.plural("(\(p0))\(prest)$", options: [.caseInsensitive], "$1\(prest)")
            
            self.singular("(\(s0))\(srest)$", options: [.caseInsensitive], "$1\(srest)")
            self.singular("(\(p0))\(prest)$", options: [.caseInsensitive], "$1\(srest)")
        } else {
            self.plural("\(s0.uppercased())(?i)\(srest)$", options: [], p0.uppercased() + prest)
            self.plural("\(s0.lowercased())(?i)\(srest)$", options: [], p0.lowercased() + prest)
            self.plural("\(p0.uppercased())(?i)\(prest)$", options: [], p0.uppercased() + prest)
            self.plural("\(p0.lowercased())(?i)\(prest)$", options: [], p0.lowercased() + prest)
            
            self.singular("\(s0.uppercased())(?i)\(srest)$", options: [], s0.uppercased() + srest)
            self.singular("\(s0.lowercased())(?i)\(srest)$", options: [], s0.lowercased() + srest)
            self.singular("\(p0.uppercased())(?i)\(prest)$", options: [], s0.uppercased() + srest)
            self.singular("\(p0.lowercased())(?i)\(prest)$", options: [], s0.lowercased() + srest)
        }
    }
    
    // MARK: - Inflections
    
    /// Returns a pluralized string.
    ///
    ///     Inflections.default.pluralize("player") // "players"
    public func pluralize(_ string: String) -> String {
        inflectString(string, with: pluralizeRules)
    }
    
    /// Returns a singularized string.
    public func singularize(_ string: String) -> String {
        inflectString(string, with: singularizeRules)
    }
    
    // MARK: - Utils
    
    /// Appends an uncountable word.
    ///
    ///     var inflections = Inflections()
    ///     inflections.plural("$", "s")
    ///     inflections.uncountableWord("foo")
    ///     inflections.pluralize("foo") // "foo"
    ///     inflections.pluralize("bar") // "bars"
    private mutating func uncountableWord(_ word: String) {
        let escWord = InflectionPattern.escaped(word)
        uncountablesRegularExpressions[word] = InflectionPattern("\\b\(escWord)\\Z", options: [.caseInsensitive])
    }
    
    private func isUncountable(_ string: String) -> Bool {
        uncountablesRegularExpressions.values.contains { $0.firstMatch(in: string) != nil }
    }
    
    private func inflectString(_ string: String, with rules: [(InflectionPattern, String)]) -> String {
        let indexOfLastWord = Inflections.startIndexOfLastWord(string)
        let endIndexOfDigitlessRadical = Inflections.endIndexOfDigitlessRadical(string)
        let lastWord = String(string[indexOfLastWord..<endIndexOfDigitlessRadical])
        if isUncountable(lastWord) {
            return string
        }
        return """
            \(string.prefix(upTo: indexOfLastWord))\
            \(inflectWord(lastWord, with: rules))\
            \(string.suffix(from: endIndexOfDigitlessRadical))
            """
    }
    
    private func inflectWord(_ string: String, with rules: [(InflectionPattern, String)]) -> String {
        if string.isEmpty {
            return string
        }
        for (reg, template) in rules.reversed() {
            if let result = reg.replacingMatches(in: string, withTemplate: template) {
                return result
            }
        }
        return string
    }
    
    /// startIndexOfLastWord("foo")     -> "foo"
    /// startIndexOfLastWord("foo bar") -> "bar"
    /// startIndexOfLastWord("foo_bar") -> "bar"
    /// startIndexOfLastWord("fooBar")  -> "Bar"
    static func startIndexOfLastWord(_ string: String) -> String.Index {
        let index1: String.Index? = wordBoundaryReg.firstMatch(in: string)?.lowerBound
        let index2: String.Index? = underscoreBoundaryReg.firstMatch(in: string).map { string.index(after: $0.lowerBound) }
        let index3: String.Index? = caseBoundaryReg.firstMatch(in: string).map { string.index(after: $0.lowerBound) }
        
        return [index1, index2, index3].compactMap { $0 }.max() ?? string.startIndex
    }
    
    /// "bar" -> "bar"
    /// "foo12" -> "foo"
    static func endIndexOfDigitlessRadical(_ string: String) -> String.Index {
        let digits: ClosedRange<Character> = "0"..."9"
        return string                               // "foo12"
            .reversed()                             // "21oof"
            .prefix(while: { digits.contains($0) }) // "21"
            .endIndex                               // reversed(foo^12)
            .base                                   // foo^12
    }
    
    private static let wordBoundaryReg = InflectionPattern("\\b\\w+$", options: [])
    private static let underscoreBoundaryReg = InflectionPattern("_[^_]+$", options: [])
    private static let caseBoundaryReg = InflectionPattern("[^A-Z][A-Z]+[a-z1-9]+$", options: [])
}

/// A regular expression of an inflection rule: NSRegularExpression with full
/// Foundation, Swift's Regex otherwise, read as NSRegularExpression reads it.
/// Unchecked: both are immutable once made, but Regex's `AnyRegexOutput`
/// type is not marked Sendable.
private struct InflectionPattern: @unchecked Sendable {
    #if FullFoundation || !canImport(FoundationEssentials)
    private let regex: NSRegularExpression
    
    init(_ pattern: String, options: Inflections.PatternOptions) {
        regex = try! NSRegularExpression(pattern: pattern, options: options)
    }
    
    static func escaped(_ word: String) -> String {
        NSRegularExpression.escapedPattern(for: word)
    }
    
    func firstMatch(in string: String) -> Range<String.Index>? {
        regex.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)).flatMap { Range($0.range, in: string) }
    }
    
    /// The string with every match replaced, or nil when nothing matches.
    func replacingMatches(in string: String, withTemplate template: String) -> String? {
        let result = NSMutableString(string: string)
        let count = regex.replaceMatches(in: result, range: NSRange(string.startIndex..., in: string), withTemplate: template)
        return count > 0 ? String(result) : nil
    }
    #else
    private let regex: Regex<AnyRegexOutput>
    
    init(_ pattern: String, options: Inflections.PatternOptions) {
        // ICU's simple word boundaries, as NSRegularExpression has them.
        let regex = try! Regex(pattern).wordBoundaryKind(.simple)
        self.regex = options.contains(.caseInsensitive) ? regex.ignoresCase() : regex
    }
    
    /// The word with the characters a pattern treats specially escaped.
    static func escaped(_ word: String) -> String {
        word.reduce(into: "") { escaped, character in
            if "\\^$.|?*+()[]{}".contains(character) { escaped.append("\\") }
            escaped.append(character)
        }
    }
    
    func firstMatch(in string: String) -> Range<String.Index>? {
        string.firstMatch(of: regex)?.range
    }
    
    /// The string with every match replaced, or nil when nothing matches.
    /// In the template, `$n` is the n-th group and a backslash escapes the
    /// next character, as in an NSRegularExpression template.
    func replacingMatches(in string: String, withTemplate template: String) -> String? {
        let matches = string.matches(of: regex)
        guard !matches.isEmpty else { return nil }
        var result = ""
        var rest = string.startIndex
        for match in matches {
            result += string[rest..<match.range.lowerBound]
            result += Self.expand(template, match)
            rest = match.range.upperBound
        }
        return result + string[rest...]
    }
    
    private static func expand(_ template: String, _ match: Regex<AnyRegexOutput>.Match) -> String {
        var result = ""
        var characters = template[...]
        while let character = characters.popFirst() {
            switch character {
            case "\\":
                if let escaped = characters.popFirst() { result.append(escaped) }
            case "$" where characters.first?.isASCII == true && characters.first?.isNumber == true:
                let digits = characters.prefix { $0.isASCII && $0.isNumber }
                characters = characters.dropFirst(digits.count)
                if let group = Int(digits), group < match.output.count, let text = match.output[group].substring {
                    result += text
                }
            default:
                result.append(character)
            }
        }
        return result
    }
    #endif
}
