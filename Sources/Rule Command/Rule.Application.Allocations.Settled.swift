import Rule

extension Rule.Application.Allocations {
    enum Settled {
        case ran
        case failed([Swift.String])
        case notbuilt([Swift.String], [Swift.String])
    }
}
