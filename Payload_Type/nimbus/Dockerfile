FROM nimlang/nim
ARG DEBIAN_FRONTEND=noninteractive
ENV TZ=Europe/Berlin
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone
RUN apt-get update -y
RUN apt-get install -y build-essential gcc-mingw-w64-x86-64 g++-mingw-w64-x86-64 python3-pip curl
# byteutils/shlex were Nim 1.x stdlib modules, removed in Nim 2.0 and not on
# nimble — the agent code no longer imports them, so they are dropped here
RUN nimble install -y winim nimcrypto sysrandom ptr_math
# nimlang/nim:latest is Debian trixie (Python 3.13) which enforces PEP 668 —
# --break-system-packages is required inside the container.
# mythic-container is the currently maintained Mythic 3.x service library
# (mythic-payloadtype-container was abandoned in 2022 and its registration
# protocol is silently ignored by Mythic 3.4's mythic_server). It pulls in
# its own pinned aio_pika/dynaconf/ujson/aiohttp/grpcio dependencies.
RUN python3 -m pip install --break-system-packages mythic-container==0.6.16
# curl instead of wget — wget is not present in the slim base image
RUN curl -fsSL https://raw.githubusercontent.com/monoxgas/sRDI/master/Python/ShellcodeRDI.py -o /opt/ShellcodeRDI.py
RUN apt-get update -y
# software-properties-common was dropped from Debian trixie (and nothing here
# needs it — builder.py runs sRDI with the system python3)
RUN apt-get install -y apt-utils make zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev llvm libncurses5-dev libncursesw5-dev tk-dev libffi-dev liblzma-dev
# Invoke via bash so the container starts even if the exec bit on
# payload_service.sh was lost (zip extraction, bind-mount quirks, etc.)
ENTRYPOINT ["/bin/bash", "/Mythic/mythic/payload_service.sh"]
