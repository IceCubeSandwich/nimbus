from mythic_container.MythicCommandBase import *
import json

class CdArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class CdCommand(CommandBase):
    cmd = "cd"
    needs_admin = False
    help_cmd = "cd [directory]"
    description = "Change working directory (can be relative, but not ~)."
    version = 1
    author = "@0xtb"
    argument_class = CdArguments
    attackmapping = ["T1005"]
    attributes = CommandAttributes()
