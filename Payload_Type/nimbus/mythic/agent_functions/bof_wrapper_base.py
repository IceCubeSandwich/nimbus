"""Base class for typed BOF wrapper commands (FR-16, FR-17, FR-19)."""
from mythic_container.MythicCommandBase import *
from mythic_container.MythicRPC import *
import base64
import os

try:
    from .bofpack import BofPack
except ImportError:
    from bofpack import BofPack

_ASSET_DIR = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                           "..", "bof_assets"))


class BofWrapperCommand(CommandBase):
    # subclass contract
    bof_file = ""           # asset filename under bof_assets/<bof_repo>/
    bof_repo = ""           # asset repo key
    entry = "go"
    fields = []             # [(name, kind, required, default, description)]
    attackmapping = []

    version = 1
    author = "@0xtb"

    async def _resolve_asset(self, task_id: str) -> str:
        search = await MythicRPC().execute("get_file", task_id=task_id,
                                           filename=self.bof_file,
                                           limit_by_callback=False)
        if search.status == MythicRPCStatus.Success and len(search.response) > 0:
            return search.response[0]["agent_file_id"]
        path = os.path.join(_ASSET_DIR, self.bof_repo, self.bof_file)
        with open(path, "rb") as f:
            data = base64.b64encode(f.read()).decode()
        created = await MythicRPC().execute("create_file", task_id=task_id,
                                            file=data, saved_file_name=self.bof_file,
                                            comment="Nimbus bundled BOF asset")
        if created.status != MythicRPCStatus.Success:
            raise Exception("create_file failed for {}: {}".format(self.bof_file, created.error))
        agent_file_id = (created.response or {}).get("agent_file_id")
        if not agent_file_id:
            # legacy create_file returns the id directly on some versions
            agent_file_id = created.response if isinstance(created.response, str) else None
        if not agent_file_id:
            raise Exception("create_file for {} returned no agent_file_id".format(self.bof_file))
        return agent_file_id

    def pack(self, bp, taskData):
        for name, kind, required, default, _desc in self.fields:
            value = taskData.args.get_arg(name)
            if value is None or (isinstance(value, str) and value == ""):
                value = default
            if value is None:
                if required:
                    raise Exception("missing required argument: " + name)
                value = "" if kind in ("str", "wstr") else 0
            if kind == "str":
                bp.add_str(value)
            elif kind == "wstr":
                bp.add_wstr(value)
            elif kind == "int":
                bp.add_int(int(value))
            elif kind == "short":
                bp.add_short(int(value))
            else:
                raise Exception("unknown pack kind: " + kind)

    async def create_go_tasking(self, taskData: PTTaskMessageAllData) -> PTTaskCreateTaskingMessageResponse:
        response = PTTaskCreateTaskingMessageResponse(TaskID=taskData.Task.ID, Success=True)
        try:
            agent_file_id = await self._resolve_asset(taskData.Task.ID)
            bp = BofPack()
            self.pack(bp, taskData)
            taskData.args.add_arg("file", agent_file_id)
            taskData.args.add_arg("entry", self.entry)
            taskData.args.add_arg("args", base64.b64encode(bp.getbuffer()).decode())
            shown = [str(taskData.args.get_arg(n)) for n, k, r, d, _ in self.fields
                     if taskData.args.get_arg(n) not in (None, "")]
            response.DisplayParams = self.bof_file + (" " + " ".join(shown) if shown else "")
        except Exception as e:
            response.Success = False
            response.Error = "BOF wrapper error: " + str(e)
        return response
