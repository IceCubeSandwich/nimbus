from mythic_container.MythicCommandBase import *
import json

class SetEnvArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        if len(self.command_line) == 0:
            raise Exception("No arguments given. Must be of format 'setenv NAME VALUE'")
        pass

class SetEnvCommand(CommandBase):
    cmd = "setenv"
    needs_admin = False
    help_cmd = "setenv [param] [value]"
    description = "Sets an environment variable to your choosing."
    version = 1
    author = "@0xtb"
    argument_class = SetEnvArguments
    attackmapping = []
    attributes = CommandAttributes()
