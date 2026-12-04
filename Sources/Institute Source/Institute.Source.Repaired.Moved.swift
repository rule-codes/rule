public import Institute_Model

extension Institute.Source.Repaired {
    /// One file a repair moved, by its paths relative to the package root.
    public struct Moved: Sendable, Equatable {
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        public let from: Swift.String
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        public let to: Swift.String

        // swift-linter:disable:next raw concept
        // REASON: paths inside the repository as Git lists them, with / on every platform, printed in the report; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        public init(from: Swift.String, to: Swift.String) {
            self.from = from
            self.to = to
        }
    }
}
