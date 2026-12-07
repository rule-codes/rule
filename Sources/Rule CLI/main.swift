import Command
import Rule_Command
import Rule

if Runner.invoked {
    Runner.main()
} else {
    await Command.main(Rule.Application.Program.self, initial: .codes(.lint(.init())))
}
