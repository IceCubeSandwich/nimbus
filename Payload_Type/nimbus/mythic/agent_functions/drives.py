from mythic_container.MythicCommandBase import *
import json

class DrivesArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class DrivesCommand(CommandBase):
    cmd = "drives"
    needs_admin = False
    help_cmd = "drives"
    description = "List drives on the target (Windows: GetLogicalDriveStringsW, Linux: /dev/sd* devices)."
    version = 1
    author = "@0xtb"
    argument_class = DrivesArguments
    attackmapping = ["T1135"]
    attributes = CommandAttributes()
