#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `c type in public api`: Self {
            Self(
                "c type in public api",
                statement: "platform C type appears in public API signature.",
                reason: "Public APIs in the platform stack MUST wrap every C type in an ecosystem type at L1 so consumers "
                    + "never need to import the platform C module. The flagged identifier is one of the canonical leak "
                    + "patterns (`kevent`, `epoll_event`, `OVERLAPPED`, `sockaddr`, `HANDLE`, etc.).",
                basis: .judgement("PLAT-ARCH-005a"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the parameter and return types of a public or open function or initializer, and of one in a public "
                        + "extension; other declarations and internal ones are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "exposed kevent",
                        at: "Sources/Platform Core/ExposedKevent.swift",
                        "public func register(events: [kevent]) {}"
                    ),
                    .passes(
                        "ecosystem wrapper",
                        at: "Sources/Platform Core/WrappedEvent.swift",
                        "public func register(events: [Kernel.Kqueue.Event]) {}"
                    ),
                    .passes(
                        "internal boundary",
                        at: "Sources/Platform Core/InternalKevent.swift",
                        "internal func register(event: kevent) {}"
                    ),
                ]
            )
        }
    }
#endif
