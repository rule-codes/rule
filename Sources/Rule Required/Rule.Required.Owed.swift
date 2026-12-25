#if Command
    package import Git
    package import Rule

    extension Rule.Required {
        struct Owed {
            let declaration: Swift.String
            let kind: Kind
            let need: Need
            let detail: Swift.String
            let file: Git::Git.Path
            let line: Swift.Int

            init(_ declaration: Swift.String, _ kind: Kind, _ need: Need, _ detail: Swift.String = "", file: Git::Git.Path, line: Swift.Int) {
                self.declaration = declaration
                self.kind = kind
                self.need = need
                self.detail = detail
                self.file = file
                self.line = line
            }
        }
    }
#endif
