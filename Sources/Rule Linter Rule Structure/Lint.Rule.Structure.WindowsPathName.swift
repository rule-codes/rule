internal import Cardinal
public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// A name under `Sources/` or `Tests/` that Git on Windows cannot check out.
    ///
    /// Windows refuses a name with any of `< > : " | ? *`, a name that ends in a space or a dot, and a reserved
    /// device name (CON, PRN, AUX, NUL, COM1–9, LPT1–9) with or without an extension, whatever its case.
    public static let `windows path name` = Lint.Rule(
        id: "windows path name",
        default: .error,
        controls: [
            .init(
                id: "windows path name ordinary",
                source: "struct Value {}",
                path: "Sources/Structure Core/Value.swift",
                expectation: .clean
            ),
            .init(
                id: "windows path name colon",
                source: "extension Array where Element: Comparable {}",
                path: "Sources/Structure Core/Array where Element: Comparable.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "windows path name device",
                source: "struct Value {}",
                path: "Tests/Structure Tests/aux.swift",
                expectation: .findings(1)
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let path = source.file.name.path
            guard let refusal = windowsPathNameRefusal(path) else { return [] }
            return [
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.file.name.id,
                        filePath: path,
                        line: Text.Line.Number(UInt(1)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(1)))
                    ),
                    severity: severity,
                    identifier: "windows path name",
                    message: "`\(path)` cannot be checked out by Git on Windows: \(refusal); rename it."
                )
            ]
        }
    )
}

/// Why Windows refuses a component of `path` under `Sources/` or `Tests/`, or `nil` when it refuses none.
internal func windowsPathNameRefusal(_ path: Swift::String) -> Swift::String? {
    let components = path.split(separator: "/", omittingEmptySubsequences: true)
    guard let root = components.firstIndex(where: { $0 == "Sources" || $0 == "Tests" }) else { return nil }
    for component in components[root...] {
        if let refusal = windowsComponentRefusal(component) { return refusal }
    }
    return nil
}

private func windowsComponentRefusal(_ component: Swift::Substring) -> Swift::String? {
    if let character = component.first(where: { "<>:\"|?*".contains($0) }) {
        return "`\(component)` has `\(character)`"
    }
    if component.hasSuffix(" ") { return "`\(component)` ends in a space" }
    if component.hasSuffix(".") { return "`\(component)` ends in a dot" }
    let stem = component.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)[0].uppercased()
    if windowsDeviceNames.contains(stem) {
        return "`\(component)` is the reserved device name \(stem)"
    }
    return nil
}

private let windowsDeviceNames: Swift::Set<Swift::String> = Swift::Set(
    ["CON", "PRN", "AUX", "NUL"] + (1...9).flatMap { ["COM\($0)", "LPT\($0)"] }
)
