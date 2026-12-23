#if Command
    public import File_System
    public import Git
    public import Rule

    extension Rule.Repository.Policy {
        public enum Tooling {}
    }

    extension Rule.Repository.Policy.Tooling {
        public static let directory: File.Directory = .init(".swiftpm")

        public static func findings(in tracked: [Git.Path]) -> [Git.Path] {
            tracked.filter { path in
                path.components.dropLast().contains { $0 == Self.directory.path.string }
            }
            .sorted()
        }

        public static func message(_ path: Git.Path) -> Swift.String {
            "`\(path)` is SwiftPM and Xcode tool state: a shared scheme here appears in every workspace that depends on "
                + "this package and can become its active scheme. Untrack it; a test "
                + "timeout is a Swift Testing `.timeLimit` trait, not a test plan."
        }
    }
#endif
