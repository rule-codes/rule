#if Command
    import File_System
    import Rule

    extension Rule.Application.Traps {
        struct Package {
            let root: Swift.String
        }
    }

    extension Rule.Application.Traps.Package {
        init?(holding file: Swift.String) throws(Rule::Rule.Error) {
            var folder = file[...]
            while let slash = folder.lastIndex(of: "/") {
                folder = folder[..<slash]
                if File.System.Stat.exists(at: try Rule.Application.Compose.path("\(folder)/Package.swift")) {
                    self.init(root: Swift.String(folder))
                    return
                }
            }
            return nil
        }

        var name: Swift.String { root.split(separator: "/").last.map(Swift.String.init(_:)) ?? root }
    }
#endif
