#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var sql: [Self] {
            [
                .`sql label`,
                .`sql string`,
                .`sql registry`,
                .`sql fragment`,
                .`sql edge`,
                .`store by hand`,
                .`grdb import`,
                .`fetch call`,
                .`unbounded fetch`,
                .`reduced fetch`,
                .`shaped returning`,
                .`query in loop`,
                .`fetched keys`,
                .`static condition`,
                .`offset page`,
                .`database closure type`,
                .`schema migration`,
                .`statement import`,
                .`test support sql`,
                .`write result`,
            ]
        }
    }
#endif
