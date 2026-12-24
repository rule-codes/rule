#if Command
    import Product_Macro
    import Rule

    extension Rule.Application.Fork.Oracle {
        @Memberwise
        struct Laid: Sendable {
            let theirs: [Swift.String]
            let ours: [Swift.String]
            let own: [Swift.String]
            let beside: Swift.Set<Swift.String>
        }
    }

    extension Rule.Application.Fork.Oracle.Laid {
        var folders: Swift.Set<Swift.String> { beside.union(["Tests"]) }

        func roots(package: Swift.String, checkout: Swift.String, clone: Swift.String) -> [Swift.String: Swift.String] {
            var roots = [package: "", checkout: "", "\(clone)/Tests": "Tests"]
            for folder in beside { roots["\(clone)/\(folder)"] = folder }
            for directory in own {
                roots["\(package)/\(directory)"] = "fork/\(directory)"
                roots["\(checkout)/\(directory)"] = "fork/\(directory)"
            }
            return roots
        }
    }
#endif
