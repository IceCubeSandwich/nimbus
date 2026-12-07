from mythic_container.MythicCommandBase import *
import json

class UnsetEnvArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class UnsetEnvCommand(CommandBase):
    cmd = "unsetenv"
    needs_admin = False
    help_cmd = "unsetenv <var>"
    description = "Unset an environment variable."
    version = 1
    author = "@0xtb"
    argument_class = UnsetEnvArguments
    attackmapping = []
    attributes = CommandAttributes()
