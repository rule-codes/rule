public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import SwiftSyntax

extension Lint.Rule {
    public static let `c library selection` = Lint.Rule.`c library selection`(in: .init())

    public static func `c library selection`(in standing: Rule::Rule.Repository.Standing) -> Lint.Rule {
        let platform = standing.layer != nil
        return Lint.Rule(
            id: "c library selection",
            default: .warning,
            controls: platform ? platformCLibrarySelectionControls : platformCLibrarySelectionOutsideControls,
            observe: { source, severity in
                guard platform else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                return Lint.Rule.Observation(
                    findings: `Platform C Library Selection`.found(in: source.tree).map { found in
                        Lint.Scope.record(
                            at: found.node,
                            in: source,
                            severity: severity,
                            identifier: "c library selection",
                            message: "[c library selection]: the branches of this `#if` differ only in the name of the C "
                                + "library's module. One target selects the C library for every platform package and "
                                + "re-exports it: depend on `ISO 9945 C Library` and write its module "
                                + "`ISO_9945_C_Library` once, without the `#if`."
                        )
                    },
                    coverage: .measured
                )
            },
            repair: { source in
                guard platform, !`Platform C Library Selection`.found(in: source.tree).isEmpty else { return .unchanged }
                guard let library = `Platform C Library Selection`.library(of: source) else {
                    return .refused(.other(code: "c-library-dependency", detail: "the target depends on no `… C Library`"))
                }
                guard let contents = `Platform C Library Selection`.repaired(source.tree, library: library) else {
                    return .refused(.other(code: "c-library-import", detail: "the file does not import `\(library)`"))
                }
                return .edits([.rewrite(path: source.path, contents: contents)])
            }
        )
    }
}

private let platformCLibrarySelectionControls: [Lint.Rule.Control] = [
    .init(
        id: "c library selection import",
        source: "#if canImport(Darwin)\ninternal import Darwin\n#elseif canImport(Glibc)\ninternal import Glibc\n"
            + "#elseif canImport(Musl)\ninternal import Musl\n#endif",
        path: "Sources/ISO 9945 Kernel File/Flush.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "c library selection qualified call",
        source: "func close(_ fd: Int32) -> Int32 {\n#if canImport(Darwin)\nreturn Darwin.close(fd)\n"
            + "#elseif canImport(Glibc)\nreturn Glibc.close(fd)\n#elseif canImport(Musl)\nreturn Musl.close(fd)\n"
            + "#else\n#error(\"unsupported\")\n#endif\n}",
        path: "Sources/ISO 9945 Kernel File/Close.swift",
        expectation: .findings(1)
    ),
    .init(
        id: "c library selection the one that exports",
        source: "#if canImport(Darwin)\n@_exported public import Darwin\n#elseif canImport(Glibc)\n@_exported public import Glibc\n#endif",
        path: "Sources/ISO 9945 C Library/exports.swift",
        expectation: .clean
    ),
    .init(
        id: "c library selection different calls",
        source: "func size() -> Int {\n#if canImport(Darwin)\nreturn Darwin.a()\n#elseif canImport(Glibc)\nreturn Glibc.b()\n"
            + "#elseif canImport(Musl)\nreturn Musl.b()\n#endif\n}",
        path: "Sources/ISO 9945 Kernel/Size.swift",
        expectation: .clean
    ),
    .init(
        id: "c library selection with another system",
        source: "#if canImport(Darwin)\nimport Darwin\n#elseif canImport(Glibc)\nimport Glibc\n#elseif os(Windows)\nimport WinSDK\n#endif",
        path: "Tests/Support/Temporary.swift",
        expectation: .clean
    ),
    .init(
        id: "c library selection call on two of three libraries",
        source: "func pause() {\n#if canImport(Darwin)\nusleep(1)\n#elseif canImport(Glibc)\nusleep(1)\n#endif\n}",
        path: "Tests/Support/Pause.swift",
        expectation: .clean
    ),
]

private let platformCLibrarySelectionOutsideControls: [Lint.Rule.Control] = [
    .init(
        id: "c library selection outside the platform packages",
        source: "#if canImport(Darwin)\nimport Darwin\n#elseif canImport(Glibc)\nimport Glibc\n#endif",
        path: "Sources/Clock/Clock.swift",
        expectation: .clean,
        applicability: .inapplicable
    )
]
