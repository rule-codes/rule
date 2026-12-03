public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// IS8: a product's own events are contracts, never `NotificationCenter`. Outside tests: no
    /// `NotificationCenter.default.post`, no notification name defined (`Notification.Name("…")`,
    /// `NSNotification.Name("…")`), no `DistributedNotificationCenter`, and no observer (`addObserver`,
    /// `notifications(named:)`, `publisher(for:)`) unless an adapter target observes a system notification, one whose
    /// name is the platform's own (`NSWorkspace.didWakeNotification`, `UIResponder.keyboardWillShowNotification`). An
    /// adapter target is one whose role is none of a product's other roles (`Census Power`, `Census Keyboard`). A name
    /// defined as `Self("…")` in `extension Notification.Name`, and a center held in a variable, are read too: a call
    /// is a center's by its signature (`post(name:…)`, `addObserver(forName:…)`, `notifications(named:)`).
    public static let `notification center` = Lint.Rule(
        id: "notification center",
        default: .warning,
        controls: [
            .init(
                id: "notification center own event",
                source: "extension Notification.Name {\n    static let surveyChanged = Notification.Name(\"surveyChanged\")\n}\n"
                    + "func changed() { NotificationCenter.default.post(name: .surveyChanged, object: nil) }",
                path: "Sources/Census Store/Store+changed.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "notification center name as self and a center in a variable",
                source: "extension Notification.Name {\n    static let surveyChanged = Self(\"surveyChanged\")\n}\n"
                    + "func changed(center: NotificationCenter) { center.post(name: .surveyChanged, object: nil) }",
                path: "Sources/Census Store/Store+changed.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "notification center observing its own event",
                source: "let changes = NotificationCenter.default.notifications(named: .surveyChanged)",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "notification center system notification",
                source: "let wakes = NotificationCenter.default.notifications(named: NSWorkspace.didWakeNotification)\n"
                    + "let keyboard = NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)",
                path: "Sources/Census Power/Power.swift",
                expectation: .clean
            ),
            .init(
                id: "notification center system notification outside an adapter",
                source: "let wakes = NotificationCenter.default.notifications(named: NSWorkspace.didWakeNotification)",
                path: "Sources/Census Feature/Survey.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "notification center in tests",
                source: "NotificationCenter.default.post(name: .surveyChanged, object: nil)",
                path: "Tests/Census Tests/Survey Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "notification center") { place in
                guard !place.test else { return nil }
                let visitor = ProductNotificationVisitor(adapter: place.adapter)
                visitor.walk(source.tree)
                return visitor.found.map { found in
                    (
                        found.position,
                        "[notification center] [IS8]: a product's own events are contracts, never "
                            + "`NotificationCenter`: a followed read (`Observing`) for what changes, the navigation "
                            + "`@Interface` for a route, `feature`'s events between features. `\(place.target)` "
                            + "uses \(found.text); only an adapter target that wraps a system notification observes one."
                    )
                }
            }
        }
    )
}
