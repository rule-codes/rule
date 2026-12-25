#if Command
    import Console
    import Environment
    import Linter
    import Linter_Product_Rules
    import Linter_Rule_Rules
    import Process
    import Process_Current
    import Rule
    import Rule_Linter_Catalog
    import Rule_Source

    enum Runner {
    }

    extension Runner {
        static var invoked: Swift.Bool {
            guard let first = Swift.CommandLine.arguments.first else { return false }
            let name = first.split(separator: "/").last.map(Swift.String.init) ?? first
            return name.hasPrefix(Rule.Source.Application.Executable.runner)
        }

        static func main() {
            let standing = Rule.Repository.Standing(environment: { Environment.read($0) })
            let repository = Environment.read(Rule.Repository.Coordinate.variable)
                .flatMap { Rule.Repository.Slug($0) }
                .flatMap { Rule.Repository.Coordinate($0, kind: Rule.Kind(name: standing.kind)) }
            let bundles: [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]] = [
                "rule": Lint.Rule.Bundle.rule.located(in: repository, standing: standing),
                "product": Lint.Rule.Bundle.product.located(in: repository, standing: standing),
            ]
            let arguments = [Swift.String](Swift.CommandLine.arguments.dropFirst())
            guard arguments.first == Rule.Catalog.option else {
                Lint.run(bundles: bundles)
                return
            }
            do throws(Rule.Error) {
                let request = try Rule.Catalog.Request(arguments: [Swift.String](arguments.dropFirst()))
                guard let bundle = bundles[.init(request.bundle)] else {
                    throw .configuration("this runner does not bake bundle '\(request.bundle)'")
                }
                let catalog = Rule.Catalog(bundle, in: repository.map { .init($0, standing: standing) })
                if request.brief {
                    for line in catalog.brief(of: request.bundle, for: request.kinds) { print(line) }
                    return
                }
                print(catalog.summary(of: request.bundle, for: request.kinds.first))
                print("")
                for line in catalog.lines(for: request.kinds.first) { print(line) }
            } catch {
                Console.Output.error("\(error)\n")
                Process.Exit.normal(1)
            }
        }
    }
#endif
