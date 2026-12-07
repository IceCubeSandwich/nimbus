from mythic_container.MythicCommandBase import *
import json

class GetAvArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = []

    async def parse_arguments(self):
        pass

class GetAvCommand(CommandBase):
    cmd = "getav"
    needs_admin = False
    help_cmd = "getav"
    description = "List the installed AntiVirus Programs."
    version = 1
    author = "@0xtb"
    argument_class = GetAvArguments
    attackmapping = []
    attributes = CommandAttributes()
    browser_script = BrowserScript(script_name="getav_new", author = "@0xtb", for_new_ui=True)
