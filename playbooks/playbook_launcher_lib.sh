#!/bin/bash
# playbook_launcher_lib.sh - Librería común de los lanzadores de playbooks (se carga con `source`).
#
# Cada lanzador define unas variables LZ_* y llama a `launch_playbook "$@"`. La librería:
#   - ofrece -h/--help con los valores por defecto de ese lanzador,
#   - deja cambiar el fichero de MACs (-m), la red (-r) y los equipos (-l),
#   - genera un inventory TEMPORAL en /tmp a partir del fichero de MACs (lo borra
#     run_playbook.sh al terminar) y ejecuta el playbook con él.
#
# Variables que define cada lanzador antes de llamar a `launch_playbook`:
#   LZ_TITULO    Qué hace el lanzador (se muestra en la ayuda).
#   LZ_PLAYBOOK  Ruta del playbook dentro de playbooks/ (p. ej. restart/restart.yml).
#   LZ_MACS      Fichero de MACs por defecto (se busca en $ANSIBLE_CENTER_PATH/macs/).
#   LZ_RED       Red por defecto (nombre de available_networks.json o CIDR). Vacía =
#                la red por defecto de createinv_macs_v4.py (MACROLAN).
#   LZ_LIMIT     (opcional) --limit por defecto.
#   LZ_ARGS      (opcional) array con los argumentos por defecto de ansible-playbook.
#   LZ_SIN_ESCANEO=1  (opcional) no escanea la red: sin nmap ni sudo, inventory solo
#                con MAC y hostname (para equipos apagados, p. ej. Wake-on-LAN).
#   LZ_WOL=1     (opcional) añade la opción -B/--broadcast y pasa wol_broadcast al
#                playbook; si no se indica se calcula a partir de la red.
#   LZ_GENERICO=1 (solo playbook_launcher.sh) añade la opción -p/--playbook.

LZ_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# run_playbook.sh vive en el mismo repo (ansible-center-common), en scripts/.
RUN_PLAYBOOK="${ANSIBLE_CENTER_COMMON:-$LZ_DIR/..}/scripts/run_playbook.sh"
# Usuario remoto por defecto (se puede cambiar con ANSIBLE_REMOTE_USER).
# Usuario remoto: se toma de ANSIBLE_REMOTE_USER. Si no está definida, no se pasa -u
# y ansible usa el remote_user de ansible.cfg / ansible.cfg.local.
LZ_USER="${ANSIBLE_REMOTE_USER:-}"

# Ficheros de MACs disponibles en $ANSIBLE_CENTER_PATH/macs/.
lz_lista_macs() {
    local dir="${ANSIBLE_CENTER_PATH:-}/macs"
    if [ -z "${ANSIBLE_CENTER_PATH:-}" ]; then
        echo "  (define ANSIBLE_CENTER_PATH para ver los ficheros de MACs)"
    elif [ ! -d "$dir" ]; then
        echo "  (no existe $dir)"
    else
        find "$dir" -maxdepth 1 -name '*.txt' -printf '  %f\n' | sort
    fi
}

# Redes de $ANSIBLE_CENTER_PATH/inventories/available_networks.json.
lz_lista_redes() {
    python3 -I - <<'PY'
import os, json
ruta = os.path.join(os.environ.get('ANSIBLE_CENTER_PATH', ''), 'inventories', 'available_networks.json')
try:
    redes = json.load(open(ruta))['networks']
    for nombre, datos in redes.items():
        print(f"  {nombre}  ({datos.get('cidr', '?')})")
except Exception as e:
    print(f"  (no se pudo leer {ruta}: {e})")
PY
}

# 0 si la red es un nombre de available_networks.json o un CIDR; 1 si no.
lz_red_valida() {
    python3 -I - "$1" <<'PY'
import os, sys, json, ipaddress
red = sys.argv[1]
ruta = os.path.join(os.environ.get('ANSIBLE_CENTER_PATH', ''), 'inventories', 'available_networks.json')
try:
    nombres = {n.upper() for n in json.load(open(ruta))['networks']}
except Exception:
    nombres = set()
if red.upper() in nombres:
    sys.exit(0)
try:
    ipaddress.ip_network(red, strict=False)
    sys.exit(0)
except ValueError:
    sys.exit(1)
PY
}

# Argumentos por defecto de ansible-playbook sin el "-u <vacío>" (se quita en launch_playbook).
lz_args_mostrables() {
    local -a out=(); local i
    for ((i = 0; i < ${#LZ_ARGS[@]}; i++)); do
        if [ "${LZ_ARGS[i]}" = "-u" ] && [ "${LZ_ARGS[i+1]-x}" = "" ]; then i=$((i + 1)); continue; fi
        out+=("${LZ_ARGS[i]}")
    done
    echo "${out[*]:-<ninguno>}"
}

lz_ayuda() {
    local prog; prog="$(basename "$0")"
    cat <<EOF
${LZ_TITULO:-Lanzador de playbooks}

Uso: $prog [opciones] [-- ARGS_DE_ANSIBLE...]

Genera un inventory temporal en /tmp a partir de un fichero de MACs, lo resuelve
a IPs escaneando la red (nmap) y ejecuta el playbook. El inventory se descarta al
terminar. Requiere sudo -E y ANSIBLE_CENTER_PATH apuntando al repo de datos del centro.

Opciones:
  -m, --macs FICHERO   Fichero de MACs de macs/ de ANSIBLE_CENTER_PATH (obligatorio)
  -r, --red RED        Red a escanear: nombre de available_networks.json o CIDR (obligatorio)
  -l, --limit EQUIPOS  Equipos a los que limitar la ejecución (opcional, por defecto todos)
EOF
    [ -n "${LZ_GENERICO:-}" ] && echo "  -p, --playbook RUTA  Playbook dentro de playbooks/ (ej. restart/restart.yml)"
    [ -n "${LZ_WOL:-}" ] && echo "  -B, --broadcast IP   Dirección broadcast para Wake-on-LAN (por defecto, la de la red)"
    cat <<EOF
  --sin-escaneo        No escanea la red: inventory solo con MAC y hostname (sin sudo)
  -h, --help           Muestra esta ayuda
  --                   Todo lo que sigue se pasa tal cual a ansible-playbook
                       (se añade DESPUÉS de los argumentos por defecto)

Valores por defecto de este lanzador:
  playbook : ${LZ_PLAYBOOK:-<obligatorio: -p>}
  macs     : ${LZ_MACS:-<obligatorio: -m>}
  red      : ${LZ_RED:-<obligatorio: -r>}
  limit    : ${LZ_LIMIT:-<todos los equipos>}
  ansible  : $(lz_args_mostrables)

Ficheros de MACs disponibles (-m):
EOF
    lz_lista_macs
    echo
    echo "Redes disponibles (-r, de available_networks.json):"
    lz_lista_redes
    echo
    cat <<EOF
EOF
    [ -n "${LZ_SIN_ESCANEO:-}" ] && echo "  modo     : sin escaneo de red (no necesita sudo ni estar en la red del aula)"
    echo
    echo "Ejemplos:"
    if [ -n "${LZ_GENERICO:-}" ]; then
        echo "  $prog -p restart/restart.yml -m macs_aula.txt -r RED_EJEMPLO"
        echo "  $prog -p ssh-check/ssh_check_basic.yaml -m macs_aula.txt -r RED_EJEMPLO -l lab-pc-01"
    else
        echo "  $prog -m <fichero_macs> -r <red>"
        echo "  $prog -l <equipo1>,<equipo2> -- --check --diff"
    fi
}

# Calcula la dirección broadcast de una red (nombre de available_networks.json o CIDR).
lz_broadcast_de_red() {
    python3 -I - "$1" <<'PY'
import sys, os, json, ipaddress
red = sys.argv[1]
cidr = red
ruta = os.path.join(os.environ.get('ANSIBLE_CENTER_PATH', ''), 'inventories', 'available_networks.json')
try:
    redes = json.load(open(ruta))['networks']
    for nombre, datos in redes.items():
        if nombre.upper() == red.upper():
            cidr = datos['cidr']
except Exception:
    pass
try:
    print(ipaddress.ip_network(cidr, strict=False).broadcast_address)
except Exception:
    pass
PY
}

launch_playbook() {
    local macs="${LZ_MACS:-}" red="${LZ_RED:-}" limit="${LZ_LIMIT:-}" playbook="${LZ_PLAYBOOK:-}" bcast=""
    local -a extra=() args=() cmd=()

    while [ "$#" -gt 0 ]; do
        case "$1" in
            -h|--help)  lz_ayuda; return 0 ;;
            --sin-escaneo) LZ_SIN_ESCANEO=1; shift ;;
            -m|--macs)  macs="${2:-}"; shift 2 ;;
            -r|--red)   red="${2:-}"; shift 2 ;;
            -l|--limit) limit="${2:-}"; shift 2 ;;
            -p|--playbook)
                if [ -z "${LZ_GENERICO:-}" ]; then echo "❌ Opción no válida: $1 (este lanzador tiene su playbook fijo)" >&2; return 1; fi
                playbook="${2:-}"; shift 2 ;;
            -B|--broadcast)
                if [ -z "${LZ_WOL:-}" ]; then echo "❌ Opción no válida: $1" >&2; return 1; fi
                bcast="${2:-}"; shift 2 ;;
            --) shift; extra=("$@"); break ;;
            *)  echo "❌ Argumento no reconocido: $1 (usa -h para ver la ayuda)" >&2; return 1 ;;
        esac
    done

    [ -z "$playbook" ] && { echo "❌ Falta el playbook (-p RUTA). Usa -h para ver la ayuda." >&2; return 1; }
    if [ -z "$macs" ]; then
        echo "❌ Falta el fichero de MACs (-m FICHERO). Disponibles:" >&2
        lz_lista_macs >&2
        return 1
    fi
    if [ -z "$red" ]; then
        echo "❌ Falta la red (-r RED). Redes en available_networks.json:" >&2
        lz_lista_redes >&2
        return 1
    fi
    if ! lz_red_valida "$red"; then
        echo "❌ Red no válida: $red. Redes disponibles:" >&2
        lz_lista_redes >&2
        return 1
    fi
    [ -x "$RUN_PLAYBOOK" ] || { echo "❌ No se encuentra run_playbook.sh en $RUN_PLAYBOOK (define ANSIBLE_CENTER_COMMON con la ruta de ansible-center-common)" >&2; return 1; }

    args=("${LZ_ARGS[@]}")
    # Sin usuario definido, quita el par "-u <vacío>" de LZ_ARGS.
    if [ -z "$LZ_USER" ]; then
        tmp=()
        for ((i = 0; i < ${#args[@]}; i++)); do
            if [ "${args[i]}" = "-u" ] && [ "${args[i+1]-unset}" = "" ]; then
                i=$((i + 1)); continue
            fi
            tmp+=("${args[i]}")
        done
        args=("${tmp[@]}")
    fi
    [ -n "$limit" ] && args+=(--limit "$limit")
    if [ -n "${LZ_WOL:-}" ]; then
        [ -z "$bcast" ] && [ -n "$red" ] && bcast="$(lz_broadcast_de_red "$red")"
        if [ -n "$bcast" ]; then
            args+=(-e "wol_broadcast=$bcast")
        else
            echo "⚠️  No se pudo calcular el broadcast (indica -r RED o -B IP); se usará el del playbook." >&2
        fi
    fi
    args+=("${extra[@]}")

    # Con escaneo hace falta sudo (nmap); sin escaneo no.
    [ -z "${LZ_SIN_ESCANEO:-}" ] && cmd=(sudo -E)
    cmd+=("$RUN_PLAYBOOK" --playbook "$playbook" --macs "$macs")
    [ -n "$red" ] && cmd+=(--red "$red")
    [ -n "${LZ_SIN_ESCANEO:-}" ] && cmd+=(--sin-escaneo)
    cmd+=(-- "${args[@]}")

    echo "▶ ${cmd[*]}"
    "${cmd[@]}"
}
