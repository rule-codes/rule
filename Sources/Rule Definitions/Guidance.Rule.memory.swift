#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var memory: [Self] {
            [
                .`carrier column bound`,
                .`clone-less box`,
                .`unchecked sendable revalidation anchor`,
                .`unsafe assignment granularity`,
                .`nonisolated unsafe without invariant`,
                .`pointer advanced by`,
                .`unsafe storage visibility`,
                .`unsafe pointer in public signature`,
            ]
        }
    }
#endif
