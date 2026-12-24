#if Command
    import File_System
    import Rule
    import Rule_Compare
    import Rule_Composition
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        struct Measuring: Sendable {
            let graph: [Swift.String: Rule::Rule.Composition.Plan.Node]
            let compiler: Swift.String
            let machine: Swift.String

            init(graph: [Swift.String: Rule::Rule.Composition.Plan.Node], version: Swift.String, machine: Swift.String) {
                self.graph = graph
                self.compiler = Self.compiler(in: version)
                self.machine = machine
            }
        }
    }

    extension Rule.Application.Sweep.Measuring {
        static func compiler(in text: Swift.String) -> Swift.String {
            text.split(separator: "\n").first { $0.lowercased().contains("swift version") }.map(Swift.String.init) ?? ""
        }

        static func check(_ method: Rule::Rule.Sweep.Method, _ settings: [Swift.String]) -> Swift.String {
            let listing = Rule.Application.Version.listing
            let version = listing.isEmpty ? "\(method.rawValue):commit \(Rule.Application.Version.built)" : method.version(listing: listing)
            return (settings + [version]).joined(separator: " ")
        }

        static func settings(platform: Swift.String, configuration: Swift.String, defaults: Swift.Bool, untraited: [Swift.String]) -> [Swift.String] {
            [platform, configuration] + (defaults ? ["default-traits"] : [])
                + (untraited.isEmpty ? [] : ["without-traits:\(untraited.sorted().joined(separator: ","))"])
        }

        func measurement(
            of name: Swift.String,
            check: Swift.String,
            roots: [Swift.String],
            checkouts: Swift.String
        ) -> Sweep::Sweep.Measurement? {
            guard let subject = Rule::Rule.Sweep.Subject(name, in: graph) else { return nil }
            return subject.measurement(
                resolved: subject.outside.isEmpty ? [:] : Self.resolved(subject.outside, roots: roots, checkouts: checkouts),
                compiler: compiler,
                machine: machine,
                check: check
            )
        }

        static func resolved(_ named: [Swift.String], roots: [Swift.String], checkouts: Swift.String) -> [Swift.String: Swift.String] {
            let pins = roots.compactMap { root -> Rule::Rule.Compare.Pins? in
                guard let text = text(at: "\(root)/Package.resolved") else { return nil }
                do throws(Rule::Rule.Error) { return try .init(json: text) } catch { return nil }
            }
            var found: [Swift.String: Swift.String] = [:]
            var next = named
            while let repository = next.popLast() {
                guard found[repository] == nil, let slug = Rule::Rule.Repository.Slug(repository) else { continue }
                let pin = pins.lazy.compactMap { $0[slug] }.first
                found[repository] = pin.map { "\($0.revision)" } ?? "unresolved"
                guard let pin, let manifest = text(at: "\(checkouts)/\(pin.checkout)/Package.swift") else { continue }
                next += Rule::Rule.Composition.repositories(namedIn: manifest).filter { name in
                    Rule::Rule.Repository.Slug(name).map { slug in pins.contains { $0[slug] != nil } } ?? false
                }
            }
            return found
        }

        private static func text(at file: Swift.String) -> Swift.String? {
            do {
                let path = try Rule.Application.Compose.path(file)
                guard File(path).stat.isFile else { return nil }
                return try Rule::Rule.Composition.text(at: path)
            } catch {
                return nil
            }
        }
    }
#endif
