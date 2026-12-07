#!/usr/bin/env python3
"""Nimbus payload-type container entrypoint.

Uses mythic-container (0.6.x), the currently maintained Mythic 3.x service
library. The library discovers payload types and commands through class
subclassing, so every module in agent_functions/ is imported explicitly
before the service starts.

The command modules are loaded under a top-level package named after the
payload type ("nimbus") because mythic-container matches commands to
payload types via `cls.__module__.split(".")[0] == payload_type.name` when
dispatching tasking. The directory layout itself is unchanged.

Connection settings (rabbitmq_host, rabbitmq_user, rabbitmq_password, ...)
come from the RABBITMQ_* environment variables that Mythic injects into the
container at runtime; rabbitmq_config.json is only a local-development
fallback. No credentials are stored in this repository.
"""
import importlib.util
import pathlib
import sys
import traceback
import types

BASE_DIR = pathlib.Path(__file__).resolve().parent
PKG_NAME = "nimbus"

# Synthetic top-level package pointing at agent_functions/ so that the
# command classes' __module__ starts with the payload type's name.
pkg = types.ModuleType(PKG_NAME)
pkg.__path__ = [str(BASE_DIR / "agent_functions")]
sys.modules[PKG_NAME] = pkg

for py_file in sorted((BASE_DIR / "agent_functions").glob("*.py")):
    module_name = py_file.stem
    if module_name.startswith("__"):
        continue
    fqname = "{}.{}".format(PKG_NAME, module_name)
    try:
        spec = importlib.util.spec_from_file_location(fqname, py_file)
        mod = importlib.util.module_from_spec(spec)
        sys.modules[fqname] = mod
        spec.loader.exec_module(mod)
    except Exception:
        print("[-] Failed to import {}:".format(fqname), flush=True)
        traceback.print_exc()

from mythic_container import mythic_service

mythic_service.start_and_run_forever()
