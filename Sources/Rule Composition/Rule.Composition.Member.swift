#if Command
    package import File_System
    package import Package_Manager
    package import Package_Manager_Model
    package import Rule
    internal import Package

    extension Rule.Composition {
        package struct Member: Swift.Sendable {
            package var name: Package.Name
            package var checkout: File.Directory
            package var entries: [Swift.String]
            package var manifest: Package.Manifest.Evaluation
            package let implicit: [Package.Target.Name]
            package var tested: Swift.Bool = true
            package var traited: Swift.Bool = true
            package var forked: Swift.Bool = false
            package var launched: Swift.Bool = true

            package init(
                name: Package.Name,
                checkout: File.Directory,
                entries: [Swift.String],
                manifest: Package.Manifest.Evaluation
            ) {
                self.name = name
                self.checkout = checkout
                self.entries = entries
                self.manifest = manifest
                self.implicit = Self.implicit(in: manifest, at: checkout)
            }
        }
    }

    extension Rule.Composition.Member {
        package init(checkout: File.Directory, manager: Package.Manager = .init(), scratch: Swift.String? = nil, cache: File.Directory? = nil) throws(Rule.Error) {
            let root = "\(checkout.path)"
            guard let location = Package.Manifest.Dependency.Location(root) else {
                throw .configuration("\(root) has no name to give the package")
            }
            let listed: [File.Directory.Entry]
            do throws(File.Directory.Contents.Error) {
                listed = try File.Directory.Contents.list(at: checkout)
            } catch {
                throw .filesystem("cannot list \(root): \(error)")
            }
            let manifest: Package.Manifest.Evaluation
            do throws(Package.Manager.Error) {
                manifest = try manager.evaluation(at: checkout, scratch: scratch, cache: cache)
            } catch {
                switch error {
                case .command(_, let stderr):
                    throw .process("cannot read the manifest of \(root):\n\(Swift.String(decoding: stderr, as: Swift.UTF8.self))")

                default:
                    throw .process("cannot read the manifest of \(root): \(error)")
                }
            }
            self.init(
                name: .init(_unchecked: Package.Manifest.Clause.identity(ofURL: location)),
                checkout: checkout,
                entries: listed.map { Swift.String(lossy: $0.name) },
                manifest: manifest
            )
        }
    }

    extension Rule.Composition.Member {
        package var optional: [Swift.String] {
            manifest.traits.map { "\($0.name)" }.filter { $0 != "default" }.sorted()
        }

        package var hasSources: Swift.Bool {
            manifest.targets.contains { $0.kind == .regular && !implicit.contains($0.name) }
        }

        static let mains: Swift.Set<Swift.String> = ["main.swift", "main.c", "main.cc", "main.cpp", "main.cxx", "main.m", "main.mm", "main.s"]

        static func implicit(in manifest: Package.Manifest.Evaluation, at checkout: File.Directory) -> [Package.Target.Name] {
            manifest.targets.filter { $0.kind == .regular && holdsMain($0, at: checkout) }.map(\.name)
        }

        static func folders(of target: Package.Manifest.Target) -> [Swift.String] {
            target.path.map { [$0.string] } ?? ["Sources", "Source", "src", "srcs"].map { "\($0)/\(target.name)" }
        }

        static func folder(of target: Package.Manifest.Target, at checkout: File.Directory) -> Swift.String {
            let folders = folders(of: target)
            let found = folders.first { folder in
                do {
                    return File(try Rule.Composition.path("\(checkout.path)/\(folder)")).stat.isDirectory
                } catch {
                    return false
                }
            }
            return found ?? target.path?.string ?? "Sources/\(target.name)"
        }

        static func holdsMain(_ target: Package.Manifest.Target, at checkout: File.Directory) -> Swift.Bool {
            folders(of: target).contains { folder in
                let entries: [File.Directory.Entry]
                do {
                    let directory = File.Directory(try Rule.Composition.path("\(checkout.path)/\(folder)"))
                    guard File(directory.path).stat.isDirectory else { return false }
                    entries = try directory.walk()
                    return entries.contains { entry in
                        guard entry.type == .file, mains.contains(Swift.String(lossy: entry.name).lowercased()), let path = entry.validPath else {
                            return false
                        }
                        return Rule.Composition.built(path, of: target, at: directory)
                    }
                } catch {
                    return false
                }
            }
        }

        package static func tested(_ name: Package.Name, without: [Swift.String], with: [Swift.String]) -> Swift.Bool {
            !without.contains("\(name)") && (with.isEmpty || with.contains("\(name)"))
        }

        package var omitted: [Package.Manifest.Target] {
            tested ? [] : manifest.targets.filter { $0.kind == .test }
        }

        package var executables: [Package.Product.Name] {
            guard launched else { return [] }
            let declared = manifest.products.filter { $0.kind == .executable }
            var covered: Swift.Set<Package.Target.Name> = []
            for product in declared { covered.formUnion(product.targets) }
            let added = manifest.targets.filter { ($0.kind == .executable || implicit.contains($0.name)) && !covered.contains($0.name) }
            let names = declared.map { "\($0.name)" } + added.map { "\($0.name)" }
            return names.sorted().map { Package.Product.Name(_unchecked: $0) }
        }

        package var libraries: [Package.Product.Name] {
            guard launched else { return [] }
            return manifest.products.filter { $0.kind == .library(.dynamic) }.map(\.name).sorted { "\($0)" < "\($1)" }
        }

        package var tests: [Package.Manifest.Target] {
            let omitted = Swift.Set(omitted.map(\.name))
            return manifest.targets.filter { $0.kind == .test && !omitted.contains($0.name) }
        }

        package var twins: [Package.Manifest.Target] {
            var wanted: Swift.Set<Package.Target.Name> = []
            for test in tests { wanted.formUnion(Self.local(of: test)) }
            return manifest.targets.filter { target in
                guard wanted.contains(target.name) else { return false }
                return target.kind == .macro || (target.kind == .executable && !Self.holdsMain(target, at: checkout))
            }
        }

        static func local(of target: Package.Manifest.Target) -> [Package.Target.Name] {
            target.dependencies.compactMap { dependency in
                switch dependency {
                case .target(let name): name
                case .byName(let name): .init(_unchecked: name)
                case .product: nil
                }
            }
        }

        package var manifests: [Swift.String] {
            entries.filter(Package.Manifest.Identity.Conflict.isRootManifest(_:)).sorted()
        }

        package var linked: [Swift.String] {
            let kept: Swift.Set<Swift.String> = ["Package.resolved", ".build", ".git", ".swiftpm", Rule.Composition.testable]
            return entries.filter { !kept.contains($0) && !Package.Manifest.Identity.Conflict.isRootManifest($0) }.sorted()
        }

        package var suite: Package.Target.Name { Self.suite(of: name) }

        package static func suite(of name: Package.Name) -> Package.Target.Name {
            .init(_unchecked: "\("\(name)".replacing(".", with: "-")) (package)")
        }

        package var products: Rule.Composition.Products { .init(member: name) }

        package static func twin(of macro: Package.Target.Name) -> Package.Target.Name { .init(_unchecked: "\(macro) (testable)") }

        package static func module(of target: Package.Target.Name) -> Swift.String {
            Package::Package.Module(of: "\(target)").name
        }
    }
#endif
