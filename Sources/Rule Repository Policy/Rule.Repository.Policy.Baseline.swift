#if Command
    public import Rule

    extension Rule.Repository.Policy {
        public enum Baseline {}
    }

    extension Rule.Repository.Policy.Baseline {
        public static func finding(in row: Rule.Inventory.Row) -> Swift.String? {
            guard row.kind == "fork", row.baseline?.isEmpty != false else { return nil }
            return "census states no baseline: state the untouched upstream commit (census_state, baseline) before the fork is gutted"
        }
    }
#endif
