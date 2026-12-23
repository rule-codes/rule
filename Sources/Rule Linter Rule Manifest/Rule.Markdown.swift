#if Command
    public import Rule

    extension Rule {
        public enum Markdown {}
    }

    extension Rule.Markdown {
        public static let readme: Swift::String = "README.md"

        public static let license: Swift::String = "LICENSE.md"

        public static let licenses: Swift::Set<Swift::String> = [license, commercialLicense, "NOTICE.md"]

        public static let commercialLicense: Swift::String = "LICENSE-COMMERCIAL.md"

        public static func stray(
            _ documents: Swift::Set<Swift::String>,
            packages: Swift::Set<Swift::String> = []
        ) -> [Swift::String] {
            documents.filter { !admits($0, packages: packages) }.sorted()
        }

        public static func admits(_ document: Swift::String, packages: Swift::Set<Swift::String>) -> Swift::Bool {
            let package = packages.filter { document.hasPrefix($0 + "/") }.max { $0.count < $1.count }
            let relative = package.map { Swift::String(document.dropFirst($0.count + 1)) } ?? document
            if relative == readme || licenses.contains(relative) { return true }
            let directories = relative.split(separator: "/").dropLast()
            if directories.contains(where: { $0.hasSuffix(".docc") }) { return true }
            let lowered = directories.map { $0.lowercased() }
            guard let tests = lowered.firstIndex(of: "tests") else { return false }
            return lowered[(tests + 1)...].contains("fixtures")
        }
    }
#endif
