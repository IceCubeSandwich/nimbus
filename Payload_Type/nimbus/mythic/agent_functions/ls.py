from mythic_container.MythicCommandBase import *
import json

class LsArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = [
            CommandParameter(
                name="path",
                type=ParameterType.String,
                description="Path to list.",
                default_value=".",
            ),
        ]

    async def parse_arguments(self):
        if len(self.command_line) > 0:
            if self.command_line[0] == "{":
                self.load_args_from_json_string(self.command_line)
            else:
                self.add_arg("path", self.command_line)

class LsCommand(CommandBase):
    cmd = "ls"
    needs_admin = False
    help_cmd = "ls [directory]"
    description = "List files in directory."
    version = 1
    supported_ui_features = ["file_browser:list"]
    author = "@0xtb"
    argument_class = LsArguments
    attackmapping = ["T1083"]
    attributes = CommandAttributes()
    browser_script = BrowserScript(script_name="ls_new", author = "@0xtb", for_new_ui=True)
