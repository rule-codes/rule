import Command
import Institute_Command
import Institute_Model

if Runner.invoked {
    Runner.main()
} else {
    await Command.main(Institute.Application.Rule.self, initial: .codes(.lint(.init())))
}
