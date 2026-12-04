import Command
import Rule_Command
import Rule_Model

if Runner.invoked {
    Runner.main()
} else {
    await Command.main(Rule.Application.Rule.self, initial: .codes(.lint(.init())))
}
