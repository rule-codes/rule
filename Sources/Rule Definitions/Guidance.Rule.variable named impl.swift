#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `variable named impl`: Self {
            Self(
                "variable named impl",
                statement: "do not bind a local as `impl` or `_impl` — it hides the type's identity.",
                reason: "Use the type's own name lowercased (e.g., `let actor = IO.Blocking.Actor(...)`, `let resolver = "
                    + "Manifest.Resolver(...)`) so each read site reveals what the binding actually holds.",
                basis: .judgement("API-NAME-012"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every variable bound as `impl` or `_impl`; parameters and longer names are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "binding",
                        at: "Sources/Naming Core/ImplBinding.swift",
                        "let impl = make()"
                    ),
                    .passes(
                        "long name",
                        at: "Sources/Naming Core/ImplementationBinding.swift",
                        "let implementation = make()"
                    ),
                    .passes(
                        "parameter",
                        at: "Sources/Naming Core/ImplParameter.swift",
                        "func use(impl: Int) -> Int { impl }"
                    ),
                ]
            )
        }
    }
#endif
