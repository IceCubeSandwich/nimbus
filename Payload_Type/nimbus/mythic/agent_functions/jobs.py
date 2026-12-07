from mythic_container.MythicCommandBase import *
import json

class JobsArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class JobsCommand(CommandBase):
    cmd = "jobs"
    needs_admin = False
    help_cmd = "jobs"
    description = "List current jobs."
    version = 1
    author = "@0xtb"
    argument_class = JobsArguments
    attackmapping = []
    attributes = CommandAttributes()
