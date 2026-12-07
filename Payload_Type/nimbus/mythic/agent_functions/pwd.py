from mythic_container.MythicCommandBase import *
import json

class PwdArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class PwdCommand(CommandBase):
    cmd = "pwd"
    needs_admin = False
    help_cmd = "pwd"
    description = "Print the working directory."
    version = 1
    author = "@0xtb"
    argument_class = PwdArguments
    attackmapping = []
    attributes = CommandAttributes()
