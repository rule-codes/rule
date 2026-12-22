internal import Lint

internal let manifestCanonicalSettingsTailFork: Swift::String = manifestCanonicalSettingsTail.replacing(
    "[.system, .binary, .plugin, .macro]",
    with: "[.system, .binary, .plugin, .macro, .test]"
)

internal let manifestCanonicalSettingsTailUpstreamConditions: Swift::Set<Swift::String> = [
    "target.type == .test",
    "[.test].contains(target.type)",
    "[.macro, .test].contains(target.type)",
    "[.test, .macro].contains(target.type)",
]

internal let manifestCanonicalSettingsTailUpstreamLoop: Swift::String = """
    for target in package.targets where target.type == .test {
        target.swiftSettings = (target.swiftSettings ?? []) + [
            .enableUpcomingFeature("ExistentialAny"),
        ]
    }

    """

internal let manifestCanonicalSettingsTailForkControls: [Lint.Rule.Control] = [
    .init(
        id: "canonical settings tail in fork own loop",
        source: "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTailFork,
        path: "Package.swift",
        expectation: .clean
    ),
    .init(
        id: "canonical settings tail in fork own and upstream loop",
        source: "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTailFork + "\n"
            + manifestCanonicalSettingsTailUpstreamLoop,
        path: "Package.swift",
        expectation: .clean
    ),
    .init(
        id: "canonical settings tail in fork upstream loop over libraries",
        source: "let package = Package(name: \"Fixture\")\n\n" + manifestCanonicalSettingsTailFork + "\n"
            + manifestCanonicalSettingsTailUpstreamLoop.replacing("target.type == .test", with: "target.type == .regular"),
        path: "Package.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "canonical settings tail in fork missing",
        source: "let package = Package(name: \"Fixture\")\n",
        path: "Package.swift",
        expectation: .findings(1)
    ),
]

internal func manifestSettingsLoopEnd(_ text: Swift::Substring) -> Swift::String.Index? {
    var depth = 0
    for index in text.indices {
        switch text[index] {
        case "{":
            depth += 1

        case "}":
            depth -= 1
            if depth == 0 { return text.index(after: index) }

        default:
            break
        }
    }
    return nil
}

internal func manifestSettingsLoops(_ tail: Swift::String) -> (own: Swift::String, upstream: Swift::String?)? {
    guard let end = manifestSettingsLoopEnd(tail[...]) else { return nil }
    let own = Swift::String(tail[..<end]) + "\n"
    let rest = tail[end...].drop(while: \.isWhitespace)
    guard !rest.isEmpty else { return (own, nil) }
    return (own, Swift::String(rest))
}

internal func manifestUpstreamTestLoopHolds(_ loop: Swift::String) -> Swift::Bool {
    let prefix = manifestCanonicalSettingsTailHead + " where "
    guard loop.hasPrefix(prefix), let open = loop.firstIndex(of: "{"),
        let end = manifestSettingsLoopEnd(loop[open...]),
        loop[end...].allSatisfy(\.isWhitespace)
    else { return false }
    let condition = loop[loop.index(loop.startIndex, offsetBy: prefix.count)..<open]
        .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    guard manifestCanonicalSettingsTailUpstreamConditions.contains(condition) else { return false }
    let body = Swift::String(loop[loop.index(after: open)..<loop.index(before: end)].filter { !$0.isWhitespace })
    let assignment = "target.swiftSettings=(target.swiftSettings??[])+["
    return body.hasPrefix(assignment) && body.hasSuffix("]")
        && !body.dropFirst(assignment.count).contains("target.")
        && !body.contains(";")
}

internal func manifestCanonicalSettingsTailHolds(_ tail: Swift::String?, fork: Swift::Bool) -> Swift::Bool {
    let tail = tail.map(manifestSettingsWithoutWarningBlocks)
    guard fork else {
        return manifestCanonicalSettingsTailNormalized(tail)
            == manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail)
    }
    guard let tail, let loops = manifestSettingsLoops(tail) else { return false }
    return manifestCanonicalSettingsTailNormalized(loops.own)
        == manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTailFork)
        && (loops.upstream.map(manifestUpstreamTestLoopHolds) ?? true)
}

internal func manifestCanonicalSettingsTailForkRewrite(_ text: Swift::String) -> Swift::String? {
    guard let head = text.range(of: manifestCanonicalSettingsTailHead) else {
        return Swift::String(text.reversed().drop(while: \.isWhitespace).reversed())
            + "\n\n" + manifestCanonicalSettingsTailFork
    }
    guard let loops = manifestSettingsLoops(Swift::String(text[head.lowerBound...])) else { return nil }
    guard let upstream = loops.upstream else {
        return Swift::String(text[..<head.lowerBound]) + manifestCanonicalSettingsTailFork
    }
    guard manifestUpstreamTestLoopHolds(upstream) else { return nil }
    let trimmed = Swift::String(upstream.reversed().drop(while: \.isWhitespace).reversed())
    return Swift::String(text[..<head.lowerBound]) + manifestCanonicalSettingsTailFork + "\n" + trimmed + "\n"
}
