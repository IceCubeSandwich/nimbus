from mythic_container.MythicCommandBase import *
import json

class ExitArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        if len(self.command_line) > 0:
            raise Exception("Exit command takes no parameters.")

class ExitCommand(CommandBase):
    cmd = "exit"
    needs_admin = False
    help_cmd = "exit"
    description = "Exit the current session and kill the agent."
    version = 1
    supported_ui_features = ["callback_table:exit"]
    author = "@0xtb"
    argument_class = ExitArguments
    attackmapping = []
    attributes = CommandAttributes()
