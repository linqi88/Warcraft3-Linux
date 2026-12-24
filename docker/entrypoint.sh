#!/bin/bash
set -euo pipefail
if [[ -d "/war3-client" && ! -f "${WAR3_LINUX_HOME:-/opt/war3-runtime}/config.env" ]]; then
    /opt/Warcraft3-Linux/war3-linux import /war3-client --link >/dev/null 2>&1 || true
fi
exec /opt/Warcraft3-Linux/war3-linux "$@"
