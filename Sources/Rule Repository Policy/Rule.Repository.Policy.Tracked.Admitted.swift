#if Command
    public import Git
    public import Rule

    extension Rule.Repository.Policy.Tracked {
        public enum Admitted {}
    }

    extension Rule.Repository.Policy.Tracked.Admitted {
        public static let names: Swift.Set<Swift.String> = ["README.md", "LICENSE.md", "LICENSE-COMMERCIAL.md", ".gitignore"]

        public static let root: Swift.Set<Git.Path> = [".spi.yml"]

        public static let yaml: Swift.Set<Swift.String> = ["yml", "yaml"]

        public static let c: Swift.Set<Swift.String> = ["c", "h", "modulemap"]

        public static let lock: Swift.String = "Migrations.lock"
    }
#endif
