from mythic_container.MythicCommandBase import *
import json

class GetEnvArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class GetEnvCommand(CommandBase):
    cmd = "getenv"
    needs_admin = False
    help_cmd = "getenv"
    description = "Get all of the current environment variables"
    version = 1
    author = "@0xtb"
    argument_class = GetEnvArguments
    attackmapping = []
    attributes = CommandAttributes()
