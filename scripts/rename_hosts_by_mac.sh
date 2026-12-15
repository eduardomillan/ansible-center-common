#!/bin/bash
#
# Escanea una red, localiza cada equipo activo por su MAC y le asigna un nombre de
# host derivado de esa MAC. Deja el resultado en un fichero "MAC IP Hostname" y,
# opcionalmente, escribe el nombre asignado en un fichero del equipo.
#
# Uso:
#   rename_hosts_by_mac.sh -u USUARIO [opciones] RED_CIDR
#   rename_hosts_by_mac.sh -h
#
#   RED_CIDR           Red a escanear, p. ej. 192.168.1.0/24 (obligatoria).
#   -u USUARIO         Usuario SSH de los equipos (obligatorio). Debe tener sudo
#                      SIN contraseña (NOPASSWD) para los comandos que usa el script.
#   -i FICHERO_CLAVE   Clave privada SSH a usar (opcional; por defecto, las de ~/.ssh).
#   -p PREFIJO         Prefijo del nombre generado (por defecto: host).
#                      El nombre es PREFIJO-<MAC sin separadores>-<último octeto IP>,
#                      p. ej. host-B42E99441C9B-45.
#   -d DIR_REMOTO      Si se indica, escribe el nombre asignado en DIR_REMOTO/myhost
#                      de cada equipo (crea el directorio si no existe).
#   -o FICHERO         Fichero de resultados (por defecto: ./hosts_by_mac.txt).
#   -n, --dry-run      No cambia nada en los equipos: solo muestra lo que haría.
#   -h, --help         Muestra esta ayuda.
#
#   Variables de entorno equivalentes: SSH_USER, SSH_KEY, NAME_PREFIX, REMOTE_DIR,
#   OUTPUT_FILE. Las opciones de línea de comandos tienen prioridad.
#
# Qué hace, en orden:
#   1. Escanea la red con `nmap -sn` (necesita ejecutarse como root para obtener
#      las MAC de la tabla ARP).
#   2. Para cada equipo activo obtiene su MAC (de nmap, o de la tabla ARP como respaldo).
#   3. Calcula el nombre deseado: PREFIJO-<MAC sin separadores>-<último octeto>.
#   4. Entra por SSH con clave (sin contraseña) y lee su nombre de host actual.
#   5. Si el nombre actual no coincide, lo cambia con hostnamectl y actualiza la línea
#      127.0.1.1 de /etc/hosts (igual que playbooks/change-hostname).
#   6. Si se indicó -d, escribe el nombre en DIR_REMOTO/myhost.
#   7. Escribe el fichero de resultados con una línea por equipo:
#        MAC IP Hostname_asignado estado
#      Se reescribe en cada ejecución; no conserva entradas de escaneos anteriores.
#
# Requisitos (en esta máquina): nmap, ssh. En cada equipo: SSH con clave para
# SSH_USER y sudo sin contraseña para hostnamectl, sed, tee y mkdir/install.
#
# AVISOS:
#   - MODIFICA los equipos remotos (nombre de host y, con -d, un fichero). Usa -n
#     antes de la primera ejecución real.
#   - Solo se aceptan nombres válidos de equipo (letras, números y guiones, máx. 63
#     caracteres); los que no lo sean se marcan como ERROR y no se tocan.
#   - No se pasan contraseñas: si un equipo no acepta la clave, queda marcado como ERROR.

set -u

SSH_USER="${SSH_USER:-}"
SSH_KEY="${SSH_KEY:-}"
NAME_PREFIX="${NAME_PREFIX:-host}"
REMOTE_DIR="${REMOTE_DIR:-}"
OUTPUT_FILE="${OUTPUT_FILE:-./hosts_by_mac.txt}"
DRY_RUN=0

uso() {
    sed -n '3,/^set -u/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
}

while getopts ":u:i:p:d:o:nh-:" opt; do
    case "$opt" in
        u) SSH_USER="$OPTARG" ;;
        i) SSH_KEY="$OPTARG" ;;
        p) NAME_PREFIX="$OPTARG" ;;
        d) REMOTE_DIR="$OPTARG" ;;
        o) OUTPUT_FILE="$OPTARG" ;;
        n) DRY_RUN=1 ;;
        h) uso; exit 0 ;;
        -) case "$OPTARG" in
               help) uso; exit 0 ;;
               dry-run) DRY_RUN=1 ;;
               *) echo "Opción no reconocida: --$OPTARG" >&2; exit 2 ;;
           esac ;;
        :) echo "Falta el valor de -$OPTARG" >&2; exit 2 ;;
        *) echo "Opción no reconocida: -$OPTARG" >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

RED="${1:-}"

if [ -z "$RED" ] || [ "$#" -ne 1 ]; then
    echo "Indica exactamente una red (p. ej. 192.168.1.0/24). Usa -h para ver la ayuda." >&2
    exit 2
fi
if [ -z "$SSH_USER" ]; then
    echo "Falta el usuario SSH (-u USUARIO o SSH_USER)." >&2
    exit 2
fi
if ! [[ "$NAME_PREFIX" =~ ^[a-zA-Z0-9-]+$ ]]; then
    echo "El prefijo '$NAME_PREFIX' solo puede tener letras, números y guiones." >&2
    exit 2
fi
for cmd in nmap ssh; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "Falta el comando: $cmd" >&2; exit 1; }
done
if [ "$(id -u)" -ne 0 ]; then
    echo "Aviso: no eres root; nmap puede no obtener las MAC. Considera usar sudo -E." >&2
fi

# Opciones comunes de ssh: clave, sin contraseña, sin preguntas interactivas.
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new)
[ -n "$SSH_KEY" ] && SSH_OPTS+=(-i "$SSH_KEY")

# Nombre de host válido: letras, números y guiones, sin empezar ni acabar en guion.
nombre_valido() {
    [[ "$1" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]]
}

# Lista "IP MAC" de los equipos activos de la red (MAC vacía si nmap no la da).
escanear_red() {
    # nmap muestra "Nmap scan report" y, después, "MAC Address:" (si la tiene).
    # Cada equipo se emite al empezar el siguiente o al final, para que la MAC
    # que llega en la línea posterior quede asociada a su IP.
    nmap -sn "$RED" 2>/dev/null | awk '
        function flush() { if (ip != "") print ip, mac; ip = ""; mac = "" }
        /Nmap scan report for/ {
            flush()
            if (match($0, /[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) ip = substr($0, RSTART, RLENGTH)
            next
        }
        /MAC Address:/ && ip != "" { mac = $3 }
        END { flush() }
    '
}

# Lee el nombre actual del equipo por SSH. Devuelve vacío si falla.
nombre_actual() {
    ssh "${SSH_OPTS[@]}" "$SSH_USER@$1" 'hostname' 2>/dev/null
}

# Cambia el nombre del equipo y actualiza 127.0.1.1 en /etc/hosts.
cambiar_nombre() {
    local ip=$1 nuevo=$2
    ssh "${SSH_OPTS[@]}" "$SSH_USER@$ip" \
        "sudo -n hostnamectl set-hostname '$nuevo' && \
         ( sudo -n grep -q '^127\.0\.1\.1' /etc/hosts && \
           sudo -n sed -i 's/^127\.0\.1\.1.*/127.0.1.1 $nuevo/' /etc/hosts || \
           echo '127.0.1.1 $nuevo' | sudo -n tee -a /etc/hosts >/dev/null )" >/dev/null 2>&1
}

# Escribe el nombre asignado en DIR_REMOTO/myhost.
escribir_fichero_remoto() {
    local ip=$1 nombre=$2
    ssh "${SSH_OPTS[@]}" "$SSH_USER@$ip" \
        "sudo -n mkdir -p '$REMOTE_DIR' && echo '$nombre' | sudo -n tee '$REMOTE_DIR/myhost' >/dev/null" \
        >/dev/null 2>&1
}

echo "Escaneando $RED..."
mapfile -t equipos < <(escanear_red)
if [ "${#equipos[@]}" -eq 0 ]; then
    echo "No se encontraron equipos activos en $RED." >&2
    exit 1
fi

tmp_out="$(mktemp)"
trap 'rm -f "$tmp_out"' EXIT

for linea in "${equipos[@]}"; do
    read -r ip mac <<< "$linea"
    if [ -z "$mac" ]; then
        mac="$(ip neigh show "$ip" 2>/dev/null | awk '{print $5; exit}')"
    fi
    if ! [[ "$mac" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]]; then
        echo "$ip - - sin_mac" >> "$tmp_out"
        echo "[$ip] sin MAC: omitido"
        continue
    fi

    mac_hex="$(echo "$mac" | tr -d ':' | tr 'a-f' 'A-F')"
    ultimo_octeto="${ip##*.}"
    deseado="${NAME_PREFIX}-${mac_hex}-${ultimo_octeto}"
    if ! nombre_valido "$deseado"; then
        echo "$mac $ip $deseado ERROR_nombre_no_valido" >> "$tmp_out"
        echo "[$ip] nombre no válido: $deseado"
        continue
    fi

    actual="$(nombre_actual "$ip")"
    if [ -z "$actual" ]; then
        echo "$mac $ip $deseado ERROR_ssh" >> "$tmp_out"
        echo "[$ip] no se pudo conectar por SSH con la clave"
        continue
    fi

    if [ "$actual" = "$deseado" ]; then
        estado="ya_correcto"
    elif [ "$DRY_RUN" -eq 1 ]; then
        estado="simulado ($actual -> $deseado)"
    elif cambiar_nombre "$ip" "$deseado"; then
        estado="renombrado (era $actual)"
    else
        estado="ERROR_cambio_nombre"
    fi

    if [ -n "$REMOTE_DIR" ] && [ "$DRY_RUN" -eq 0 ] && [ "$estado" != "ERROR_cambio_nombre" ]; then
        escribir_fichero_remoto "$ip" "$deseado" || estado="$estado; ERROR_fichero"
    fi

    echo "$mac $ip $deseado $estado" >> "$tmp_out"
    echo "[$ip] $mac -> $deseado: $estado"
done

mv "$tmp_out" "$OUTPUT_FILE"
trap - EXIT
echo
echo "Resultados en: $OUTPUT_FILE"
cat "$OUTPUT_FILE"
