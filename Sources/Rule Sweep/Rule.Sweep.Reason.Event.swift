#if Command
    import Rule

    extension Rule.Sweep.Reason {
        enum Event { case started, passed, skipped, failed, issue }
    }
#endif
