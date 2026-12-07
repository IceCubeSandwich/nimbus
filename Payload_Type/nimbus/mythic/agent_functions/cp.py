from mythic_container.MythicCommandBase import *
import json

class CpArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = [
            CommandParameter(
                name="source",
                type=ParameterType.String,
                description="Source file to copy.",
            ),
            CommandParameter(
                name="destination",
                type=ParameterType.String,
                description="Destination to copy the file to.",
            ),
        ]

    async def parse_arguments(self):
        self.load_args_from_json_string(self.command_line)

class CpCommand(CommandBase):
    cmd = "cp"
    needs_admin = False
    help_cmd = "cp <file> <destination>"
    description = "Copy a file from one location to another"
    version = 1
    author = "@0xtb"
    argument_class = CpArguments
    attackmapping = []
    attributes = CommandAttributes()
