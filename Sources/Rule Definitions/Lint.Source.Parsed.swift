#if Command
    public import Lint
    public import Path

    extension Lint.Source.Parsed {
        public var address: Path::Path {
            Path::Path(checking: file.name.id) ?? path
        }
    }
#endif
