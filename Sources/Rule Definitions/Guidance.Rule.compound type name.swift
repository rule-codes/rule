#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `compound type name`: Self {
            let statement = "types MUST use the `Nest.Name` pattern."
            let reason =
                "Compound type names like `FileDirectoryWalk` or `DirectoryWalk` are forbidden — use the nested form "
                + "(`File.Directory.Walk`). Acronyms (`URL`, `UUID`, `IO`) are permitted as single-word names; spec-namespace "
                + "forms with underscores (`RFC_4122`, `ISO_9945`) are exempt per `[API-NAME-003]`. `package`-scope declarations "
                + "and macro decls are exempt; `fileprivate`/`private` type declarations including members whose effective "
                + "visibility is reduced by an enclosing fileprivate/private type are exempt per the API-NAME-002 "
                + "private-surface-applicability note (symmetric extension of the 2026-05-11 [API-NAME-002] amendment — "
                + "consumer-observable surface is the rule's intent and fileprivate/private types have none even within the "
                + "module). Stdlib-method-mirror type names that elevate a Swift.Sequence (or adjacent) method name to a "
                + "namespace are exempt per `[API-NAME-003]` — see `namingCompoundTypeStdlibMethodMirrorCitations` in this "
                + "rule's source for the citation set. Brand tokens whose internal capitals are brand/spec orthography "
                + "(`GitHub`, `OAuth`, `IPv4`, …) are exempt per the #16 Option C ledger — see "
                + "`namingCompoundTypeBrandTokenCitations`; propose additions there with the authority that fixes the spelling."
            return Self(
                "compound type name",
                statement: statement,
                reason: reason,
                basis: .judgement("API-NAME-001"),
                fix: nil,
                cases: [
                    .init(
                        "top level",
                        "a top-level type MUST NOT run words together. Write a spelled-out compound name as a raw identifier with "
                            + "spaces, with its abbreviation as the typealias that code writes (`public enum `Portable Document Format` {}` "
                            + "with `public typealias PDF = `Portable Document Format``), or nest it (`File.Directory.Walk`). [compound "
                            + "type name] [API-NAME-001]: \(statement) \(reason)"
                    )
                ],
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "the names of structs, enums, actors, protocols and classes without a superclass that run words together; "
                        + "`package`, private, local, escaped and known brand names and a `Package.swift` manifest are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "local and coding keys",
                        at: "Sources/Naming Core/Value.swift",
                        "func f() { struct LocalRecord {} }\nstruct Value: Codable { enum CodingKeys: String, CodingKey { case a } }"
                    ),
                    .breach(
                        "public compound",
                        at: "Sources/Naming Core/CompoundType.swift",
                        "public struct FileDirectory {}"
                    ),
                    .breach(
                        "top-level compound",
                        at: "Sources/Portable Document Format/PortableDocumentFormat.swift",
                        "public enum PortableDocumentFormat {}\npublic typealias PDF = PortableDocumentFormat"
                    ),
                    .passes(
                        "top-level raw identifier",
                        at: "Sources/Portable Document Format/Portable Document Format.swift",
                        "public enum `Portable Document Format` {}\npublic typealias PDF = `Portable Document Format`"
                    ),
                    .passes(
                        "xunit brand",
                        at: "Sources/Naming Core/XUnit.swift",
                        "public struct XUnit {}"
                    ),
                    .passes(
                        "single token",
                        at: "Sources/Naming Core/SingleTokenType.swift",
                        "public struct Directory {}"
                    ),
                    .passes(
                        "spec namespace",
                        at: "Sources/Naming Core/SpecNamespace.swift",
                        "public enum RFC_4122 {}"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "extension Vendor { public struct OrderLine {} }"
                    ),
                ]
            )
        }
    }
#endif
