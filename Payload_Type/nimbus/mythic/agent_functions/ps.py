from mythic_container.MythicCommandBase import *
import json

class PsArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class PsCommand(CommandBase):
    cmd = "ps"
    needs_admin = False
    help_cmd = "ps"
    description = "List all running processes."
    version = 1
    author = "@0xtb"
    argument_class = PsArguments
    attackmapping = []
    attributes = CommandAttributes()
    browser_script = BrowserScript(script_name="ps_new", author = "@0xtb", for_new_ui=True)
