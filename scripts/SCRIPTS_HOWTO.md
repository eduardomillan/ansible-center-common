# SCRIPTS_HOWTO.md - Guía de Scripts

Documentación breve de los scripts auxiliares de `scripts/`. Son utilidades independientes de Ansible usadas para generar inventarios, convertir formatos y verificar/mantener la correspondencia MAC↔IP de los equipos del centro.

> **`$ANSIBLE_CENTER_PATH`**: si tienes definida esta variable de entorno apuntando a tu repo de datos privado (p. ej. `export ANSIBLE_CENTER_PATH="$HOME/ansible-center-boca"` — ver detalles en el `README.md` del repo, sección "Variable de entorno `ANSIBLE_CENTER_PATH`"), `obtener_macs_ip_red.sh`, `createinv_macs_v4.py` y `verifica_mac_ip_v3.py` la usan para localizar datos sin que tengas que pasar rutas completas:

> - **Redes predefinidas**: los tres la leen de `available_networks.json`, buscándolo en `$ANSIBLE_CENTER_PATH/inventories/` y, si no está definida la variable o no existe ahí, en `inventories/` del propio repo (`ansible-center-common`). Si no lo encuentran en ninguno de los dos sitios: `createinv_macs_v4.py`/`verifica_mac_ip_v3.py` usan un pequeño fallback embebido en el script; `obtener_macs_ip_red.sh` en cambio autodetecta la red local de la máquina (ver su propia sección más abajo).

> - **Fichero de MACs** (el argumento `macs.txt`/`archivo.txt` que le pasas): si no existe tal cual en el directorio actual, también se busca por su nombre en `$ANSIBLE_CENTER_PATH/macs/` y, por compatibilidad con repos antiguos, en `$ANSIBLE_CENTER_PATH/inventories/`; después, lo mismo en `macs/` e `inventories/` del propio repo. Así puedes ejecutar, por ejemplo, `sudo -E ./scripts/verifica_mac_ip_v3.py macs_aula.txt RED_EJEMPLO` desde `ansible-center-common` aunque ese fichero viva en `ansible-center-boca/macs/`. Convención: los ficheros `macs_*.txt` van en `macs/` (hermano de `inventories/`). Para este fichero no hay fallback embebido: si no se encuentra en ningún sitio, el script termina con error.

> - **Dónde guardan su resultado `obtener_macs_ip_red.sh` y `createinv_macs_v4.py`**: `obtener_macs_ip_red.sh` escribe `macs/macs_<RED>_temp.txt` en `$ANSIBLE_CENTER_PATH/` si la variable está definida, o en el **directorio actual** (no del repo del script) si no, creando el directorio si no existe. `createinv_macs_v4.py`, en cambio, escribe su inventory **temporal en `/tmp`** (ver más abajo): es válido solo para una ejecución y nunca se guarda en el repo (`inventory_<RED>_generated.ini`). En ambos nombres `<RED>` es `MACROLAN`/`LAN`/`LOCAL`, el nombre indicado por parámetro, o el CIDR si se pasó directamente (con `/` sustituido por `-`).
>
> ⚠️ **Ojo con `sudo`**: por defecto `sudo` limpia el entorno y no propaga `ANSIBLE_CENTER_PATH` al proceso elevado, aunque la tengas exportada en tu shell. Usa **`sudo -E`** (no `sudo` a secas) para que estos scripts la vean. Si se te olvida, el propio script lo detecta y te lo recuerda en el aviso/error.

Los scripts están ordenados a continuación según el orden lógico en que se usan habitualmente (ver [Uso habitual](#-uso-habitual-flujo-de-trabajo)), no alfabéticamente.

## 📑 Índice

1. [obtener_macs_ip_red.sh](#obtener_macs_ip_redsh)
2. [createinv_macs_v4.py](#createinv_macs_v4py)
3. [verifica_mac_ip_v3.py](#verifica_mac_ip_v3py)
4. [create_cssh_macs_dynamic.py](#create_cssh_macs_dynamicpy)
5. [fix_ssh_keys.sh](#fix_ssh_keyssh)
6. [rename_hosts_by_mac.sh](#rename_hosts_by_macsh)

---

## 📋 Tabla resumen

| Orden | Script | Tipo | Propósito | Requiere sudo/nmap | Entrada | Salida |
|---|---|---|---|---|---|---|
| 1 | `obtener_macs_ip_red.sh` | Bash | Escaneo de red MACROLAN/LAN (`available_networks.json`) o autodetectada → lista MAC/IP | Sí (nmap) | `[LOCAL\|NOMBRE_RED\|CIDR]` (opcional) | `macs/macs_<RED>_temp.txt` (en `$ANSIBLE_CENTER_PATH` o en el directorio actual) |
| 2 | `createinv_macs_v4.py` | Python | Inventario Ansible INI a partir de MACs (clave = hostname, IP en `ansible_host`), red predefinida o CIDR libre | Sí | `macs.txt [red\|CIDR]` | `/tmp/ansible-center-XXXXXX/inventory_<RED>_generated.ini` (temporal, se descarta) |
| 3 | `verifica_mac_ip_v3.py` | Python | Comprueba si las IPs de un fichero MAC/IP/HOST siguen siendo correctas, red predefinida o CIDR libre | Sí (nmap) | `archivo.txt [red]` | `archivo_result.txt` |
| 4 | `create_cssh_macs_dynamic.py` | Python | MACs/IPs → fichero ClusterSSH, agrupado por prefijo de IP con formato de lista `{a,b,c}` | No | `macs.txt [grupo]` | `/tmp/ansible-center-XXXXXX/cssh_<archivo>_generated.txt` (temporal) |
| 5 | `fix_ssh_keys.sh` | Bash | Purga y regenera entradas de `known_hosts` para una red /24 | Sí (nmap, ssh-keyscan) | `<red_base> (ej. 192.168.1.0)` | Actualiza `~/.ssh/known_hosts` (+ backup) |
| 6 | `rename_hosts_by_mac.sh` | Bash | Asigna a cada equipo activo un nombre derivado de su MAC (`PREFIJO-MAC-octeto`) y lo aplica por SSH con clave | Sí (nmap); sudo sin contraseña en los equipos | `-u USUARIO [opciones] RED_CIDR` | `./hosts_by_mac.txt` (MAC IP Hostname estado) |

---

## 🔁 Uso habitual (flujo de trabajo)

Flujo recomendado de principio a fin, desde que no se conoce nada de la red hasta el mantenimiento periódico del inventario:

1. **Descubrir equipos** → `obtener_macs_ip_red.sh`
   Escanea la red (MACROLAN/LAN de `available_networks.json`, o la red local autodetectada si no hay fichero de redes) y genera un fichero MAC/IP inicial (`macs/macs_<RED>_temp.txt`, en `$ANSIBLE_CENTER_PATH` o en el directorio actual). Es el punto de partida cuando todavía no existe un fichero `macs_*.txt` con los equipos del aula/centro.

2. **Generar el inventario Ansible** → `createinv_macs_v4.py macs.txt [red]`
   A partir del fichero de MACs (el generado en el paso 1, o uno ya existente), crea un inventario **temporal** `/tmp/ansible-center-XXXXXX/inventory_<RED>_generated.ini` (se borra a mano, o solo `run_playbook.sh` lo borra al terminar), listo para usar con los playbooks de `playbooks/` (ver `AGENTS.md`).

3. **Mantenimiento periódico** → `verifica_mac_ip_v3.py macs.txt [red]`
   Con el tiempo, en redes DHCP las IPs pueden cambiar de equipo. Este script se ejecuta periódicamente para detectarlo y regenerar los datos actualizados (`archivo_result.txt`), que pueden volver a alimentar el paso 2.

4. **Acceso interactivo** → `create_cssh_macs_dynamic.py macs.txt grupo`
   Cuando se necesita abrir sesión en varias máquinas a la vez (por ejemplo, para revisar algo manualmente), este script genera el fichero de configuración para abrir una sesión ClusterSSH a todo un grupo.

5. **Solucionar avisos SSH** → `fix_ssh_keys.sh <red_base>`
   Si tras el paso 3 se detecta que las IPs han cambiado, los fingerprints SSH guardados en `known_hosts` quedan obsoletos. Este script limpia y regenera `known_hosts` para evitar errores de "host key verification failed" antes de volver a conectar (pasos 2 o 4).

---

## obtener_macs_ip_red.sh

**Propósito**: Escanea una red para obtener los pares MAC/IP activos. La red se determina automáticamente, o se puede indicar explícitamente con un parámetro opcional. **Requiere ejecutarse con `sudo`** (comprobado explícitamente al inicio): `nmap -sn` solo revela direcciones MAC (vía ARP) cuando corre como root; sin privilegios detecta los hosts activos pero el fichero de salida queda vacío sin avisar de por qué — por eso el script ahora rechaza ejecutarse sin root en vez de generar un resultado vacío silenciosamente.

**Uso**:
```bash
sudo ./obtener_macs_ip_red.sh                # red automática (ver más abajo)
sudo ./obtener_macs_ip_red.sh LOCAL          # fuerza la red local autodetectada
sudo ./obtener_macs_ip_red.sh RED_EJEMPLO       # nombre de red de available_networks.json
sudo ./obtener_macs_ip_red.sh 192.168.1.0/24 # CIDR directo

# Si usas $ANSIBLE_CENTER_PATH para que localice available_networks.json
# en tu repo privado, recuerda sudo -E (ver nota al principio del documento):
sudo -E ./obtener_macs_ip_red.sh RED_EJEMPLO
```

**Comportamiento**: sin argumentos, determina la red a escanear en este orden:
1. Red `MACROLAN` de `available_networks.json`.
2. Si no existe, red `LAN` de ese mismo fichero.
3. Si no existe ninguna de las dos, o no se encuentra el fichero en ningún sitio: autodetecta la red local de la máquina (prioriza la interfaz de la ruta por defecto a Internet; si no puede determinarla, usa la primera red local válida, descartando `lo` y direcciones link-local `169.254.0.0/16`).
4. Si tampoco es posible autodetectarla (por ejemplo, no hay comando `ip` disponible), el script termina con error en vez de escanear una red arbitraria.

Con un argumento, en cambio:
- `LOCAL` fuerza la autodetección de la red local (paso 3 anterior), ignorando `available_networks.json` aunque exista.
- Si tiene forma de CIDR (ej. `192.168.1.0/24`), se usa directamente como red a escanear.
- En cualquier otro caso, se interpreta como el identificador de una red dentro de `available_networks.json` (ej. `RED_EJEMPLO`, `RED_EJEMPLO`); si no se encuentra ahí (o no existe el fichero), el script termina con error indicándolo.

En cada caso avisa por `stdout`/`stderr` de qué red ha elegido y de dónde la ha obtenido. Después ejecuta `nmap -sn` sobre esa red y, con `awk`, extrae de la salida cada MAC junto a su IP, guardando el resultado en `macs_<RED>_temp.txt` (p. ej. `macs_MACROLAN_temp.txt`, `macs_LOCAL_temp.txt`, `macs_RED_EJEMPLO_temp.txt`, o `macs_192.168.1.0-24_temp.txt` si se usó un CIDR directo — el `/` se sustituye por `-` para que sea un nombre de fichero válido) dentro de un directorio `macs/`: en `$ANSIBLE_CENTER_PATH/macs/` si esa variable está definida, o en `macs/` del **directorio actual** en caso contrario (creando el directorio si no existe). Si el fichero queda vacío (ningún host de esa red devolvió MAC) lo avisa explícitamente en vez de dar un falso "✅" — normalmente indica que la red escaneada no es accesible por ARP desde esta máquina (red distinta, a través de un router), o que el script no se ejecutó con privilegios de root. Es el script más simple del conjunto; sirve como generador inicial de los ficheros `macs_*.txt` que consumen el resto de scripts.

---

## createinv_macs_v4.py

**Propósito**: Genera un inventario Ansible INI (`inventory_<RED>_generated.ini`) a partir de un fichero de MACs, resolviendo la IP actual de cada equipo mediante un escaneo `nmap -sn`. Es la versión más completa del generador de inventarios.

**Uso**:
```bash
sudo python3 createinv_macs_v4.py macs.txt                  # red por defecto (MACROLAN)
sudo python3 createinv_macs_v4.py macs.txt RED_EJEMPLO          # red predefinida
sudo python3 createinv_macs_v4.py macs.txt 192.168.1.0/24    # red CIDR libre
python3 createinv_macs_v4.py                                 # ver ayuda
```

**Comportamiento**:
- Lee líneas `MAC [IP] [HOSTNAME]` (separadas por espacios) **o** `MAC,HOSTNAME` (separadas por coma, sin IP — formato de `macs_inventari.txt`; ver `AGENTS.md`, sección "Generación de `macs_inventari.txt`"), detectando automáticamente cuál de los dos usa cada línea; si falta el hostname, genera uno automático (`equipo-<mac>`).
- Las MAC con valor `no-mac`/`wrong-mac` (equipos sin MAC fiable en el origen) se omiten con un aviso informativo (no se cuentan como error de formato).
- Acepta como red a escanear tanto nombres predefinidos — cargados desde `inventories/available_networks.json` (ver nota al principio de este documento) — como cualquier red en formato **CIDR** (ej. `10.0.0.0/16`), validando el formato.
- **`--sin-escaneo`**: no ejecuta `nmap` (no necesita `sudo` ni estar en la red del aula). Genera el inventory solo con `mac_address` y `host_name`, sin `ansible_host`, para playbooks que no se conectan por IP, como Wake-on-LAN (equipos apagados). `run_playbook.sh` lo acepta también (`--sin-escaneo`).
- **Limitación del escaneo (ARP)**: las MAC solo se obtienen de equipos del **mismo segmento de red** que la máquina que ejecuta el script; a través de un router `nmap` ve los equipos pero no su MAC, y el inventory saldría vacío. Ejecútalo desde un equipo de la red a escanear.
- Requiere permisos sudo (los comprueba con `sudo -n true` antes de lanzar `nmap`).
- La clave de cada host en el inventario es el **hostname**; la IP se asigna a la variable estándar `ansible_host`, y se añaden `mac_address`/`host_name` como variables adicionales.
- Si no encuentra la MAC en el escaneo, usa la IP original del fichero (si existe, marcando `estado=no_encontrado`) o comenta la línea.
- Conserva los permisos del fichero de MACs original y los aplica al fichero generado.
- El fichero de salida incluye cabecera con metadatos (red escaneada, archivo fuente).
- Es un inventario **temporal**: se guarda como `inventory_<RED>_generated.ini` (ej. `inventory_MACROLAN_generated.ini`, `inventory_RED_EJEMPLO_generated.ini`, o `inventory_192.168.1.0-24_generated.ini` si se usó un CIDR directo) en `/tmp`, en un directorio nuevo `ansible-center-XXXXXX` (modo 700; si corre bajo `sudo`, pasa a ser del usuario que lo invocó). Si `ANSIBLE_CENTER_TMPDIR` apunta a un directorio existente, usa ese (así lo hace `run_playbook.sh`, que lo crea y lo borra al salir con `trap`). Ejecutado a mano, la ruta sale en la línea `RUTA_SALIDA=...` y hay que borrarlo cuando no haga falta.

---

## verifica_mac_ip_v3.py

**Propósito**: Comprueba si las IPs registradas en un fichero `MAC IP HOST` siguen correspondiendo a esas MACs, útil en redes DHCP donde la IP puede cambiar con el tiempo. Es la versión más completa del verificador.

**Uso**:
```bash
sudo python3 verifica_mac_ip_v3.py equipos.txt                  # red por defecto (MACROLAN)
sudo python3 verifica_mac_ip_v3.py equipos.txt wifi_alu           # red predefinida
sudo python3 verifica_mac_ip_v3.py equipos.txt 192.168.1.0/24      # red CIDR libre
python3 verifica_mac_ip_v3.py                                      # ver ayuda
```

**Comportamiento**:
- Acepta como red a escanear nombres predefinidos — cargados desde `inventories/available_networks.json` (ver nota al principio de este documento) — o cualquier CIDR libre.
- Escanea una sola vez la red indicada (con `sudo nmap -sn`, igual que `createinv_macs_v4.py`, para asegurar que se detectan direcciones MAC vía ARP aunque el script no se haya invocado ya como root) y construye un mapa MAC→IP. Si no detecta ninguna MAC pese a tener equipos que verificar, avisa explícitamente de que puede ser un problema de privilegios o de alcance de red (ARP no atraviesa routers), en vez de limitarse a marcar todo como "no encontrado" sin explicación.
- Necesita que el fichero de entrada ya traiga una IP por equipo (es lo que verifica); el formato `MAC,HOSTNAME` sin IP (`macs_inventari.txt`) no aporta nada que comprobar, así que esas líneas se detectan y se omiten con un aviso en vez de tratarse como MAC inválida.
- Para cada equipo del fichero de entrada, compara la IP esperada con la IP actual encontrada: marca como correcta (✅), incorrecta (⚠️, indicando la IP esperada) o no encontrada (❌).
- Genera `archivo_result.txt` (junto al fichero de entrada ya resuelto, por lo que respeta igualmente `$ANSIBLE_CENTER_PATH`) con el detalle, un resumen de estadísticas y una sección final con los datos actualizados (`MAC IP_ACTUAL HOST`) lista para sustituir al fichero original.

---

## create_cssh_macs_dynamic.py

**Propósito**: Convierte un fichero de MACs (formato `MAC IP HOST`) en un fichero de configuración para [ClusterSSH](https://github.com/duncs/clusterssh) (`cssh -c archivo.txt grupo`), agrupando los hosts por los 3 primeros octetos de su IP.

**Uso**:
```bash
python3 create_cssh_macs_dynamic.py macs_aula.txt biblioteca
```

**Comportamiento**:
- Ignora líneas vacías, comentarios (`#`) y líneas con `DOWN`.
- Necesita una IP por equipo para poder conectar por ClusterSSH; el formato `MAC,HOSTNAME` sin IP (`macs_inventari.txt`) se detecta y se omite con un aviso, en vez de intentar construir un host sin dirección.
- Agrupa los hosts por prefijo de red (3 primeros octetos de la IP).
- Para cada grupo, lista los octetos finales entre llaves separados por comas: `grupo prefijo.{10,11,12}` — un formato explícito y predecible, sin intentar compactar en rangos `{inicio..fin}` (lo que evitaría errores si hay huecos en la numeración).
- Guarda el resultado en `cssh_<nombre_entrada>_generated.txt` dentro de un directorio temporal en `/tmp` (`ansible-center-XXXXXX`, modo 700; si corre bajo `sudo`, pasa a ser del usuario que invocó sudo). Si `ANSIBLE_CENTER_TMPDIR` apunta a un directorio existente, usa ese. La ruta sale en la salida del script. Es temporal: bórralo cuando ya no lo necesites.
- Muestra también el contenido por pantalla.
- `csshs/cssh_macs_aula_alu_sample.txt` en el repo es solo un ejemplo del formato de salida.

---

## fix_ssh_keys.sh

**Propósito**: Resuelve conflictos de `known_hosts` cuando las IPs de una red /24 han cambiado de equipo (típico en redes con DHCP), eliminando las entradas antiguas y añadiendo los fingerprints SSH actuales.

**Uso**:
```bash
./fix_ssh_keys.sh 192.168.1.0
```

**Comportamiento**:
1. Hace backup de `~/.ssh/known_hosts` con timestamp.
2. Elimina (`ssh-keygen -R`) las entradas de las 254 IPs posibles de la red indicada.
3. Escanea la red con `nmap -sn` y usa `ssh-keyscan` para añadir los fingerprints de los hosts activos.

**Requisitos**: `nmap`, `ssh-keygen`, `ssh-keyscan` disponibles; permisos para escanear la red.

---

## rename_hosts_by_mac.sh

Versión genérica del antiguo `network_scanner_v2.sh` de boca. Escanea una red, asigna
a cada equipo un nombre de host derivado de su MAC y lo aplica por SSH.

**Uso**:
```bash
sudo -E scripts/rename_hosts_by_mac.sh -n -u <usuario> 192.168.1.0/24   # simulación
sudo -E scripts/rename_hosts_by_mac.sh -u <usuario> -d /opt/app 192.168.1.0/24
```

**Opciones**:
- `-u USUARIO`: usuario SSH de los equipos (obligatorio). Debe tener `sudo` sin contraseña
  para `hostnamectl`, `sed`, `tee` y `mkdir`.
- `-i FICHERO_CLAVE`: clave privada SSH (por defecto, las de `~/.ssh`).
- `-p PREFIJO`: prefijo del nombre (por defecto `host`). El nombre es
  `PREFIJO-<MAC sin separadores>-<último octeto>`, p. ej. `host-B42E99441C9B-45`.
- `-d DIR_REMOTO`: escribe el nombre asignado en `DIR_REMOTO/myhost` de cada equipo.
- `-o FICHERO`: fichero de resultados (por defecto `./hosts_by_mac.txt`).
- `-n, --dry-run`: no cambia nada en los equipos; muestra lo que haría.
- `-h, --help`: ayuda completa.

Variables de entorno equivalentes: `SSH_USER`, `SSH_KEY`, `NAME_PREFIX`, `REMOTE_DIR`, `OUTPUT_FILE`.

**Qué hace**:
1. Escanea la red con `nmap -sn`.
2. Obtiene la MAC de cada equipo (de nmap o de la tabla ARP). Los que no tienen MAC se omiten.
3. Entra por SSH con clave y lee su nombre actual. Si no coincide con el deseado, lo cambia
   con `hostnamectl` y actualiza la línea `127.0.1.1` de `/etc/hosts`.
4. Con `-d`, escribe el nombre en `DIR_REMOTO/myhost`.
5. Escribe el fichero de resultados (se reescribe en cada ejecución).

**Avisos**:
- Modifica los equipos remotos. Usa `-n` antes de la primera ejecución real.
- No pide ni guarda contraseñas. Si un equipo no acepta la clave, se marca como `ERROR_ssh`.
- Los nombres que no son válidos (letras, números y guiones, máx. 63) se marcan como
  `ERROR_nombre_no_valido` y no se tocan.
- No borra nada en los equipos.
