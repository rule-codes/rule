import Command
import Rule
import Rule_Command

if Runner.invoked {
    Runner.main()
} else {
    await Command.main(Rule.Application.Program.self, initial: .codes(.lint(.init())))
}
