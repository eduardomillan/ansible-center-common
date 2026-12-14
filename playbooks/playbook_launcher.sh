#!/bin/bash
# Lanzador genérico: ejecuta cualquier playbook de playbooks/ sobre los equipos de un
# fichero de MACs (macs/), con un inventory temporal en /tmp. Ver -h.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/playbook_launcher_lib.sh"
LZ_GENERICO=1
LZ_TITULO="Lanzador genérico de playbooks (playbook, MACs y red a elegir)"
LZ_ARGS=(-u "$LZ_USER" -b -k --forks 20 --ask-become-pass)
launch_playbook "$@"
