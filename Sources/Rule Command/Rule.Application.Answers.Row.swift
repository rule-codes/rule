#if Command
    import Command
    import Console
    import JSON
    import Process
    import Rule
    import Rule_Readme
    import Time

    extension Rule.Application.Answers {
        struct Row: Sendable, Equatable {
            let name: Swift.String
            let fault: Swift.String?
            let at: Swift.Int?

            init(name: Swift.String, fault: Swift.String? = nil, at: Swift.Int? = nil) {
                self.name = name
                self.fault = fault
                self.at = at
            }
        }
    }

    extension Rule.Application.Answers.Row {
        func line(at now: Swift.Int) -> Swift.String {
            if let fault { return "no answer\t\(name)\t\(fault)" }
            guard let at else { return "answers\t\(name)" }
            let minutes = Swift.max(now - at, 0) / 60
            return "answers\t\(name)\t" + (minutes < 120 ? "\(minutes) minutes old" : "\(minutes / 60) hours old")
        }
    }
#endif
