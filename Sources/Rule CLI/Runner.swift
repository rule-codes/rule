import Console
import Environment
import GitHub_Standard
import Institute_Linter_Catalog
import Institute_Model
import Institute_Source
import Institute_Repository_Policy
import Linter
import Linter_Institute_Rules
import Linter_Primitives_Rules
import Linter_Product_Rules
import Linter_Standards_Rules
import Process

/// `rule` as the linter runner: what the lint starts as its swift-linter
/// engine, with the bundles this executable bakes.
enum Runner {
    /// Whether this process was started as the linter runner: under the
    /// name the lint copies `rule` into its tools with.
    static var invoked: Swift.Bool {
        guard let first = Swift.CommandLine.arguments.first else { return false }
        let name = first.split(separator: "/").last.map(Swift.String.init) ?? first
        return name.hasPrefix(Institute.Source.Application.Executable.runner)
    }

    static func main() {
        let stated = Institute.Layer(name: Institute.Repository.Policy.Deviation.read(root: ".").layer)
        let repository = Environment.read(Institute.Repository.Coordinate.variable)
            .flatMap { GitHub.Repository.Slug($0) }
            .flatMap { Institute.Repository.Coordinate($0, layer: stated) }
        let bundles: [Lint.Rule.Bundle.Baked: [Lint.Rule.Configuration]] = [
            "institute": Lint.Rule.Bundle.institute.located(in: repository),
            "primitives": Lint.Rule.Bundle.primitives.located(in: repository),
            "product": Lint.Rule.Bundle.product.located(in: repository),
            "standards": Lint.Rule.Bundle.standards.located(in: repository),
        ]
        let arguments = [Swift.String](Swift.CommandLine.arguments.dropFirst())
        guard arguments.first == Institute.Catalog.option else {
            Lint.run(bundles: bundles)
            return
        }
        do throws(Institute.Error) {
            let request = try Institute.Catalog.Request(arguments: [Swift.String](arguments.dropFirst()))
            guard let bundle = bundles[.init(request.bundle)] else {
                throw .configuration("this runner does not bake bundle '\(request.bundle)'")
            }
            let catalog = Institute.Catalog(bundle)
            print(catalog.summary(of: request.bundle, for: request.kind))
            print("")
            for line in catalog.lines(for: request.kind) { print(line) }
        } catch {
            Console.Output.error("\(error)\n")
            Process.Exit.normal(1)
        }
    }
}
