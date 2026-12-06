public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// The rule for a repository that is public (`public`) or not: one whose `.github/metadata.yaml` states
    /// `visibility: private` holds no licence file, and the rule reads nothing there (rule-codes/rule#47).
    public static func `agpl license`(public published: Swift::Bool) -> Lint.Rule {
        guard !published else { return .`agpl license` }
        return Lint.Rule.`agpl license`.unpublished(control: "agpl license private repository")
    }

    public static let `agpl license` = Lint.Rule(
        id: "agpl license",
        default: .warning,
        controls: [
            .init(
                id: "agpl license agpl text",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("GNU AFFERO GENERAL PUBLIC LICENSE\nVersion 3, 19 November 2007\n\n" + agpl)
            ),
            .init(
                id: "agpl license reflowed markdown text",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("# GNU Affero General Public License\n\n**" + agpl.split(separator: "\n").joined(separator: " ") + "**")
            ),
            .init(
                id: "agpl license truncated agpl terms",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text(Swift::String(agpl.dropLast(200)))
            ),
            .init(
                id: "agpl license missing file",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .absent
            ),
            .init(
                id: "agpl license other license",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("MIT License\n\nPermission is hereby granted, free of charge, to any person obtaining a copy")
            ),
            .init(
                id: "agpl license apache with own holder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("Apache License\nVersion 2.0, January 2004\n\nCopyright 2025 Coen ten Thije Boonkkamp")
            ),
            .init(
                id: "agpl license upstream holder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")
            ),
            .init(
                id: "agpl license upstream holder without (c)",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                license: .text("Apache License\nVersion 2.0, January 2004\n\nCopyright 2022 The SwiftASN1 Project")
            ),
            .init(
                id: "agpl license own holder",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("MIT License\n\nCopyright (c) 2026 Swift Institute\n\nPermission is hereby granted")
            ),
            .init(
                id: "agpl license license author",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .findings(1),
                license: .text("GNU Affero General Public License\n\n_Copyright © 2007 Free Software Foundation, Inc._")
            ),
            .init(
                id: "agpl license unread",
                source: "let package = Package(name: \"Fixture\")",
                path: "Package.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
            .init(
                id: "agpl license nested manifest",
                source: "let package = Package(name: \"Runner\")",
                path: "Runner/Package.swift",
                expectation: .clean,
                applicability: .inapplicable,
                license: .absent
            ),
        ],
        observe: { source, severity in
            guard manifestIsRootPackageManifest(source.path.underlying), source.index.license != .unread
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let findings: [Diagnostic.Record]
            switch source.index.license {
            case .text(let text) where manifestLicenseNormalized(text).contains(manifestLicenseCanonical):
                findings = []

            case .text(let text) where manifestLicenseNamesUpstreamHolder(text):
                findings = []

            case .unread, .absent, .text:
                findings = [
                    Diagnostic.Record(
                        location: Source.Location(
                            fileID: source.file.name.id,
                            filePath: source.file.name.path,
                            line: 1,
                            column: 1
                        ),
                        severity: severity,
                        identifier: "agpl license",
                        message: manifestLicenseMessage(source.index.license)
                    )
                ]
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

internal func manifestIsRootPackageManifest(_ path: Swift::String) -> Swift::Bool {
    path.split(separator: "/").filter { $0 != "." } == ["Package.swift"]
}

package let manifestLicenseOwnHolders: [Swift::String] = [
    "coen ten thije boonkkamp",
    "swift institute",
    "the swift institute",
    "free software foundation",
]

package func manifestLicenseNamesUpstreamHolder(_ text: Swift::String) -> Swift::Bool {
    text.split(separator: "\n").contains { line in
        var rest = Swift::Substring(manifestLicenseNormalized(Swift::String(line)))
        guard rest.hasPrefix("copyright ") else { return false }
        rest = rest.dropFirst("copyright ".count)
        if rest.hasPrefix("(c) ") {
            rest = rest.dropFirst(4)
        } else if rest.hasPrefix("© ") {
            rest = rest.dropFirst(2)
        } else if rest.first?.isNumber != true {
            return false
        }
        let holder = rest.drop { $0.isNumber || $0 == "-" || $0 == "," || $0 == " " }
        guard holder.first?.isLetter == true else { return false }
        return !manifestLicenseOwnHolders.contains { holder.hasPrefix($0) }
    }
}

internal func manifestLicenseMessage(_ license: Lint.Source.Index.License) -> Swift::String {
    let found: Swift::String
    switch license {
    case .absent, .unread:
        found = "the package has no LICENSE.md or LICENSE file at its root"

    case .text:
        found = "the root LICENSE does not carry the complete GNU Affero General Public License 3.0 terms"
    }
    return "[agpl license]: every package is licensed under the GNU Affero General Public License 3.0; " + found
        + ". Use the full text of the licence (sections 0 to 17); a package that keeps an upstream holder's licence "
        + "names that holder in a `Copyright (c) <year> <holder>` line."
}

package func manifestLicenseNormalized(_ text: Swift::String) -> Swift::String {
    var result = ""
    var pendingSpace = false
    for character in text.lowercased() {
        if character.isWhitespace || character == "*" || character == "_" || character == "#" {
            pendingSpace = !result.isEmpty
        } else {
            if pendingSpace { result.append(" ") }
            pendingSpace = false
            result.append(character)
        }
    }
    return result
}

package let manifestLicenseCanonical: Swift::String = manifestLicenseNormalized(agpl)

package func manifestLicenseIsUpstream(_ license: Lint.Source.Index.License) -> Swift::Bool {
    guard case .text(let text) = license else { return false }
    return !manifestLicenseNormalized(text).contains(manifestLicenseCanonical)
        && manifestLicenseNamesUpstreamHolder(text)
}
