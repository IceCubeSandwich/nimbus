from mythic_container.MythicCommandBase import *
import json

class MvArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = [
            CommandParameter(
                name="source",
                type=ParameterType.String,
                description="Source file to move.",
            ),
            CommandParameter(
                name="destination",
                type=ParameterType.String,
                description="Destination to move the file to.",
            ),
        ]

    async def parse_arguments(self):
        self.load_args_from_json_string(self.command_line)

class MvCommand(CommandBase):
    cmd = "mv"
    needs_admin = False
    help_cmd = "mv <file> <destination>"
    description = "Move a file from one location to another"
    version = 1
    author = "@0xtb"
    argument_class = MvArguments
    attackmapping = []
    attributes = CommandAttributes()
