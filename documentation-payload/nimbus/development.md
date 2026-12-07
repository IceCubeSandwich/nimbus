+++
title = "Development"
chapter = false
weight = 20
pre = "<b>3. </b>"
+++

## Development Environment

`nimbus` was developed with cross-platform functionality at it's forefront. For a development environment VSCode or a JetBrains IDE with the Nim plugin will suffice or any other text editor. To install Nim follow their [installation page](https://nim-lang.org/install.html) instructions.

## Adding Commands

Adding a new command to `nimbus` takes three steps — two on the agent side, one on the Mythic side.

**1. Implement the command (agent side).** In `agent_code/commands/` create a new nim file named after the command you want to implement. In that file you can have as many helper procs as you want; however, there must be a proc defined as `proc execute*(): Future[return_type] {.async.} = `. The asterisk indicates the proc is exported. If this command is cross-platform, to not add unnecessary size to the agent I recommend following what commands such as ps and shell do in which they use `when defined` to separate platform-specific code as can be seen down below.

```nim
import asyncdispatch

proc execute*(param: string) : Future[string] {.async.} = 
    when defined(linux):
        # Linux command implementation
    when defined(windows):
        # Windows command implementation
```

**2. Register the command (agent side).** Command dispatch lives in `utils/commands.nim` — open its `execute()` proc and add a `of "<yourcommand>":` case (kept in lexicographical order) that parses the task parameters and calls your `execute()` proc. `job.nim`'s `jobLauncher` calls this registry; you do not need to touch `job.nim`. If your command transfers files in chunks (like download, upload or execute_assembly), route it through the shared handlers in `utils/chunking.nim` instead of reimplementing chunking.

**3. Register the command (Mythic side).** Every agent command needs a matching Python class in `mythic/agent_functions/<yourcommand>.py` so Mythic knows the command exists, its arguments, and how to build tasking for it. Easiest path: copy a simple existing command (e.g. `pwd.py`) and adjust the class — the `cmd` attribute must match the case string you added in step 2. Commands that need a modal popup or extra tasking logic additionally implement `create_go_tasking` (see `rm.py` or `download.py`).
