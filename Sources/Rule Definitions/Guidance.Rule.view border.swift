#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `view border`: Self {
            Self(
                "view border",
                statement: "A view draws no line around its content: the system's containers set things apart.",
                reason: nil,
                basis: .judgement("D10"),
                fix: "a `List`, a `Form` or a `GroupBox` in place of `.border` and `.stroke`.",
                applies: .always,
                check: .detector(
                    sees: "`.border` and `.stroke` calls in views",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "border and stroke",
                        at: "Controls/ViewBorder.swift",
                        count: 2,
                        """
                        struct Card: View {
                          var body: some View {
                            Text("A").border(.gray)
                            RoundedRectangle(cornerRadius: 8).stroke(.gray)
                          }
                        }
                        """
                    ),
                    .passes(
                        "a grouped list",
                        at: "Controls/ViewBorderNone.swift",
                        "struct Card: View {\n  var body: some View { List { Text(\"A\") }.listStyle(.insetGrouped) }\n}"
                    ),
                ]
            )
        }
    }
#endif
