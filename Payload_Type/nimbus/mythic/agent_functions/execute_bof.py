from mythic_container.MythicCommandBase import *
from mythic_container.MythicRPC import *
import json, base64


class ExecuteBofArguments(TaskArguments):
    def __init__(self, command_line, **kwargs):
        super().__init__(command_line, **kwargs)
        self.args = [
            CommandParameter(
                name="file",
                cli_name="File",
                display_name="File",
                type=ParameterType.File,
                description="Upload the .o BOF file to execute in memory.",
                parameter_group_info=[
                    ParameterGroupInfo(
                        ui_position=1,
                        group_name="New File"
                    )
                ]
            ),
            CommandParameter(
                name="filename",
                cli_name="registered-filename",
                display_name="Filename within Mythic",
                description="Select an existing BOF file from Mythic's file store.",
                type=ParameterType.ChooseOne,
                dynamic_query_function=self.get_files,
                parameter_group_info=[
                    ParameterGroupInfo(
                        ui_position=1,
                        group_name="Default"
                    )
                ]
            ),
            CommandParameter(
                name="entry",
                display_name="Entry Symbol",
                type=ParameterType.String,
                description="Entry point symbol to call (default 'go').",
                default_value="go",
                parameter_group_info=[
                    ParameterGroupInfo(
                        ui_position=2,
                        group_name="Default"
                    ),
                    ParameterGroupInfo(
                        ui_position=2,
                        group_name="New File"
                    ),
                ]
            ),
            CommandParameter(
                name="args",
                display_name="Packed Arguments (base64)",
                type=ParameterType.String,
                description="Base64-encoded beacon argument blob (as produced by bofpack). Optional.",
                parameter_group_info=[
                    ParameterGroupInfo(
                        ui_position=3,
                        group_name="Default",
                        required=False
                    ),
                    ParameterGroupInfo(
                        ui_position=3,
                        group_name="New File",
                        required=False
                    ),
                ]
            ),
        ]

    async def parse_arguments(self):
        if len(self.command_line) == 0:
            raise Exception("No arguments given.")
        if self.command_line[0] != "{":
            raise Exception("Require JSON blob, but got raw command line.")
        self.load_args_from_json_string(self.command_line)

    async def parse_dictionary(self, dictionary):
        self.load_args_from_dictionary(dictionary)

    async def get_files(self, callback: dict) -> [str]:
        file_resp = await MythicRPC().execute("get_file",
                                              callback_id=callback["id"],
                                              limit_by_callback=False,
                                              filename="",
                                              max_results=-1)
        if file_resp.status == MythicRPCStatus.Success:
            file_names = []
            for f in file_resp.response:
                if f["filename"] not in file_names:
                    file_names.append(f["filename"])
            return file_names
        else:
            return []


class ExecuteBofCommand(CommandBase):
    cmd = "execute_bof"
    needs_admin = False
    help_cmd = "execute_bof (modal popup)"
    description = ("Upload a Beacon Object File (.o) and execute it fully in "
                   "memory with Beacon-compatible argument passing and output "
                   "capture. Windows x64 agents only.")
    version = 1
    author = "@0xtb"
    argument_class = ExecuteBofArguments
    attackmapping = ["T1106", "T1620", "T1105"]
    attributes = CommandAttributes(
        supported_os=[SupportedOS.Windows]
    )

    async def create_go_tasking(self, taskData: PTTaskMessageAllData) -> PTTaskCreateTaskingMessageResponse:
        response = PTTaskCreateTaskingMessageResponse(
            TaskID=taskData.Task.ID,
            Success=True,
        )
        try:
            groupName = taskData.args.get_parameter_group_name()
            if groupName == "New File":
                file_resp = await MythicRPC().execute("get_file",
                                                      file_id=taskData.args.get_arg("file"),
                                                      task_id=taskData.Task.ID,
                                                      get_contents=True)
                if file_resp.status == MythicRPCStatus.Success:
                    original_file_name = file_resp.response[0]["filename"]
                    response.DisplayParams = f"{original_file_name} entry {taskData.args.get_arg('entry')}"
                else:
                    response.Success = False
                    response.Error = "Failed to fetch uploaded file from Mythic (ID: {})".format(
                        taskData.args.get_arg("file"))
                    return response
            elif groupName == "Default":
                file_resp = await MythicRPC().execute("get_file",
                                                      task_id=taskData.Task.ID,
                                                      filename=taskData.args.get_arg("filename"),
                                                      limit_by_callback=False,
                                                      get_contents=True)
                if file_resp.status == MythicRPCStatus.Success:
                    if len(file_resp.response) > 0:
                        original_file_name = file_resp.response[0]["filename"]
                        taskData.args.add_arg("file", file_resp.response[0]['agent_file_id'])
                        taskData.args.remove_arg("filename")
                        response.DisplayParams = f"{original_file_name} entry {taskData.args.get_arg('entry')}"
                    else:
                        response.Success = False
                        response.Error = ("Failed to find the named file. "
                                          "Have you uploaded it before? Did it get deleted?")
                        return response
                else:
                    response.Success = False
                    response.Error = "Error from Mythic trying to search files:\n" + str(file_resp.error)
                    return response
        except Exception as e:
            response.Success = False
            response.Error = "Error from Mythic: " + str(e)
            return response
        return response
