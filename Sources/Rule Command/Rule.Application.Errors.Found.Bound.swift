#if Command
    import Rule

    extension Rule.Application.Errors.Found {
        struct Bound {
            let started: Swift.ContinuousClock.Instant
            var now: () -> Swift.ContinuousClock.Instant = { Swift.ContinuousClock.now }
        }
    }

    extension Rule.Application.Errors.Found.Bound {
        static let naming = Swift.Duration.seconds(10 * 60)
        static let whole = Swift.Duration.seconds(25 * 60)

        func deadline(failed: Swift.ContinuousClock.Instant) -> Swift.ContinuousClock.Instant {
            Swift.min(failed + Self.naming, started + Self.whole)
        }
    }
#endif
