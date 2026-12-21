internal import Package_Manager
package import Package_Manager_Model
package import Rule

extension Rule.Composition {
    package struct Departure: Swift.Sendable, Swift.Equatable {
        package var member: Package.Name
        package var state: Result.State
        package var detail: Swift.String

        package init(member: Package.Name, state: Result.State, detail: Swift.String) {
            self.member = member
            self.state = state
            self.detail = detail
        }
    }
}
