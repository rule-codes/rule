import Command
import Console
import JSON
import Process
import Rule
import Rule_Composition
import Rule_GitHub
import Rule_Sweep

extension Rule.Application.Sweep.Settings {

    struct Unanswered: Swift.Error {
        let reason: Swift.String
    }
}
