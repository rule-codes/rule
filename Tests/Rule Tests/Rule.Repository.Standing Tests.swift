#if Command
    import Git
    import Rule
    import Testing

    extension Rule.Repository.Standing {
        @Suite struct Test {
            @Test func `a row gives its class and that it is public`() {
                let standing = Rule.Repository.Standing(.init(repository: .init(owner: "rule-codes", name: "byte"), kind: "atom"), stated: "product")
                #expect(standing == .init(kind: "atom", published: true))
            }

            @Test func `no row is not public, of the class stated`() {
                #expect(Rule.Repository.Standing(nil, stated: "product") == .init(kind: "product", published: false))
            }

            @Test func `the runner reads the standing the lint hands it`() {
                let standing = Rule.Repository.Standing(kind: "product", published: false)
                let environment = standing.environment
                #expect(Rule.Repository.Standing(environment: { environment[$0] }) == standing)
            }

            @Test func `the runner reads a fork's upstream default traits, none included`() {
                for defaults: Swift.Set<Swift.String> in [["Clocks", "Foundation"], []] {
                    let standing = Rule.Repository.Standing(kind: "fork", defaults: defaults)
                    let environment = standing.environment
                    #expect(Rule.Repository.Standing(environment: { environment[$0] }) == standing)
                }
            }

            @Test func `a runner told nothing lints as for a public repository`() {
                #expect(Rule.Repository.Standing(environment: { _ in nil }) == .init(kind: "", published: true))
            }

            @Test func `a platform package, as its row states, may name a platform namespace`() {
                let row = Rule.Inventory.Row(repository: .init(owner: "rule-codes", name: "posix"), kind: "composition", platform: true)
                #expect(Rule.Repository.Standing(row).platform)
            }

            @Test func `the holder of the role kernel may name a platform namespace, a user of it may not`() {
                let roles = Rule.Roles(holders: ["kernel": .init(owner: "rule-codes", name: "kernel")])
                let kernel = Rule.Inventory.Row(repository: .init(owner: "rule-codes", name: "Kernel"), kind: "composition")
                let process = Rule.Inventory.Row(repository: .init(owner: "rule-codes", name: "process"), kind: "composition")
                #expect(Rule.Repository.Standing(kernel, roles: roles).platform)
                #expect(!Rule.Repository.Standing(process, roles: roles).platform)
                #expect(!Rule.Repository.Standing(kernel).platform)
            }

            @Test func `the inventory gives the repositories whose words begin the name, and the runner reads them`() {
                let rows: [Rule.Inventory.Row] = ["nist", "nist-sp", "nist-sp-800", "nist-sp-800-38d", "google"].map {
                    .init(repository: .init(owner: "rule-codes", name: $0), kind: "standard")
                }
                let inventory = Rule.Inventory(rows: rows)
                let standing = Rule.Repository.Standing(rows[3], in: inventory)
                #expect(standing.namespaces == ["nist", "nist-sp", "nist-sp-800"])
                #expect(inventory.namespaces(of: "google-robots-meta-tag") == ["google"])
                let environment = standing.environment
                #expect(Rule.Repository.Standing(environment: { environment[$0] }) == standing)
                #expect(Rule.Repository.Standing(rows[3]).namespaces == nil)
                #expect(standing.neighbours.isEmpty)
                #expect(inventory.neighbours(of: "nist-sp-800-90a") == ["nist-sp-800-38d"])
            }

            @Test(arguments: ["iso", "iso-publications"])
            func `a namespace is held under its old name and under its name with publications`(root: Swift.String) {
                let rows: [Rule.Inventory.Row] = [root, "iso-9613", "iso-8824"].map {
                    .init(repository: .init(owner: "rule-codes", name: $0), kind: "standard")
                }
                let inventory = Rule.Inventory(rows: rows)
                #expect(inventory.namespaces(of: "iso-9613-1") == ["iso", "iso-9613"])
                #expect(inventory.neighbours(of: "iso-9613-1") == ["iso-8824"])
                #expect(inventory.namespaces(of: root) == [])
                #expect(inventory.namespaces(of: "nist-sp") == [])
            }

            @Test func `a row's layer is the standing's, and the holder of the role kernel is of the layer kernel`() {
                let row = Rule.Inventory.Row(repository: .init(owner: "rule-codes", name: "iso-9945"), kind: "standard", layer: .standard)
                #expect(Rule.Repository.Standing(row).layer == .standard)
                #expect(Rule.Repository.Standing(row).platform)
                let roles = Rule.Roles(holders: ["kernel": .init(owner: "rule-codes", name: "kernel")])
                let kernel = Rule.Inventory.Row(repository: .init(owner: "rule-codes", name: "kernel"), kind: "composition")
                #expect(Rule.Repository.Standing(kernel, roles: roles).layer == .kernel)
                let standing = Rule.Repository.Standing(row)
                let environment = standing.environment
                #expect(Rule.Repository.Standing(environment: { environment[$0] }) == standing)
            }

            @Test func `the runner reads that a repository is platform code`() {
                let standing = Rule.Repository.Standing(kind: "composition", platform: true)
                let environment = standing.environment
                #expect(Rule.Repository.Standing(environment: { environment[$0] }) == standing)
            }
        }
    }
#endif
