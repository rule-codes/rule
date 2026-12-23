#if Command
    extension Rule.Source.Engine {
        package struct ID: Hashable, Sendable {
            package let token: Swift.String

            package init(_ token: Swift.String) {
                self.token = token
            }
        }
    }

    extension Rule.Source.Engine.ID: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
