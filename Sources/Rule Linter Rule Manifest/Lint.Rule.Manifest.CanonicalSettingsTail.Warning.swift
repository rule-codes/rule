internal import Lint

internal func manifestSettingsWarningIssueNamed(_ comment: Swift::Substring) -> Swift::Bool {
    ["rule-codes/toolchain-issues#", "rule-codes/toolchain-issues/issues/"].contains { name in
        comment.ranges(of: name).contains { comment[$0.upperBound...].first?.isNumber == true }
    }
}

internal func manifestSettingsWarningCondition(_ condition: Swift::Substring) -> Swift::Bool {
    let condition = condition.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    func quoted(_ text: Swift::Substring) -> Swift::Bool {
        text.count > 2 && text.first == "\"" && text.last == "\"" && !text.dropFirst().dropLast().contains("\"")
    }
    if condition.hasPrefix("["), condition.hasSuffix("].contains(target.name)") {
        let names = condition.dropFirst().dropLast("].contains(target.name)".count)
            .split(separator: ",")
            .map { $0.drop(while: \.isWhitespace) }
        return !names.isEmpty && names.allSatisfy(quoted)
    }
    return condition.split(separator: "||", omittingEmptySubsequences: false).allSatisfy { term in
        let term = Swift::String(term).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let prefix = "target.name == "
        return term.hasPrefix(prefix) && quoted(term.dropFirst(prefix.count))
    }
}

internal func manifestSettingsWarningBody(_ body: Swift::Substring) -> Swift::Bool {
    let text = Swift::String(body.filter { !$0.isWhitespace })
    let opening = "target.swiftSettings=(target.swiftSettings??[])+[.treatWarning(\""
    guard text.hasPrefix(opening) else { return false }
    let rest = text.dropFirst(opening.count)
    let group = rest.prefix { $0 != "\"" }
    let closing = rest.dropFirst(group.count)
    return !group.isEmpty && group.allSatisfy { $0.isLetter || $0.isNumber }
        && (closing == "\",as:.warning)]" || closing == "\",as:.warning),]")
}

internal func manifestSettingsWarningBlockEnd(_ text: Swift::Substring) -> Swift::String.Index? {
    var rest = text.drop(while: \.isWhitespace)
    var comment = ""
    while rest.hasPrefix("//") {
        let line = rest.prefix { !$0.isNewline }
        comment += line + "\n"
        rest = rest.dropFirst(line.count).dropFirst().drop { $0 == " " || $0 == "\t" }
    }
    let prefix = manifestCanonicalSettingsTailHead + " where "
    guard manifestSettingsWarningIssueNamed(comment[...]), rest.hasPrefix(prefix),
        let open = rest.firstIndex(of: "{"),
        let end = manifestSettingsLoopEnd(rest[open...]),
        manifestSettingsWarningCondition(rest[rest.index(rest.startIndex, offsetBy: prefix.count)..<open]),
        manifestSettingsWarningBody(rest[rest.index(after: open)..<rest.index(before: end)])
    else { return nil }
    return end
}

internal func manifestSettingsWarningBlocksOnly(_ text: Swift::Substring) -> Swift::Bool {
    var rest = text
    while !rest.allSatisfy(\.isWhitespace) {
        guard let end = manifestSettingsWarningBlockEnd(rest) else { return false }
        rest = rest[end...]
    }
    return true
}

internal func manifestSettingsWithoutWarningBlocks(_ tail: Swift::String) -> Swift::String {
    var position = tail.startIndex
    while let end = manifestSettingsLoopEnd(tail[position...]) {
        if manifestSettingsWarningBlocksOnly(tail[end...]) { return Swift::String(tail[..<end]) + "\n" }
        position = end
    }
    return tail
}

private let manifestSettingsWarningExample: Swift::String = """
    // rule-codes/toolchain-issues#104: an import a macro expansion uses is reported as unused.
    for target in package.targets where target.name == "Fixture" {
        target.swiftSettings = (target.swiftSettings ?? []) + [.treatWarning("UnusedImportAccess", as: .warning)]
    }

    """

internal func manifestCanonicalSettingsTailWarningControls(after tail: Swift::String) -> [Lint.Rule.Control] {
    let manifest = "let package = Package(name: \"Fixture\")\n\n" + tail + "\n"
    return [
        .init(
            id: "canonical settings tail then a warning block that names its issue",
            source: manifest + manifestSettingsWarningExample,
            path: "Package.swift",
            expectation: .clean
        ),
        .init(
            id: "canonical settings tail then a warning block without an issue",
            source: manifest + manifestSettingsWarningExample.replacing("rule-codes/toolchain-issues#104", with: "a bug"),
            path: "Package.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "canonical settings tail then a block that sets more than one warning",
            source: manifest
                + manifestSettingsWarningExample.replacing(
                    "as: .warning)]",
                    with: "as: .warning), .define(\"EXTRA\")]"
                ),
            path: "Package.swift",
            expectation: .findings(1)
        ),
    ]
}
