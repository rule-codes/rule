#if Command
    public import Rule

    extension Rule.Repository.Policy {
        public enum Baseline {}
    }

    extension Rule.Repository.Policy.Baseline {
        public static func finding(in row: Rule.Inventory.Row) -> Swift.String? {
            guard row.kind == "fork", row.baseline?.isEmpty != false else { return nil }
            let version = row.matches.map { " of \($0), the version it matches" } ?? ""
            return "census states no baseline\(version): state the untouched upstream commit with its version (census_state, baseline) before the fork is gutted"
        }
    }
#endif
