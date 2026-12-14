package import Lint
internal import Linter_Rule_Scope
package import SwiftSyntax

extension Lint.Seam.Manifest {

    package struct Finding: Sendable {
        package let node: Syntax
        package let message: Swift::String

        package init(node: Syntax, message: Swift::String) {
            self.node = node
            self.message = message
        }
    }
}

extension Lint.Seam.Manifest {

    package static func observation(
        of source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity,
        identifier: Swift::String,
        findings: (Lint.Seam.Manifest) -> [Finding]
    ) -> Lint.Rule.Observation {
        guard let prefix = prefix(of: source.path.underlying) else {
            return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
        let manifest = read(source.tree, nested: !prefix.isEmpty)
        if let shape = manifest.unsupported {
            return Lint.Rule.Observation(findings: [], coverage: .unmeasured(.unsupportedSourceShape(shape)))
        }
        let records = findings(manifest).map { finding in
            Lint.Scope.record(at: finding.node, in: source, severity: severity, identifier: identifier, message: finding.message)
        }
        return Lint.Rule.Observation(findings: records, coverage: .measured)
    }

    package static func layers(_ manifest: Lint.Seam.Manifest) -> [Finding] {
        guard let product = Lint.Seam.Role.product(of: manifest) else { return [] }
        var findings: [Finding] = []
        for target in targets(of: manifest).sorted() {
            guard let role = Lint.Seam.Role.role(of: target, product: product) else { continue }
            for dependency in manifest.dependencies[target] ?? [] {
                guard let used = Lint.Seam.Role.role(of: dependency.name, product: product),
                    !Lint.Seam.Role.admits(role, used)
                else { continue }
                findings.append(
                    Finding(
                        node: dependency.node,
                        message: "[layer import] [L1] [L7] [V3]: `\(target)` depends on `\(dependency.name)`. A Feature works through "
                            + "the core's client contracts, `Words`, `View` and `Dependency`; a view adds only features and views; "
                            + "an adapter or use case never uses a `Store`; a `Store` never uses a feature, view or "
                            + "composition. Fix: depend on the contract, and let the "
                            + "composition (`\(product) App`, `\(product) Server`) plug the implementation in."
                    )
                )
            }
        }
        return findings
    }
}

extension Lint.Seam.Role {

    package static func admits(_ role: Swift::String, _ used: Swift::String) -> Swift::Bool {
        if role == "Schema" {
            return !used.isEmpty && used != "SQL" && used != "Store" && !isFeature(used) && !isView(used) && !leaf.contains(used)
        }
        if role == "View" { return ["", "Words", "View"].contains(used) }
        if isFeature(role) { return ["", "Words", "View", "Dependency"].contains(used) || isFeature(used) }
        if isView(role) { return ["", "Words", "View", "Dependency"].contains(used) || isFeature(used) || isView(used) }
        if isAdapter(role) { return used != "Store" }
        if role == "Store" { return !isFeature(used) && !isView(used) && !leaf.contains(used) }
        return true
    }
}
