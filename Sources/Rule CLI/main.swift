#if Command
    import Command
    import Rule
    import Rule_Command

    if Runner.invoked {
        Runner.main()
    } else {
        Rule.Application.Version.follow()
        await Command.main(Rule.Application.Program.self, initial: .codes(.lint(.init())))
    }
#else
    fatalError("rule was built without its command: build it with --traits Command")
#endif
