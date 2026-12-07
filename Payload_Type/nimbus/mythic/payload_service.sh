#!/bin/bash

cd /Mythic/mythic

export PYTHONPATH=/Mythic:/Mythic/mythic

# The base image (Debian trixie) ships python3.13; python3.8 no longer exists
python3 mythic_service.py
