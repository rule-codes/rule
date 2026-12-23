public import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `area direction` = Lint.Rule(
        id: "area direction",
        default: .warning,
        controls: [
            .init(
                id: "area direction extension of a later area",
                source: "extension Census.Party {\n    func open(_ issue: Census.Issue) {}\n}",
                path: "Sources/Census/Census.Party+Open.swift",
                expectation: .findings(1),
                files: ["Package.swift": areaDirectionManifest]
            ),
            .init(
                id: "area direction bare later area",
                source: "extension Census.Party {\n    var statuses: [Issue.Status] { Issue.Status.all }\n}",
                path: "Sources/Census Store/Census.Party+Statuses.swift",
                expectation: .findings(2),
                files: ["Package.swift": areaDirectionManifest]
            ),
            .init(
                id: "area direction earlier area and the core",
                source: "extension Census.Issue {\n    func open(_ party: Census.Party, at instant: Census.Instant) {}\n}",
                path: "Sources/Census/Census.Issue+Open.swift",
                expectation: .clean,
                files: ["Package.swift": areaDirectionManifest]
            ),
            .init(
                id: "area direction nested type that shares an area name",
                source: "extension Census.Party {\n    struct Issue {}\n    var last: Issue? { nil }\n}",
                path: "Sources/Census/Census.Party.swift",
                expectation: .clean,
                files: ["Package.swift": areaDirectionManifest]
            ),
            .init(
                id: "area direction file of the core",
                source: "extension Census.Instant {\n    var issue: Census.Issue? { nil }\n}",
                path: "Sources/Census/Census.Instant+Issue.swift",
                expectation: .clean,
                applicability: .inapplicable,
                files: ["Package.swift": areaDirectionManifest]
            ),
            .init(
                id: "area direction test target",
                source: "extension Census.Party {\n    var issue: Census.Issue? { nil }\n}",
                path: "Tests/Census Tests/Census.Party Tests.swift",
                expectation: .clean,
                applicability: .inapplicable,
                files: ["Package.swift": areaDirectionManifest]
            ),
            .init(
                id: "area direction no areas declared",
                source: "extension Census.Party {\n    var issue: Census.Issue? { nil }\n}",
                path: "Sources/Census/Census.Party.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Rule.Scope.File.isManifest(source.path), let place = ProductPlace(source), !place.test,
                let file = `Area Direction`(source)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let later = Swift::Set(file.areas.dropFirst(file.index + 1))
            let found = `Area Direction`.Visitor.found(in: source.tree, root: file.root, later: later)
            return Lint.Rule.Observation(
                findings: found.map { reference in
                    source.record(
                        at: reference.position,
                        severity: severity,
                        identifier: "area direction",
                        message: "[area direction]: the areas of a product name each other in the direction its "
                            + "manifest declares. This file is of `\(file.root).\(file.areas[file.index])`, which "
                            + "comes before `\(file.root).\(reference.area)`; move the code into the later area, or "
                            + "what both need into an earlier one or the core."
                    )
                },
                coverage: .measured
            )
        }
    )
}

private let areaDirectionManifest = """
    let areas = ["Party", "Offering", "Account", "Issue"]
    let package = Package(name: "census", targets: [.target(name: "Census")])
    """
