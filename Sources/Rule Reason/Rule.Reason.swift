#if Command
    internal import Product_Macro
    package import Rule

    extension Rule {
        @Memberwise
        package struct Reason: Hashable {
            package let place: Place
            package let claim: Claim
            package let text: Swift.String
            package let writer: Job
            package let reader: Job?
        }
    }

    extension Rule.Reason {
        package static let file = "Tests/Reasons.json"

        package func fault(at places: Swift.Set<Place>) -> Fault? {
            places.contains(place) ? unagreed : .changed
        }

        package var unagreed: Fault? {
            guard let reader else { return .unread }
            return reader == writer ? .own : nil
        }
    }
#endif
