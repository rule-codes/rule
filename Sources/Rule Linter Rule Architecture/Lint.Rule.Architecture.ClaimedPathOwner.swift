#if Command
    internal import Lint
    internal import Package
    internal import Rule
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal func architectureClaims(
        _ declaration: Manifest.Facts.Declaration,
        repository: Rule.Repository.Coordinate,
        extendsStandard: Swift::Bool = false
    ) -> Swift::Bool {
        let name = Package.Name(_unchecked: repository.name)
        if Manifest.concepts(of: name).contains(Package.Concept(type: declaration.path)) { return true }
        if extendsStandard, repository.kind == .composition,
            (1..<declaration.path.count).contains(where: { end in
                Package.Concept(type: declaration.path[..<end]) == Manifest.concept(of: name)
            })
        {
            return true
        }
        if architectureCompositionNamespace(Swift::Array(declaration.path.dropLast()), repository: repository) {
            return true
        }
        let words = architectureClaimWords(of: name)
        guard words.count >= 2, declaration.path.count >= 2, let root = declaration.path.first,
            words[0] == Package.Concept(type: [root]).text + "er"
        else { return false }
        let rest = words.dropFirst().joined()
        return (2...declaration.path.count).contains { end in
            Package.Concept(type: declaration.path[1..<end]).text == rest
        }
    }

    internal func architectureImportsItsStandard(
        _ modules: some Swift::Sequence<Swift::String>,
        repository: Rule.Repository.Coordinate
    ) -> Swift::Bool {
        let concept = Manifest.concept(of: Package.Name(_unchecked: repository.name)).text
        let key = Package::Package.Module(of: concept).name.filter { $0.isLetter || $0.isNumber }
        return modules.contains { module in
            let text = Swift::String(module.lowercased().filter { $0.isLetter || $0.isNumber })
            return text.count > key.count && text.hasPrefix(key)
        }
    }

    internal func architectureClaimWords(of name: Package.Name) -> [Swift::String] {
        if let vendor = ManifestVendor(name) { return vendor.claim }
        let publisher = Rule.Repository.Name.namespace(name.underlying) ?? Rule.Repository.Name.vendor(name.underlying)
        return architecturePackageWords(of: publisher.map { Package.Name(_unchecked: $0) } ?? name)
    }

    internal func architecturePackageWords(of name: Package.Name) -> [Swift::String] {
        let words = name.underlying.split(separator: "-").map { Package.Concept(type: [$0]).text }
        return words.joined() == Package.Concept(name).text ? words : Swift::Array(words.dropFirst())
    }

    internal func architectureCompositionNamespace(
        _ path: [Swift::String],
        repository: Rule::Rule.Repository.Coordinate
    ) -> Swift::Bool {
        guard repository.kind == .composition, path.count >= 2 else { return false }
        let packageKey = Package.Concept(Package.Name(_unchecked: repository.name)).text
        for start in 1..<path.count {
            for end in (start + 1)...path.count where Package.Concept(type: path[start..<end]).text == packageKey {
                return true
            }
        }
        return false
    }
#endif
