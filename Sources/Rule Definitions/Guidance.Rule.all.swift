#if Command
    public import Lint_Place
    internal import Lint_Rule_Definitions

    extension Guidance.Rule<Lint.Place> {
        public static var all: [Self] {
            [
                adapter,
                allocation,
                architecture,
                byte,
                cardinal,
                closure,
                concurrency,
                feature,
                foundation,
                framework,
                idiom,
                manifest,
                memory,
                naming,
                platform,
                product,
                rawValue,
                seam,
                sql,
                structure,
                testing,
                `throws`,
                `try`,
                unchecked,
                universal,
                view,
            ].flatMap(\.self)
        }
    }
#endif
