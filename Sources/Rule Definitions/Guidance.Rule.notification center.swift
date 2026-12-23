#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `notification center`: Self {
            Self(
                "notification center",
                statement: "a product's own events are contracts, never `NotificationCenter`: a followed read (`Observing`) for "
                    + "what changes, the navigation `@Interface` for a route, `feature`'s events between features.",
                reason: nil,
                basis: .judgement("IS8"),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "outside tests, a notification name of the product's own, a post to or an observation of "
                        + "`NotificationCenter`, and `DistributedNotificationCenter`; an adapter that observes a system "
                        + "notification is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "own event",
                        at: "Sources/Census Store/Store+changed.swift",
                        count: 2,
                        "extension Notification.Name {\n    static let surveyChanged = Notification.Name(\"surveyChanged\")\n}\n"
                            + "func changed() { NotificationCenter.default.post(name: .surveyChanged, object: nil) }"
                    ),
                    .breach(
                        "name as self and a center in a variable",
                        at: "Sources/Census Store/Store+changed.swift",
                        count: 2,
                        "extension Notification.Name {\n    static let surveyChanged = Self(\"surveyChanged\")\n}\n"
                            + "func changed(center: NotificationCenter) { center.post(name: .surveyChanged, object: nil) }"
                    ),
                    .breach(
                        "observing its own event",
                        at: "Sources/Census Feature/Survey.swift",
                        "let changes = NotificationCenter.default.notifications(named: .surveyChanged)"
                    ),
                    .passes(
                        "system notification",
                        at: "Sources/Census Power/Power.swift",
                        "let wakes = NotificationCenter.default.notifications(named: NSWorkspace.didWakeNotification)\n"
                            + "let keyboard = NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)"
                    ),
                    .breach(
                        "system notification outside an adapter",
                        at: "Sources/Census Feature/Survey.swift",
                        "let wakes = NotificationCenter.default.notifications(named: NSWorkspace.didWakeNotification)"
                    ),
                    .outside(
                        "in tests",
                        at: "Tests/Census Tests/Survey Tests.swift",
                        "NotificationCenter.default.post(name: .surveyChanged, object: nil)"
                    ),
                ]
            )
        }
    }
#endif
