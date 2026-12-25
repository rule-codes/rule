#if Command
    package import Package
    package import Rule

    extension Rule.Readme {
        package struct Clash: Swift.Sendable, Swift.Hashable {
            package enum Alias: Swift.Sendable, Swift.Hashable {
                case theirs(Swift.String)
                case ours(Swift.String)
                case unknown
            }

            package let other: Swift.String
            package let module: Swift.String?
            package let alias: Alias
            package let product: Package::Package.Product.Name?

            package init(other: Swift.String, module: Swift.String?, alias: Alias, product: Package::Package.Product.Name? = nil) {
                self.other = other
                self.module = module
                self.alias = alias
                self.product = product
            }
        }
    }

    extension Rule.Readme.Clash {
        static let named: Swift.String = "SwiftPM knows a package by the last part of its address"

        static let shared: Swift.String = "Module "

        package init?(_ entry: Swift.Substring) {
            let words = entry.split(separator: " ")
            guard words.count == 3 || words.count == 4, words[0].split(separator: "/").count == 2 else { return nil }
            let alias: Alias =
                if words[2] == "-" {
                    .unknown
                } else if words[2].hasPrefix("ours:") {
                    .ours(Swift.String(words[2].dropFirst(5)))
                } else {
                    .theirs(Swift.String(words[2]))
                }
            self.init(other: Swift.String(words[0]), module: words[1] == "-" ? nil : Swift.String(words[1]), alias: alias, product: words.count == 4 ? .init(_unchecked: Swift.String(words[3])) : nil)
        }

        package static func stated(_ text: Swift.String?, of repository: Rule.Repository.Slug) throws(Rule.Error) -> [Self] {
            var clashes: [Self] = []
            for entry in (text ?? "").split(separator: ";") {
                guard let clash = Self(entry) else {
                    throw .configuration("\(repository) states the clash \"\(entry)\", which is not owner/repo Module Alias")
                }
                clashes.append(clash)
            }
            return clashes
        }

        package var package: Swift.String {
            other.split(separator: "/").last.map(Swift.String.init) ?? other
        }

        package func shares(packageNameOf repository: Rule.Repository.Slug) -> Swift.Bool {
            package.lowercased() == repository.name.lowercased()
        }

        package static func carried(
            by repository: Rule.Repository.Slug,
            takes: [Swift.String: [Swift.String]],
            stated: (Swift.String) -> Swift.String?
        ) throws(Rule.Error) -> [Self] {
            var seen: Swift.Set<Swift.String> = [repository.description]
            var left = takes[repository.description] ?? []
            var carried: Swift.Set<Self> = []
            while let beneath = left.popLast() {
                guard seen.insert(beneath).inserted else { continue }
                left += takes[beneath] ?? []
                guard let below = Rule.Repository.Slug(beneath) else { continue }
                let clashes = try Self.stated(stated(beneath), of: below)
                carried.formUnion(clashes.filter { !$0.shares(packageNameOf: below) })
            }
            return carried.sorted { ($0.module ?? "", $0.other) < ($1.module ?? "", $1.other) }
        }
    }
#endif
