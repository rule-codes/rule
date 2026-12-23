#if Command
    import Rule

    extension Rule.Application.Libraries {
        package struct Need: Sendable, Equatable {
            package var packages: [Swift.String] = []
            package var unmapped: [Swift.String] = []
            package var unknown: [Swift.String] = []

            package init(packages: [Swift.String] = [], unmapped: [Swift.String] = [], unknown: [Swift.String] = []) {
                self.packages = packages
                self.unmapped = unmapped
                self.unknown = unknown
            }
        }
    }
#endif
