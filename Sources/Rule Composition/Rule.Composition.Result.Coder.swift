public import JSON
internal import Package_Manager
public import Rule

extension Rule.Composition.Result {
    public struct Coder: JSON.Coding {
        public let object = JSON.Object(
            JSON.Member("name", JSON.String()),
            JSON.Member("sha", JSON.String()),
            JSON.Member("platform", JSON.String()),
            JSON.Member("state", JSON.String()),
            JSON.Member("detail", JSON.String()),
            JSON.Member("tests", JSON.Optional(JSON.Number<Swift.Int>()), absent: .some(nil))
        )

        public init() {}
    }
}
