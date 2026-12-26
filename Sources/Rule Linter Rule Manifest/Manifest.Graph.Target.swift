#if Command
    package import File_System
    internal import Path
    package import Rule_Manifest

    extension Manifest.Graph.Target {
        package var directory: File.Directory? {
            (path ?? Path::Path(checking: (kind == .test ? "Tests/" : "Sources/") + name)).map { File.Directory($0) }
        }
    }
#endif
