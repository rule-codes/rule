import Console
import Environment
import GitHub
import Linter
import Linter_Primitives_Rules
import Linter_Product_Rules
import Linter_Rule_Rules
import Linter_Standards_Rules
import Process
import Rule_Linter_Catalog
import Rule_Model
import Rule_Repository_Policy
import Rule_Source

/// `rule` as the linter runner: what the lint starts as its swift-linter
/// engine, with the bundles this executable bakes.
enum Runner {
}

extension Runner {
    /// Whether this process was started as the linter runner: under the
    /// name the lint copies `rule` into its tools with.
    static var invoked: Swift.Bool {
        guard let first = Swift.CommandLine.arguments.first else { return false }
        let name = first.split(separator: "/").last.map(Swift.String.init) ?? first
        return name.hasPrefix(Rule.Source.Application.Executable.runner)
    }

    static func main() {
        let deviation = Rule.Repository.Policy.Deviation.read(root: ".")
        let stated = Rule.Layer(name: deviation.layer)
        let repository = Environment.read(Rule.Repository.Coordinate.variable)
            .flatMap { GitHub.Repository.Slug($0) }
            .flatMap { Rule.Repository.Coordinate($0, layer: stated) }
        let published = deviation.published
        let bundles: [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]] = [
            "rule": Lint.Rule.Bundle.rule.located(in: repository, public: published),
            "primitives": Lint.Rule.Bundle.primitives.located(in: repository, public: published),
            "product": Lint.Rule.Bundle.product.located(in: repository, public: published),
            "standards": Lint.Rule.Bundle.standards.located(in: repository, public: published),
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
            let catalog = Rule.Catalog(bundle)
            print(catalog.summary(of: request.bundle, for: request.kind))
            print("")
            for line in catalog.lines(for: request.kind) { print(line) }
        } catch {
            Console.Output.error("\(error)\n")
            Process.Exit.normal(1)
        }
    }
}
