#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Git
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {

        public static let `core seam` = Lint.Rule(
            .`core seam`,
            observe: { source, severity in
                Lint.Seam.observation(of: source, severity: severity, identifier: "core seam") { site in
                    guard let target = site.target, Lint.Seam.Manifest.isCore(target, in: site.manifest),
                        Lint.Seam.engines.contains(site.module) || Lint.Seam.interfaces.contains(site.module)
                            || Lint.Seam.platforms.contains(site.module)
                    else { return nil }
                    return Guidance.Rule<Lint.Place>.`core seam`.message(
                        "`\(site.module)` is imported by \(target), the package's core.",
                        fix: "move the code that needs it into `\(target) Store` or an "
                            + "adapter `\(target) <Framework>` behind a contract the core declares, and give the core its own type "
                            + "where it now names the module's."
                    )
                }
            }
        )
    }

    extension Lint.Rule {

        public static let `sql seam` = Lint.Rule(
            .`sql seam`,
            observe: { source, severity in
                Lint.Seam.observation(of: source, severity: severity, identifier: "sql seam") { site in
                    guard let target = site.target, target.hasSuffix(" SQL"), Lint.Seam.executors.contains(site.module)
                    else { return nil }
                    return Guidance.Rule<Lint.Place>.`sql seam`.message("`\(site.module)` is imported by \(target).")
                }
            }
        )
    }

    extension Lint.Rule {

        public static let `presentation seam` = Lint.Rule(
            .`presentation seam`,
            observe: { source, severity in
                Lint.Seam.observation(of: source, severity: severity, identifier: "presentation seam") { site in
                    guard site.isHost || site.target.map({ Lint.Seam.Manifest.isPresentation($0, in: site.manifest) }) == true,
                        Lint.Seam.isStorage(site.module), !Lint.Seam.isDebug(site.entry)
                    else { return nil }
                    let holder = site.isHost ? "a host" : site.target ?? "a target"
                    return Guidance.Rule<Lint.Place>.`presentation seam`.message("`\(site.module)` is imported by \(holder).")
                }
            }
        )
    }

    extension Lint.Rule {

        public static let `server seam` = Lint.Rule(
            .`server seam`,
            observe: { source, severity in
                Lint.Seam.observation(of: source, severity: severity, identifier: "server seam") { site in
                    guard let target = site.target, target.hasSuffix(" Server"), Lint.Seam.interfaces.contains(site.module)
                    else { return nil }
                    return Guidance.Rule<Lint.Place>.`server seam`.message("`\(site.module)` is imported by \(target).")
                }
            }
        )
    }

    extension Lint.Rule {

        public static let `store connection seam` = Lint.Rule(.`store connection seam`) { source in
            guard !Lint.Scope.Target.isTest(source.path), Lint.Scope.Target.named(source.path, suffix: " Store"),
                source.index.requirements["Interface"] != nil
            else { return [] }
            return Lint.Seam.Connection.Visitor.sites(in: source.tree).map { site in
                Lint.Rule.Site(
                    site,
                    found: "`\(site.name.text)` is public and takes a database or a connection, in a package whose contracts are the way in."
                )
            }
        }
    }

    extension Lint.Rule {

        public static let `target role` = Lint.Rule(
            .`target role`,
            observe: { source, severity in
                Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "target role") { manifest in
                    guard let product = Lint.Seam.Role.product(of: manifest) else { return [] }
                    let isLeaf = Lint.Seam.Role.isLeaf(manifest)
                    let isHost = Lint.Seam.Role.isHost(manifest)
                    let isInstance = Lint.Seam.Role.instance(of: manifest) != nil
                    let definition = Guidance.Rule<Lint.Place>.`target role`
                    return manifest.libraries.sorted().compactMap { target in
                        guard let node = manifest.declarations[target] else { return nil }
                        guard let role = Lint.Seam.Role.role(of: target, product: product) else {
                            return .init(
                                node: node,
                                message: definition.message(case: "no product name", ["target": target, "product": product])
                            )
                        }
                        let last = role.split(separator: " ").last.map(Swift::String.init) ?? role
                        let values = ["target": target, "role": last]
                        if Lint.Seam.Role.retired.contains(last) {
                            let retired = ["target": target, "role": last, "product": product]
                            return .init(node: node, message: definition.message(case: "retired role", retired))
                        }
                        if isHost, Lint.Seam.Role.hostForbidden.contains(last) {
                            return .init(node: node, message: definition.message(case: "product role in a host", values))
                        }
                        if isInstance, Lint.Seam.Role.instanceForbidden.contains(last) {
                            return .init(node: node, message: definition.message(case: "role in an instance", values))
                        }
                        if isLeaf, role.isEmpty || Lint.Seam.Role.rootOnly.contains(last) {
                            return .init(node: node, message: definition.message(case: "root role in a leaf", ["target": target]))
                        }
                        guard !isLeaf, Lint.Seam.Role.leaf.contains(last) || Lint.Seam.Role.heavy.contains(last) else {
                            return nil
                        }
                        return .init(node: node, message: definition.message(case: "leaf role in the root", ["target": target]))
                    }
                }
            }
        )
    }

    extension Lint.Rule {

        public static let `host boundary` = Lint.Rule(
            .`host boundary`,
            observe: { source, severity in
                if Lint.Seam.Manifest.prefix(of: source.path) == nil {
                    return Lint.Seam.Host.observation(of: source, severity: severity, identifier: "host boundary")
                }
                return Lint.Seam.observation(of: source, severity: severity, identifier: "host boundary") { site in
                    guard Lint.Seam.Role.isHost(site.manifest), let target = site.target,
                        Lint.Seam.hostForbidden.contains(site.module)
                    else { return nil }
                    return Guidance.Rule<Lint.Place>.`host boundary`.message(case: "import", ["module": site.module, "target": target])
                }
            }
        )
    }

    extension Lint.Rule {

        public static let `product edge` = Lint.Rule(
            .`product edge`,
            observe: { source, severity in
                Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "product edge") { manifest in
                    guard !Lint.Seam.Role.isHost(manifest) else { return [] }
                    let own = Swift::Set(manifest.packages.filter { $0.path != nil }.map(\.identity))
                        .union(Lint.Seam.Role.instance(of: manifest).map { [$0.product] } ?? [])
                    return Lint.Seam.Manifest.targets(of: manifest).sorted().flatMap { target in
                        (manifest.dependencies[target] ?? []).compactMap { dependency -> Lint.Seam.Manifest.Finding? in
                            guard let package = dependency.package, !own.contains(package), !Lint.Seam.Role.isLibrary(package, in: manifest)
                            else { return nil }
                            let primary = Lint.Seam.Role.words(of: package).joined(separator: " ")
                            guard dependency.name != primary, dependency.name != primary + " API" else { return nil }
                            let role = Lint.Seam.Role.role(of: dependency.name, product: primary).map { "`\($0)`" } ?? "product"
                            return .init(
                                node: dependency.node,
                                message: Guidance.Rule<Lint.Place>.`product edge`.message(
                                    case: "another product's target",
                                    ["target": target, "dependency": dependency.name, "role": role, "primary": primary]
                                )
                            )
                        }
                    }
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `intents store` = Lint.Rule(
            .`intents store`,
            observe: { source, severity in
                Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "intents store") { manifest in
                    Lint.Seam.Manifest.targets(of: manifest).sorted().filter { $0 == "Intents" || $0.hasSuffix(" Intents") }
                        .flatMap { target in
                            (manifest.dependencies[target] ?? []).compactMap { dependency -> Lint.Seam.Manifest.Finding? in
                                let last = dependency.name.split(separator: " ").last.map(Swift::String.init) ?? ""
                                guard ["Store", "SQL", "Schema"].contains(last) else { return nil }
                                return .init(
                                    node: dependency.node,
                                    message: Guidance.Rule<Lint.Place>.`intents store`.message(
                                        here: "`\(target)` depends on `\(dependency.name)`; call a contract, "
                                            + "and let the app's composition plug the store in."
                                    )
                                )
                            }
                        }
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `leaf root` = Lint.Rule(
            .`leaf root`,
            observe: { source, severity in
                Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "leaf root") { manifest in
                    guard manifest.nested, let name = manifest.name else { return [] }
                    var words = name.split(separator: "-").map(Swift::String.init)
                    guard words.count > 1, let last = words.last, Lint.Seam.Role.leaves.contains(last) else { return [] }
                    words.removeLast()
                    let root = words.joined(separator: "-")
                    return manifest.packages.compactMap { package in
                        guard let url = package.url,
                            Swift::String(package.identity.map { $0 == "." ? "-" : $0 }) == root
                        else { return nil }
                        return .init(
                            node: package.node,
                            message: Guidance.Rule<Lint.Place>.`leaf root`.message(
                                case: "named by URL",
                                ["root": package.identity, "name": name, "url": url.description]
                            )
                        )
                    }
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `dependencies import` = Lint.Rule(
            .`dependencies import`,
            observe: { source, severity in
                Lint.Seam.observation(of: source, severity: severity, identifier: "dependencies import") { site in
                    guard ["Dependency", "Dependencies", "DependenciesMacros"].contains(site.module), let target = site.target,
                        !site.manifest.executables.contains(target), !site.manifest.libraries.contains(site.module),
                        !Lint.Seam.isModelEnvironment(source.index)
                    else { return nil }
                    let role = target.split(separator: " ").last.map(Swift::String.init) ?? target
                    guard !["Dependency", "Feature", "App", "Server"].contains(role) else { return nil }
                    return Guidance.Rule<Lint.Place>.`dependencies import`.message(
                        here: "`\(target)` imports `\(site.module)`; take what it needs as a parameter."
                    )
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `host repository` = Lint.Rule(
            .`host repository`,
            observe: { source, severity in
                Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "host repository") { manifest in
                    guard Lint.Seam.Role.isHost(manifest), let name = manifest.name else { return [] }
                    let definition = Guidance.Rule<Lint.Place>.`host repository`
                    var findings: [Lint.Seam.Manifest.Finding] = manifest.packages.compactMap { package in
                        let last = package.identity.split(separator: "-").last.map(Swift::String.init) ?? ""
                        let owner = package.url.flatMap(Lint.Seam.Role.owner(of:))
                        let library = owner.map { Lint.Seam.Role.libraries.contains($0) } ?? false
                        let leaf = !library && package.identity.contains("-") && Lint.Seam.Role.leaves.contains(last)
                        let outside = package.path == nil && !(owner.map { Lint.Seam.Role.products.contains($0) } ?? false)
                        guard leaf || outside else { return nil }
                        return .init(
                            node: package.node,
                            message: definition.message(
                                here: "`\(name)` depends on `\(package.identity)`, "
                                    + (leaf ? "a leaf; depend on its root." : "a library from outside; use a rule.codes library.")
                            )
                        )
                    }
                    guard let anchor = manifest.anchor else { return findings }
                    if manifest.executables.isEmpty {
                        findings.append(.init(node: anchor, message: definition.message(here: "`\(name)` has no executable target.")))
                    }
                    if manifest.tests.isEmpty {
                        findings.append(.init(node: anchor, message: definition.message(here: "`\(name)` has no test target.")))
                    }
                    return findings
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `instance dependency` = Lint.Rule(
            .`instance dependency`,
            observe: { source, severity in
                Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "instance dependency") { manifest in
                    guard !Lint.Seam.Role.isHost(manifest) else { return [] }
                    let own = Lint.Seam.Role.instance(of: manifest)
                    return manifest.packages.compactMap { package in
                        guard let code = Lint.Seam.Role.code(of: package.identity),
                            own.map({ "\($0.code).\($0.product)" != package.identity }) ?? true
                        else { return nil }
                        return .init(
                            node: package.node,
                            message: Guidance.Rule<Lint.Place>.`instance dependency`.message(
                                here: "`\(manifest.name ?? "")` depends on the instance `\(package.identity)` (`\(code)`); "
                                    + "move what it needs into the product root, or compose the two in a host repository."
                            )
                        )
                    }
                }
            }
        )
    }
#endif
