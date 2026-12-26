extension Rule.Repository {
    public enum Name {}
}

extension Rule.Repository.Name {
    public static let longest = 200

    public static let devices: Swift.Set<Swift.String> = Swift.Set(
        ["CON", "PRN", "AUX", "NUL"] + (1...9).flatMap { ["COM\($0)", "LPT\($0)"] }
    )

    public static func refusal(_ component: Swift.Substring) -> Swift.String? {
        if let character = component.first(where: { "<>:\"\\|?*".contains($0) }) { return "`\(component)` has `\(character)`" }
        if component.hasSuffix(" ") { return "`\(component)` ends in a space" }
        if component.hasSuffix(".") { return "`\(component)` ends in a dot" }
        let stem = component.prefix { $0 != "." }.uppercased()
        return devices.contains(stem) ? "`\(component)` is the reserved device name \(stem)" : nil
    }
}

extension Rule.Repository.Name {
    public static let languages: Swift.Set<Swift.String> = [
        "swift", "c", "cpp", "objc", "js", "javascript", "typescript", "python", "rust", "go", "kotlin", "java",
    ]

    public static let publications: Swift.Set<Swift.String> = ["meta-threads", "amazon-cloudwatch-logs", "google-sheets"]

    private static let singulars: Swift.Set<Swift.String> = ["windows", "dns", "dtls", "tls", "sts", "sqs", "kms", "ses"]

    private static func words(_ name: Swift.String) -> [Swift.String] {
        name.lowercased().split(separator: "-").map(Swift.String.init)
    }

    public static func namespace(_ name: Swift.String) -> Swift.String? {
        stem(of: name, before: "-publications")
    }

    public static func vendor(_ name: Swift.String) -> Swift.String? {
        stem(of: name, before: "-api")
    }

    private static func stem(of name: Swift.String, before suffix: Swift.String) -> Swift.String? {
        let name = name.lowercased()
        guard name.hasSuffix(suffix), name.count > suffix.count else { return nil }
        return Swift.String(name.dropLast(suffix.count))
    }

    public static func isFormed(_ name: Swift.String) -> Swift.Bool {
        !name.isEmpty
            && name.split(separator: "-", omittingEmptySubsequences: false).allSatisfy { word in
                !word.isEmpty && word.utf8.allSatisfy { (UInt8(ascii: "a")...UInt8(ascii: "z")).contains($0) || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }
            }
    }

    public static func language(_ name: Swift.String) -> Swift.String? {
        words(name).first { languages.contains($0) }
    }

    public static func plural(_ name: Swift.String) -> Swift.String? {
        let words = words(name)
        guard let last = words.last, last.count > 2, last.hasSuffix("s"), !singulars.contains(last),
            !(last == "extensions" && words.count > 1), namespace(name) == nil, !publications.contains(name.lowercased()),
            !["ss", "us", "is", "ics", "ys", "ous"].contains(where: { last.hasSuffix($0) })
        else { return nil }
        return last
    }
}
