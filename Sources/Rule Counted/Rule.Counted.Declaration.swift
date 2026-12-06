public import Rule_Model

extension Rule.Counted {
    /// A public declaration a counted call can be written for, read from a library target's source.
    public struct Declaration: Sendable, Hashable {
        public enum Kind: Sendable, Hashable {
            case initializer
            case staticFunction
            case staticProperty
            case instanceFunction
            case instanceProperty
            case enumCase
            case freeFunction
        }

        public let kind: Kind
        /// The type it is declared in, as the source spells it (`NIST.FIPS.SHA256`), or nil at the top level.
        public let owner: Swift.String?
        public let name: Swift.String
        public let parameters: [Parameter]
        /// The type of its result as written, with `Self` spelled as the owner; nil for none.
        public let result: Swift.String?
        /// Whether the owner is a class declared in the same source, so an initializer makes one instance.
        public let ownerIsClass: Swift.Bool
        /// Whether it throws, so a call is written `try?`, and whether it is a failable initializer; neither
        /// makes a value to build other calls from.
        public let throwing: Swift.Bool
        public let failable: Swift.Bool
        /// Whether it is a stored property, whose read is not worth a count but is a value to build calls from.
        public let stored: Swift.Bool
        /// Why no call can be written for it, when one cannot: it is generic, throws, is async, takes `inout`.
        public let refusal: Swift.String?

        public init(
            kind: Kind,
            owner: Swift.String?,
            name: Swift.String,
            parameters: [Parameter],
            result: Swift.String?,
            ownerIsClass: Swift.Bool = false,
            stored: Swift.Bool = false,
            throwing: Swift.Bool = false,
            failable: Swift.Bool = false,
            refusal: Swift.String? = nil
        ) {
            self.kind = kind
            self.owner = owner
            self.name = name
            self.parameters = parameters
            self.result = result
            self.ownerIsClass = ownerIsClass
            self.stored = stored
            self.throwing = throwing
            self.failable = failable
            self.refusal = refusal
        }

        /// The declaration as `Owner.name(label:)`.
        public var spelled: Swift.String {
            let base = owner.map { "\($0)." } ?? ""
            switch kind {
            case .staticProperty, .instanceProperty, .enumCase:
                return base + name

            case .initializer, .staticFunction, .instanceFunction, .freeFunction:
                let labels = parameters.map { "\($0.label ?? "_"):" }.joined()
                return base + "\(kind == .initializer ? "init" : name)(\(labels))"
            }
        }
    }
}
