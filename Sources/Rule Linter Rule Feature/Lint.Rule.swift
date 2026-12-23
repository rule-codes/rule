#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Seam
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `user defaults` = Lint.Rule(.`user defaults`, suppression: .next) { source in
            Lint.Feature.sites(.userDefaults, in: source, case: "stored", reach: .app)
        }

        public static let `feature with animation` = Lint.Rule(.`feature with animation`) { source in
            Lint.Feature.sites(.withAnimation, in: source, case: "call")
        }

        public static let `observing animation` = Lint.Rule(.`observing animation`) { source in
            Lint.Feature.sites(.observingUnanimated, in: source, case: "unanimated")
        }

        public static let `unlanded modify` = Lint.Rule(.`unlanded modify`) { source in
            Lint.Feature.sites(.unlandedModify, in: source, case: "after an await")
        }

        public static let `derived state` = Lint.Rule(.`derived state`) { source in
            Lint.Feature.sites(.derivedState, in: source, case: "computed")
        }

        public static let `change of computed` = Lint.Rule(.`change of computed`) { source in
            Lint.Feature.sites(.changeOfComputed, in: source, case: "observed")
        }

        public static let `device check` = Lint.Rule(.`device check`) { source in
            Lint.Feature.sites(.deviceCheck, in: source, case: "read", reach: .app)
        }
    }

    extension Lint.Rule {
        public static let `state library` = Lint.Rule(
            .`state library`,
            observe: { source, severity in
                let definition = Guidance.Rule<Lint.Place>.`state library`
                guard Lint.Seam.Manifest.prefix(of: source.path.underlying) == nil else {
                    return Lint.Seam.observation(of: source, severity: severity, identifier: "state library") { site in
                        guard Lint.Seam.Role.isStateLibrary(site.module),
                            site.module != "ComposableArchitecture1"
                        else { return nil }
                        return definition.message(case: "import", ["module": site.module])
                    }
                }
                let records = Lint.Feature.hits(.composableArchitecture1, in: source, reach: .app).map { hit in
                    source.record(
                        at: hit.node,
                        severity: severity,
                        identifier: "state library",
                        message: definition.message(case: "first Composable Architecture", ["detail": hit.detail])
                    )
                }
                return Lint.Rule.Observation(findings: records, coverage: .measured)
            }
        )
    }
#endif
