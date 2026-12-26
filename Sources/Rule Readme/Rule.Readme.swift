#if Command
    internal import Cardinal
    internal import Package
    package import Rule
    package import Rule_Laws
    internal import Markdown

    extension Rule {
        package enum Readme {}
    }

    extension Rule.Readme {
        package static let listed: Swift.Set<Swift.String> = ["struct", "enum", "class", "actor", "protocol", "typealias", "macro"]

        package static func render(
            repository: Rule.Repository.Slug,
            row: Rule.Inventory.Row?,
            manifest: Manifest,
            interface: Interface?,
            contracts: [Contract] = [],
            offer: Offer? = nil,
            laws: Rule.Laws,
            clashes: [Clash] = [],
            carried: [Clash] = [],
            existing: Swift.String? = nil,
            earlier: Swift.String? = nil
        ) -> Swift.String {
            let name = repository.name
            var lines: [Swift.String] = ["# \(name)", ""]
            if let vendor = row?.vendor, !vendor.isEmpty { lines += [unofficial(vendor), ""] }
            if let description = row?.description, !description.isEmpty { lines += [description, ""] }
            if let kind = row?.kind, !kind.isEmpty { lines += ["Class: \(kind).", ""] }
            func section(_ section: Section, _ items: [Swift.String]) {
                guard !items.isEmpty else { return }
                lines += [section.rawValue, ""] + items.map { "- \($0)" } + [""]
            }
            if row?.visibility != "private" { lines += [licence(offer), ""] }
            section(.install, install(repository: repository, package: name, manifest: manifest))
            var said: Swift.Set<Clash> = []
            for clash in clashes + carried where said.insert(clash).inserted {
                lines += beside(clash, repository: repository, package: name, manifest: manifest)
            }
            section(.products, manifest.products.map { "\(code($0.name)) (\($0.kind))" })
            section(.traits, manifest.traits.map { code($0) })
            section(.platforms, manifest.platforms)
            if let interface {
                let modules = interface.modules.map { module in
                    (module.name, module.symbols.filter { listed.contains($0.kind) }.sorted { $0.name < $1.name })
                }
                .filter { !$0.1.isEmpty }
                if !modules.isEmpty {
                    lines += [Section.interface.rawValue, ""]
                    for (module, symbols) in modules {
                        lines += ["### \(module)", ""] + symbols.map { "- \(code($0.name)) (\($0.kind))" } + [""]
                    }
                }
            }
            if !contracts.isEmpty {
                lines += [Section.operations.rawValue, ""]
                for contract in contracts {
                    lines += ["### \(code(contract.name))", ""]
                    for operation in contract.operations {
                        let route = [operation.method, operation.path?.text].compactMap(\.self).joined(separator: " ")
                        let written = [route.isEmpty ? nil : code(route), operation.isUnread ? "route not read" : nil].compactMap(\.self)
                        let stated = written.isEmpty ? "" : ": " + written.joined(separator: ", ")
                        lines.append("- \(code(operation.name))\(stated)")
                    }
                    lines.append("")
                }
            }
            section(.laws, laws.names.map(code))
            section(.later, (row?.later ?? []).map(answer))
            for kept in Kept.allCases {
                if let text = kept.section(in: existing) ?? kept.section(in: earlier) { lines += [text, ""] }
            }
            while lines.last?.isEmpty == true { lines.removeLast() }
            return lines.joined(separator: "\n") + "\n"
        }
    }

    extension Rule.Readme {
        package static func code(_ text: Swift.String) -> Swift.String {
            let fence = Swift.String(repeating: "`", count: Int(clamping: Markdown.Writer.longest(of: "`", in: text)) + 1)
            let pad = text.hasPrefix("`") || text.hasSuffix("`") ? " " : ""
            return fence + pad + text + pad + fence
        }
    }

    extension Rule.Readme {
        package static func findings(existing: Swift.String?, generated: Swift.String, earlier: Swift.String? = nil, stale: Swift.Bool = false) -> [Finding] {
            var findings: [Finding] = []
            if stale {
                findings.append(.interfaceStale)
            } else if existing != generated {
                findings.append(.differs)
                let handwritten = handwritten(in: existing)
                if !handwritten.isEmpty { findings.append(.handwritten(handwritten)) }
            }
            for kept in Kept.allCases where kept.section(in: existing) == nil && kept.section(in: earlier) != nil {
                findings.append(.lost(kept))
            }
            return findings
        }

        package static func bullets(in text: Swift.String) -> [Swift.String] {
            var bullets: [Swift.String] = []
            var inside = false
            var fence = Fence()
            for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
                if fence.holds(line) { continue }
                if line.hasPrefix("## ") {
                    inside = line.trimmingSuffix(while: { $0 == " " }) == Section.laws.rawValue
                    continue
                }
                guard inside else { continue }
                if line.hasPrefix("- ") {
                    bullets.append(Swift.String(line.dropFirst(2)))
                } else if line.hasPrefix(" "), !line.allSatisfy({ $0 == " " }), !bullets.isEmpty {
                    bullets[bullets.endIndex - 1] += " " + line.drop { $0 == " " }
                }
            }
            return bullets
        }
    }

    extension Rule.Readme {
        package static let commercial: Swift.String = "https://rule.codes/licence"

        package static func licence(_ offer: Offer?) -> Swift.String {
            let price = offer?.price.map { ", from \($0) a year" } ?? ""
            return "Licence: AGPL 3.0 only, or the [commercial licence](\(commercial))\(price)."
        }

        static let vendored: Swift.String = "An unofficial interface for the "

        package static func unofficial(_ vendor: Swift.String) -> Swift.String {
            "\(vendored)\(vendor) API. Not affiliated with \(vendor)."
        }

        package static func beside(_ clash: Clash, repository: Rule.Repository.Slug, package: Swift.String, manifest: Manifest) -> [Swift.String] {
            guard !clash.shares(packageNameOf: repository) else {
                let alias = clash.module.map { " and give its \(code($0)) module an alias with `moduleAliases`" } ?? ""
                return [
                    "\(Clash.named), so an app that takes this package, directly or through "
                        + "another, and also wants \(clash.other) must take \(clash.other) as a copy or fork under another name\(alias).",
                    "",
                ]
            }
            guard let module = clash.module else { return [] }
            let opening = "\(Clash.shared)\(code(module)) here has the same name as the one of \(clash.other)"
            func line(_ product: Package::Package.Product.Name, _ package: Swift.String, _ new: Swift.String) -> [Swift.String] {
                let line = ".product(name: \"\(product.underlying)\", package: \"\(package)\", moduleAliases: [\"\(module)\": \"\(new)\"])"
                return ["\(opening); to use both, write:", "", code(line), ""]
            }
            switch clash.alias {
            case .theirs(let new): return line(clash.product ?? .init(_unchecked: module), clash.package, new)
            case .ours(let new): return line(.init(_unchecked: manifest.libraries.first ?? module), package, new)
            case .unknown: return ["\(opening), and no alias is known to build both into one app.", ""]
            }
        }

        package static func answer(_ later: Rule.Inventory.Row.Later) -> Swift.String {
            "\(later.follows ? "Follows" : "Does not follow") \(later.document): \(later.reason)"
        }

        package static func install(repository: Rule.Repository.Slug, package: Swift.String, manifest: Manifest) -> [Swift.String] {
            let libraries = manifest.libraries
            guard !libraries.isEmpty else { return [] }
            return [code(".package(url: \"https://github.com/\(repository)\", branch: \"main\")")]
                + libraries.map { library in
                    let product = code(".product(name: \"\(library)\", package: \"\(package)\")")
                    guard let trait = manifest.trait(of: library) else { return product }
                    let traits = manifest.enabled.isEmpty ? "" : ".defaults, "
                    return "\(product), which needs \(code("traits: [\(traits)\"\(trait)\"]")) on the `.package` line"
                }
        }
    }
#endif
