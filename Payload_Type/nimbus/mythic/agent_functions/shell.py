from mythic_container.MythicCommandBase import *
import json

class ShellArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class ShellCommand(CommandBase):
    cmd = "shell"
    needs_admin = False
    help_cmd = "shell <command>"
    description = "Execute a shell command with 'cmd.exe /r' if on Windows or 'sh -c' if on Linux."
    version = 1
    author = "@0xtb"
    argument_class = ShellArguments
    attackmapping = ["T1059"]
    attributes = CommandAttributes()
