#if Command
    package import JSON
    internal import Package_Manager
    internal import Package_Manager_Model
    internal import Rule

    extension Rule.Composition.Result {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("name", JSON.String()),
                JSON.Member("sha", JSON.String()),
                JSON.Member("platform", JSON.String()),
                JSON.Member("state", JSON.String()),
                JSON.Member("detail", JSON.String()),
                JSON.Member("tests", JSON.Optional(JSON.Number<Swift.Int>()), absent: .some(nil))
            )

            package init() {}
        }
    }
#endif
