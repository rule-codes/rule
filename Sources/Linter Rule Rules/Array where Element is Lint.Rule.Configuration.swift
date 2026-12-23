public import Lint
internal import Package
public import Rule
internal import Rule_Linter_Rule_Allocation
internal import Rule_Linter_Rule_Architecture
internal import Rule_Linter_Rule_Framework
internal import Rule_Linter_Rule_Manifest
internal import Rule_Linter_Rule_Naming
internal import Rule_Linter_Rule_Platform
internal import Rule_Linter_Rule_Structure

extension Array where Element == Lint.Rule.Configuration {
    public func located(
        in repository: Rule.Repository.Coordinate?,
        standing: Rule.Repository.Standing = .init()
    ) -> Self {
        var located: [Lint.Rule.ID: Lint.Rule] = [
            Lint.Rule.`agpl license`.id: standing.published ? .`agpl license` : .`agpl license in private repository`,
            Lint.Rule.`commercial license`.id: standing.published ? .`commercial license` : .`commercial license in private repository`,
            Lint.Rule.`libc import in composition`.id: .`libc import in composition`(in: repository),
            Lint.Rule.`top level type owner`.id: .`top level type owner`(in: repository),
            Lint.Rule.`claimed path owner`.id: .`claimed path owner`(in: repository),
            Lint.Rule.`capability before noun`.id: .`capability before noun`(in: repository),
            Lint.Rule.`transform then reduce`.id: .`transform then reduce`(in: repository),
            Lint.Rule.`sort then extreme`.id: .`sort then extreme`(in: repository),
            Lint.Rule.`array of literal count`.id: .`array of literal count`(in: repository),
            Lint.Rule.`array of utf8 view`.id: .`array of utf8 view`(in: repository),
            Lint.Rule.`transform then join`.id: .`transform then join`(in: repository),
            Lint.Rule.`append loop without reserve`.id: .`append loop without reserve`(in: repository),
            Lint.Rule.`split then pick`.id: .`split then pick`(in: repository),
            Lint.Rule.`actor call in loop`.id: .`actor call in loop`(in: repository),
            Lint.Rule.`platform namespace`.id: .`platform namespace`(in: standing),
            Lint.Rule.`c library selection`.id: .`c library selection`(in: standing),
            Lint.Rule.`platform one system`.id: .`platform one system`(in: standing),
            Lint.Rule.`platform standard name`.id: .`platform standard name`(in: repository, standing: standing),
        ]
        if repository == nil || standing.fork {
            located[Lint.Rule.`foreign package`.id] = .`foreign package outside the organization`
        }
        if standing.fork {
            located[Lint.Rule.`comment in source`.id] = .`comment in source in fork`
            located[Lint.Rule.`package policy revision 1`.id] = .`package policy revision 1 in fork`
            located[Lint.Rule.`xctest import`.id] = .`xctest import in fork`
            located[Lint.Rule.`xctest case`.id] = .`xctest case in fork`
            located[Lint.Rule.`default trait`.id] = .`default trait`(upstream: standing.defaults)
            located[Lint.Rule.`canonical settings tail`.id] = .`canonical settings tail in fork`
        }
        if standing.product {
            located[Lint.Rule.`repository name`.id] = .`repository name of a product`
        }
        let place = repository.map { Lint.Place.Repository($0, standing: standing) }
        let claimed: Swift.Set<Lint.Rule.ID> = [Lint.Rule.`path name grammar`.id]
        let standard = standing.kind == Rule.Kind.standard.name
        return map { configuration in
            standard ? configuration.ofStandard : configuration.outsideStandards
        }.map { configuration in
            standing.fork ? configuration.inFork : configuration
        }.map { configuration in
            if let repository, claimed.contains(configuration.rule.id) {
                return Lint.Rule.Configuration(
                    rule: configuration.rule.`sparing claimed root`(Manifest.concept(of: Package.Name(_unchecked: repository.name))),
                    mode: configuration.mode,
                    severity: configuration.severity
                )
            }
            if let place, configuration.rule.definition != nil {
                return Lint.Rule.Configuration(
                    rule: configuration.rule.located(in: place),
                    mode: configuration.mode,
                    severity: configuration.severity
                )
            }
            guard let rule = located[configuration.rule.id] else { return configuration }
            return Lint.Rule.Configuration(
                rule: rule.`skipping deprecated`,
                mode: configuration.mode,
                severity: configuration.severity
            )
        }
    }
}
