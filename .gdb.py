import sys

class IgnoreErrorsCommand (gdb.Command):
    def __init__ (self):
        super (IgnoreErrorsCommand, self).__init__ ("ignore-errors",
                                                    gdb.COMMAND_OBSCURE,
                                                    # FIXME...
                                                    gdb.COMPLETE_COMMAND)

    def invoke (self, arg, from_tty):
        try:
            gdb.execute (arg, from_tty)
        except:
            sys.stdout.write('<err> ')
            sys.stdout.flush()
            pass

IgnoreErrorsCommand ()

class IsValid (gdb.Function):
    def __init__ (self):
        super (IsValid, self).__init__("isvalid")

    def invoke (self, var):
        if var.__str__() == "<unavailable>":
            return 0
        else:
            return 1

IsValid ()

class LoggingEnabledCommand (gdb.Command):
    """Turn logging on or off: logging-enabled on|off.
gdb 12+ deprecates `set logging on|off` (a warning at each start, for the
lines in .gdbinit's defines); gdb 8 (AL2) has no `set logging enabled`."""

    def __init__ (self):
        super (LoggingEnabledCommand, self).__init__ ("logging-enabled",
                                                      gdb.COMMAND_SUPPORT)
        try:
            gdb.parameter ("logging enabled")
            self.prefix = "set logging enabled "
        except RuntimeError:
            self.prefix = "set logging "

    def invoke (self, arg, from_tty):
        gdb.execute (self.prefix + arg, from_tty)

LoggingEnabledCommand ()
