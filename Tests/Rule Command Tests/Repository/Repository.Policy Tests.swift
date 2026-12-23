#if Command
    import NIST_FIPS_180_4
    public import Rule
    import Rule_Command
    import Rule_Repository_Policy
    import Testing

    extension Rule.Repository.Policy {
        @Suite
        struct Test {
            @Test
            func `eligibility fixtures`() throws {
                let url = try #require(Resources.url(forResource: "eligibility", withExtension: "json"))
                let fixtures = try Resources.decode([Fixture].self, contentsOf: url)

                #expect(fixtures.count == 9)
                for fixture in fixtures {
                    let state = fixture.pvr.flatMap(Rule.Repository.Policy.Reporting.init(rawValue:))
                    let decision = Rule.Repository.Policy.decision(
                        for: fixture.repository,
                        manifestKind: fixture.manifestKind,
                        vulnerabilityReporting: state
                    )
                    #expect(render(decision) == fixture.decision, "\(fixture.name)")
                }
            }

            private func render(_ decision: Rule.Repository.Policy.Decision) -> String {
                switch decision {
                case .excluded(let reason): reason.rawValue
                case .converged: "converged"
                case .enable: "enable"
                }
            }

            private struct Fixture: Decodable {
                let name: String
                let repository: Rule.Repository.Policy.Repository
                let manifestKind: String?
                let pvr: String?
                let decision: String

                enum CodingKeys: String, CodingKey {
                    case name
                    case repository
                    case manifestKind = "manifest_kind"
                    case pvr
                    case decision
                }
            }
        }
    }
#endif
