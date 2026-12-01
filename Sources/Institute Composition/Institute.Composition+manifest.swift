import File_System
public import Institute_Model
public import Package_Manager

extension Institute.Composition {
    /// The manifest of the root package: every member by path with every trait it declares, one target over every member's sources, and one
    /// test target for each member that has tests.
    ///
    /// GAP(package-manager): a manifest written from a value belongs beside `Package.Manifest.Redirection.clause`.
    ///
    /// - Parameter name: The root package's name. It is the name of the composition's directory, which is the
    ///   package's identity.
    public func manifest(name: Package.Name) -> Swift.String {
        var text = """
            // swift-tools-version: \(tools)
            \(Self.mark)

            import PackageDescription

            let package = Package(
                name: \(Self.literal("\(name)")),

            """
        let platforms = platforms
        if !platforms.isEmpty {
            text += "    platforms: [\n"
            for platform in platforms {
                text += "        .\(platform.platform)(\(Self.literal("\(platform.version)"))),\n"
            }
            text += "    ],\n"
        }
        text += "    dependencies: [\n"
        for member in members {
            let declared = member.manifest.traits.map { "\($0.name)" }.filter { $0 != "default" }.sorted()
            let traits = self.traits == .declared && member.traited ? declared : []
            let stated = ([".defaults"] + traits.map(Self.literal)).joined(separator: ", ")
            text += "        .package(path: \(Self.literal("\(Self.packages)/\(member.name)"))"
            text += traits.isEmpty ? "),\n" : ", traits: [\(stated)]),\n"
        }
        text += "    ],\n    targets: [\n"
        text += "        .target(\n            name: \(Self.literal(Self.sources)),\n            dependencies: [\n"
        for member in members where member.hasSources {
            text += Self.product(member.sourcesProduct, of: member)
        }
        text += "            ],\n            path: \(Self.literal("Sources/\(Self.sources)"))\n        ),\n"
        for member in members where !member.tests.isEmpty {
            text += "        .testTarget(\n            name: \(Self.literal("\(member.suite)")),\n            dependencies: [\n"
            text += Self.product(member.testsProduct, of: member)
            text += "            ],\n            path: \(Self.literal("Tests/\(member.name)"))\n        ),\n"
        }
        text += "    ]\n)\n"
        return text
    }

    /// The highest tools version of the members: the root package's own.
    public var tools: Version.Tools {
        members.map(\.manifest.toolsVersion).max() ?? .init(major: 6, minor: 0)
    }

    /// For each platform a member states, the highest of the versions the members state: a package cannot depend
    /// on one that needs a later version than its own.
    public var platforms: [SupportedPlatform] {
        var highest: [Platform: Version.Tools] = [:]
        for member in members {
            for stated in member.manifest.platforms ?? [] {
                if let known = highest[stated.platform], known >= stated.version { continue }
                highest[stated.platform] = stated.version
            }
        }
        return highest.keys.sorted { $0.rawValue < $1.rawValue }.compactMap { platform in
            highest[platform].map { .init(platform: platform, version: $0) }
        }
    }

    private static func product(_ product: Product.Name, of member: Member) -> Swift.String {
        "                .product(name: \(literal("\(product)")), package: \(literal("\(member.name)"))),\n"
    }

    /// A text as a string literal of Swift.
    ///
    /// GAP(package-manager): `Package.Manifest.Redirection.clause(path:)` escapes the same way, for a path only.
    static func literal(_ text: Swift.String) -> Swift.String {
        var literal = "\""
        for character in text {
            switch character {
            case "\\": literal += "\\\\"
            case "\"": literal += "\\\""
            case "\n": literal += "\\n"
            default: literal.append(character)
            }
        }
        return literal + "\""
    }
}
