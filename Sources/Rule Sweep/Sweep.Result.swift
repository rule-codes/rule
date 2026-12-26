#if Command
    package import Git
    internal import Rule
    package import Sweep

    extension Sweep::Sweep.Result {
        package mutating func reuse(at commit: Git.Object.ID, in part: Swift.String) {
            sha = commit
            self.part = part
            if let origin { detail = "\(detail) (reused from \(origin.run) of \(origin.at): nothing it was measured on has changed)" }
        }
    }
#endif
