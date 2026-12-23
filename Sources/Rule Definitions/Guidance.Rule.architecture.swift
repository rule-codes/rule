#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var architecture: [Self] {
            [
                .`standard type path`,
                .`architecture foundation type`,
                .`architecture namespace shape`,
                .`concept parallel`,
                .`contract home`,
                .`exported import`,
                .`exported target`,
                .`raw concept`,
                .`empty target`,
                .`duplicate type path`,
                .`capability before noun`,
                .`top level type owner`,
                .`claimed path owner`,
            ]
        }
    }
#endif
