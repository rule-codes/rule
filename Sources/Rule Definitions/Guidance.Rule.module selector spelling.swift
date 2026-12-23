#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `module selector spelling`: Self {
            Self(
                "module selector spelling",
                statement: "qualify a name by an imported target module with a module selector, `Module::Name`, not with member "
                    + "syntax `Module.Name`.",
                reason: "The standard library keeps `Swift.Error`, and a namespace type sharing its module's name is reached "
                    + "as `Module::Module.Name`. `rule codes lint --fix` rewrites only where the file shows that type; "
                    + "elsewhere the module may declare one, and `Module::Name` would not compile.",
                basis: .judgement("SOURCE-MODULE-SELECTOR"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every `Module.Name` type or member access on an imported module with an underscore in its name; a "
                        + "specification namespace, a module that shares its name with a type or namespace, and a member that may be a "
                        + "value of a same-named type are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "standard library type",
                        at: "Sources/Naming Consumer/Value.swift",
                        "let value: Swift.String = \"\"\nstruct Failure: Swift.Error {}"
                    ),
                    .passes(
                        "selector-qualified namespace",
                        at: "Sources/Naming Consumer/Value.swift",
                        "import W3C_XML\nlet element: W3C_XML::W3C_XML.Element? = nil\nlet kind = W3C_XML::W3C_XML.Element.self"
                    ),
                    .breach(
                        "unqualified unnumbered namespace",
                        at: "Sources/Naming Consumer/Value.swift",
                        "import W3C_XML\nlet element: W3C_XML.Element? = nil"
                    ),
                    .passes(
                        "selector",
                        at: "Sources/Naming Consumer/Value.swift",
                        "let value: Swift::String = \"\""
                    ),
                    .breach(
                        "imported target module",
                        at: "Sources/Naming Consumer/Value.swift",
                        "import Naming_Core\nlet value = Naming_Core.Value()"
                    ),
                    .passes(
                        "namespace type",
                        at: "Sources/Naming Consumer/Value.swift",
                        "import Lint\nlet rule: Lint.Rule? = nil"
                    ),
                    .passes(
                        "package namespace type",
                        at: "Sources/Naming Core/Naming_Core.swift",
                        "import Naming_Core\npublic enum Naming_Core {}\nlet value = Naming_Core.Value()"
                    ),
                    .passes(
                        "specification namespace",
                        at: "Sources/Naming Consumer/Value.swift",
                        "import RFC_6265\nlet cookie: RFC_6265.Cookie? = nil\nlet error = ISO_8824.Error.self"
                    ),
                    .passes(
                        "value member of a same-named type",
                        at: "Sources/Naming Consumer/Value.swift",
                        "import Census_Schema\nlet migrator = Census_Schema.migrator()"
                    ),
                ]
            )
        }
    }
#endif
