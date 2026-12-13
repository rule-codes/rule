internal import Rule

extension Rule.Source.Repaired {
    package struct Moved: Sendable, Equatable {
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package let from: Swift.String
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package let to: Swift.String

        // swift-linter:disable:next raw concept
        // REASON: paths inside the repository as Git lists them, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package init(from: Swift.String, to: Swift.String) {
            self.from = from
            self.to = to
        }
    }
}
