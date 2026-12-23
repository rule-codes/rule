#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `clone-less box`: Self {
            Self(
                "clone-less box",
                statement: "this overload replaces a Shared box under ~Copyable element bounds with no implicitly-Copyable "
                    + "same-name twin in this file.",
                reason: "Overload resolution statically selects the strategy-less Shared init, so the replacement box "
                    + "carries NO clone strategy even for concretely Copyable elements — it works while unique and traps "
                    + "on the first post-fork mutation. Split per the [MEM-COPY-017] pinned pair: add the Copyable-element "
                    + "twin (suppression-free parameters) that rebuilds through the strategy-carrying init.",
                basis: .judgement("MEM-COPY-019"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a function or initializer with a `~Copyable` parameter of its own that assigns `Shared(…)` to a member "
                        + "of `self`, with no same-named one without the suppression in the file",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "suppressed replacement",
                        at: "Controls/CloneLessBox.swift",
                        """
                        extension Dictionary where S: ~Copyable {
                            public mutating func removeAll<K: Swift.Hashable & ~Copyable, V: ~Copyable>()
                            where S == Shared<Hash.Entry<K, V>, Engine<K, V>> {
                                self.store = Shared(Engine<K, V>())
                            }
                        }
                        """
                    ),
                    .passes(
                        "pinned pair",
                        at: "Controls/CloneLessBoxPinnedPair.swift",
                        """
                        extension Dictionary where S: ~Copyable {
                            public mutating func removeAll<K: Swift.Hashable, V>()
                            where S == Shared<Hash.Entry<K, V>, Engine<K, V>> {
                                self.store = Shared(Engine<K, V>())
                            }

                            public mutating func removeAll<K: Swift.Hashable & ~Copyable, V: ~Copyable>()
                            where S == Shared<Hash.Entry<K, V>, Engine<K, V>> {
                                self.store = Shared(Engine<K, V>())
                            }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
