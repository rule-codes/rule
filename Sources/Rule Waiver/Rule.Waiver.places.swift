#if Command
    internal import Path
    package import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Waiver {
        package static func places(in sources: [Source]) -> [Rule.Waiver] {
            let declarations = Declarations(viewMode: .sourceAccurate)
            let trees = sources.map { (source: $0, tree: Parser.parse(source: $0.text)) }
            for parsed in trees { declarations.walk(parsed.tree) }
            var places: [Rule.Waiver] = []
            for parsed in trees {
                let reader = Reader(
                    file: parsed.source.path,
                    text: parsed.source.text,
                    tree: parsed.tree,
                    declarations: declarations
                )
                reader.walk(parsed.tree)
                places += reader.places
                if manifest(parsed.source.path), let place = tools(parsed.source) { places.append(place) }
            }
            return places.sorted { ($0.file.description, $0.line) < ($1.file.description, $1.line) }
        }

        private static func tools(_ source: Source) -> Rule.Waiver? {
            let first = source.text.split(separator: "\n").first ?? ""
            guard first.contains("swift-tools-version"), let colon = first.firstIndex(of: ":") else { return nil }
            let version = trimmed(first[first.index(after: colon)...])
            guard let major = version.first, major < "6", !source.text.contains("swiftLanguageMode") else { return nil }
            let text = Swift.String(first)
            return .init(
                kind: .mode,
                file: source.path,
                line: 1,
                subject: "manifest",
                text: text,
                place: place(.mode, file: source.path, subject: "manifest", text: text, bound: [source.text])
            )
        }
    }
#endif
