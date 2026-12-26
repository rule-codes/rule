#if Command
    internal import File_System
    package import Git
    package import Lint
    package import Lint_Place
    internal import Linter
    import Path

    extension Rule.Source.Engine.Driver {
        package static func linter(
            bundles: @escaping @Sendable ([Swift.String: Swift.String]) -> [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]],
            generated: @escaping @Sendable (Rule::Rule.Source.Subject) -> Swift.Set<Git.Path>
        ) -> Self {
            let id = Rule::Rule.Source.Engine.ID("swift-linter")
            return Self(
                id: id,
                measure: { subject, profile in
                    func unmeasured(_ detail: Swift.String) -> Rule::Rule.Source.Measurement {
                        .init(
                            engine: id,
                            subject: subject,
                            rules: .init(active: profile.rules, applicable: []),
                            files: subject.linted(generated: generated(subject)).map(\.description),
                            verdict: .unmeasured([
                                .init(code: "in-process-linter-error", detail: detail)
                            ])
                        )
                    }
                    let profilePath = profile.configuration.path
                    let lintProfile: Lint.Profile
                    do throws(Lint.Profile.Error) { lintProfile = try Lint.Profile.read(at: profilePath) } catch {
                        return unmeasured("\(error)")
                    }
                    let bakedMap = bundles(profile.environment)
                    guard let baked = bakedMap[lintProfile.bundle] else {
                        return .init(
                            engine: id,
                            subject: subject,
                            rules: .init(active: profile.rules, applicable: []),
                            files: subject.linted(generated: generated(subject)).map(\.description),
                            verdict: .unmeasured([
                                .init(
                                    code: "unknown-bundle",
                                    detail: "runner does not bake bundle '\(lintProfile.bundle.token)'"
                                )
                            ])
                        )
                    }
                    let selected: [Lint.Rule.Configuration]
                    do throws(Lint.Profile.Error) { selected = try lintProfile.select(from: baked) } catch {
                        return unmeasured("\(error)")
                    }
                    let rootPath: File.Path
                    do throws(File.Path.Error) { rootPath = try File.Path(subject.root) } catch {
                        return unmeasured("\(error)")
                    }
                    let listed = Swift.Set(subject.linted(generated: generated(subject)).map(\.description))
                    let outcome: Lint.Run.Outcome
                    do throws(Lint.Run.Error) {
                        outcome = try Lint.Run.run(
                            paths: [rootPath],
                            capturing: .all,
                            owning: Swift.Set(subject.paths(of: .swift).compactMap { Path::Path(checking: $0.description) }),
                            configuration: Lint.Configuration { selected },
                            including: { listed.contains($0.portable) }
                        )
                    } catch {
                        return unmeasured("\(error)")
                    }
                    return Rule::Rule.Source.Measurement.linter(
                        engine: id,
                        subject: subject,
                        rules: profile.rules,
                        generated: generated(subject),
                        outcome: outcome
                    )
                },
                repair: { _, _ in
                    .init(
                        edits: [],
                        refusals: [.init(code: "unsupported", detail: "linter proposal unavailable")]
                    )
                }
            )
        }
    }
#endif
