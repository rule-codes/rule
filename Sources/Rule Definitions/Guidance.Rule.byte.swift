#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var byte: [Self] {
            [
                .`binary serializable rawvalue uint8`,
                .`binary serializable uint8 witness`,
                .`byte conforms to arithmetic protocol`,
                .`stdlib forwarder outside sli`,
                .`uint8 ascii extension`,
                .`uint8 conforms to byte protocol`,
                .`uint8 forwarder missing disfavored`,
            ]
        }
    }
#endif
