public import Lint
internal import Linter_Rule_Scope
public import Rule
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

extension Lint.Rule {
    public static let `libc import in composition` = Lint.Rule.`libc import in composition`(in: nil)

    public static func `libc import in composition`(
        in repository: Rule::Rule.Repository.Coordinate?
    ) -> Lint.Rule {
        Lint.Rule(
            id: "libc import in composition",
            default: .warning,
            controls: platformLibcImportControls(in: repository),
            observe: { source, severity in
                guard repository?.kind == .composition,
                    let target = Manifest.target(ofPath: source.file.name.path),
                    !target.hasSuffix("Shims")
                else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let matches = PlatformLibcImport.matches(
                    in: source.tree,
                    source: source.file,
                    severity: severity,
                    converter: source.converter
                )
                return Lint.Rule.Observation(findings: matches, coverage: .measured)
            }
        )
    }
}

private func platformLibcImportControls(
    in repository: Rule::Rule.Repository.Coordinate?
) -> [Lint.Rule.Control] {
    let root = "/workspace/\(repository?.name ?? "swift-package")"
    guard repository?.kind == .composition else {
        return [
            .init(
                id: "libc import in composition outside compositions",
                source: "internal import Darwin",
                path: "\(root)/Sources/Kernel/Kernel.swift",
                expectation: .clean,
                applicability: .inapplicable
            )
        ]
    }
    return [
        .init(
            id: "libc import in composition darwin",
            source: "#if canImport(Darwin)\ninternal import Darwin\n#elseif canImport(Glibc)\ninternal import Glibc\n#endif",
            path: "\(root)/Sources/Kernel File/Kernel.Copy.Error+posixErrno.swift",
            expectation: .findings(2)
        ),
        .init(
            id: "libc import in composition submodule",
            source: "import WinSDK.WinSock2",
            path: "\(root)/Sources/Sockets/Socket.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "libc import in composition kernel surface",
            source: "public import Kernel\nimport ISO_9945",
            path: "\(root)/Sources/Kernel File/Kernel.Copy.swift",
            expectation: .clean
        ),
        .init(
            id: "libc import in composition shim target",
            source: "internal import Musl",
            path: "\(root)/Sources/Process Shims/Shim.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
        .init(
            id: "libc import in composition shim near miss",
            source: "internal import Musl",
            path: "\(root)/Sources/Process/Shims.swift",
            expectation: .findings(1)
        ),
        .init(
            id: "libc import in composition tests",
            source: "import Darwin",
            path: "\(root)/Tests/Kernel Tests/Fixture.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
        .init(
            id: "libc import in composition bare filename",
            source: "import Darwin",
            path: "Kernel.swift",
            expectation: .clean,
            applicability: .inapplicable
        ),
    ]
}

private let platformLibcModules: Swift::Set<Swift::String> = ["Glibc", "Darwin", "Musl", "WinSDK", "ucrt"]

internal enum PlatformLibcImport {}

extension PlatformLibcImport {
    internal static func matches(
        in tree: SourceFileSyntax,
        source: Source.File,
        severity: Diagnostic.Severity,
        converter: SourceLocationConverter
    ) -> [Diagnostic.Record] {
        var matches: [Diagnostic.Record] = []
        Lint.Syntax.walk(in: tree) { node in
            guard let node = node.as(ImportDeclSyntax.self) else { return .visitChildren }
            guard let module = node.path.first?.name.text, platformLibcModules.contains(module) else {
                return .skipChildren
            }
            let location = converter.location(for: node.path.positionAfterSkippingLeadingTrivia)
            matches.append(
                Diagnostic.Record(
                    location: Source.Location(
                        fileID: source.name.id,
                        filePath: source.name.path,
                        line: Text.Line.Number(UInt(location.line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                    ),
                    severity: severity,
                    identifier: "libc import in composition",
                    message: "[libc import in composition] [PLAT-ARCH-009]: a compositions package imports "
                        + "the C library `\(module)` directly. The C library is the standards packages' surface: "
                        + "the constant or call this file needs belongs in the standards package that encodes it "
                        + "(errno codes in `swift-iso-9945`'s `Error.Code`, Darwin calls in "
                        + "`swift-darwin-standard`), reached through the platform package. Only a "
                        + "`… Shims` target may import it here."
                )
            )
            return .skipChildren
        }
        return matches
    }
}
