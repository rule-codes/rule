#if Command
    package import Path
    public import Cardinal
    internal import Lint
    internal import Lint_Place
    public import Rule

    extension Rule {
        public enum Concept {}
    }

    extension Rule.Concept {
        package static let values: [Swift::String: Swift::String] = [
            "path": "File.Path",
            "filepath": "File.Path",
            "directory": "File.Directory",
            "folder": "File.Directory",
            "iban": "ISO_13616_1.IBAN",
            "url": "RFC_3986.URI",
            "digest": "NIST.FIPS.`180`.Digest",
            "sha256": "NIST.FIPS.`180`.Digest",
            "email": "EmailAddress",
            "uuid": "IETF.RFC.`9562`.UUID",
            "language": "IETF.RFC.`5646`.Tag",
            "lang": "IETF.RFC.`5646`.Tag",
            "country": "ISO.`3166`.`1`.Code",
            "date": "ISO.`8601`.`1`.CalendarDate",
            "timestamp": "RFC_3339.DateTime",
            "host": "RFC_3986.URI.Host",
            "domain": "Domain",
            "mimetype": "RFC_9110.MediaType",
            "mediatype": "RFC_9110.MediaType",
            "contenttype": "RFC_9110.MediaType",
            "version": "Version",
            "uri": "RFC_3986.URI",
            "link": "RFC_3986.URI",
            "file": "Path",
            "filename": "Path.Component",
            "checksum": "NIST.FIPS.`180`.Digest",
            "created": "RFC_3339.DateTime",
            "createdat": "RFC_3339.DateTime",
            "modified": "RFC_3339.DateTime",
            "published": "RFC_3339.DateTime",
            "expires": "RFC_3339.DateTime",
            "currency": "ISO_4217.Code",
            "repository": "GitHub.Repository.Slug",
            "commit": "Git.Object.ID",
            "revision": "Git.Object.ID",
            "sha": "Git.Object.ID",
            "ref": "Git.Ref.Name",
            "branch": "Git.Ref.Name",
            "product": "Package.Product.Name",
        ]

        package static let numbers: [Swift::String: Swift::String] = [
            "port": "RFC_3986.URI.Port",
            "exitstatus": "Process.Status",
            "exitcode": "Process.Status",
        ]

        package static let text: Swift::Set<Swift::String> = [
            "ContentDisposition.filename",
            "Diagnostic.File.filename",
            "ISO.`9945`.Kernel.Socket.Address.Info.List.host",
            "WHATWG.HTML.Download.Attribute.filename",
            "WindowsRootInfo.host",
            "MCP.Server.version",
            "Rule.Source.Check.Observation.file",
            "Rule.Source.Policy.path",
            "Rule.Source.Repair.Evidence.file",
            "Rule.Source.Repair.Evidence.ID.file",
            "Rule.Source.Repair.Proposal.Edit.path",
            "Rule.Source.Repaired.Declined.file",
        ]

        package static func owner(of name: Swift::String, in concepts: [Swift::String: Swift::String] = values) -> Swift::String? {
            let words = Self.words(of: name)
            for start in words.indices {
                if let owner = concepts[words[start...].joined()] { return owner }
            }
            return nil
        }

        package static func isCodeBlock(_ declaration: Swift::String) -> Swift::Bool {
            let words = declaration.split(separator: ".").flatMap { Self.words(of: Swift::String($0)) }
            return zip(words, words.dropFirst()).contains { $0 == ("code", "block") }
        }

        package static func isNamePath(
            _ name: Swift::String,
            isList: Swift::Bool,
            in declaration: Swift::String,
            besideModule: Swift::Bool
        ) -> Swift::Bool {
            let words = Self.words(of: name)
            guard words.last == "path" else { return false }
            if let kind = words.dropLast().last { return Self.named.contains(kind) }
            if isList || besideModule { return true }
            let owner = declaration.split(separator: ".").flatMap { Self.words(of: Swift::String($0)) }
            return owner.last.map { ["declaration", "symbol"].contains($0) } == true
                || owner.suffix(2) == ["json", "path"] || owner.suffix(2) == ["json", "pointer"]
        }

        private static let named: Swift::Set<Swift::String> = ["coding", "declaration", "json", "key", "member", "symbol"]

        package static func words(of name: Swift::String) -> [Swift::String] {
            Lint.Syntax.Identifier.words(of: name)
        }

        package static let types: [Swift::String: Swift::String] = [
            "Path": "Path",
            "Keychain": "Keychain",
        ]

        package static let functions: [Swift::String: Swift::String] = [
            "SecItemAdd": "Keychain Security",
            "SecItemCopyMatching": "Keychain Security",
            "SecItemDelete": "Keychain Security",
            "SecItemUpdate": "Keychain Security",
        ]

        package static let interim: [Swift::String: Swift::String] = [:]

        package static let leaves: [Swift::String] = [" SQL", " Schema", " Command", " CLI", " MCP", " Integration"]

        package static func isLeaf(_ file: Path::Path) -> Swift::Bool {
            guard let target = target(of: file) else { return true }
            return Self.leaves.contains { target.hasSuffix($0) }
        }

        package static func isWords(_ file: Path::Path) -> Swift::Bool {
            target(of: file)?.hasSuffix(" Words") == true
        }

        package static func target(of file: Path::Path) -> Swift::String? {
            let filePath = file.portable
            let directories = filePath.split(separator: "/", omittingEmptySubsequences: true).dropLast()
            guard let anchor = directories.lastIndex(of: "Sources"), anchor + 1 < directories.endIndex else { return nil }
            guard !directories.contains("Tests") else { return nil }
            return Swift::String(directories[anchor + 1])
        }
    }

    extension Rule.Concept {
        public static let ceilings: [Swift::String: Swift::Int] = [
            "affairs": 13,
            "coenttb-cli": 1,
            "database": 20,
            "reader": 6,
            "snuffel": 6,
            "swift-ecma-424": 2,
            "swift-iso-14496-22": 3,
            "swift-iso-32000": 4,
            "swift-iso-5962": 2,
            "swift-manifest": 2,
            "swift-processes": 4,
            "swift-rfc-3986": 1,
            "swift-rfc-5322": 2,
            "swift-w3c-css": 4,
            "swift-w3c-epub": 2,
        ]

        public static let rules: Swift::Set<Swift::String> = ["raw concept", "concept parallel"]

        public static func overrun(package: Swift::String, findings: Cardinal) -> Swift::String? {
            guard let ceiling = Self.ceilings[package], findings > Cardinal(Swift::UInt(clamping: ceiling)) else { return nil }
            return "concept ratchet: \(package) has \(findings) findings of \(ceiling) allowed. Fix them; a ceiling never rises."
        }
    }
#endif
