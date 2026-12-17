# PLAYBOOKS.md - Catálogo de playbooks

Catálogo de todos los playbooks de `playbooks/`, agrupados por carpeta. Cada grupo
incluye su uso detallado (ubicación, archivos, variables, requisitos y ejemplos).

Todos los comandos de ejemplo usan `-i inventories/inventory.ini`. Con los lanzadores
(`playbooks/playbook_launcher.sh`) no hace falta inventario: se genera desde un fichero de MACs.

## 📑 Índice

1. [Lanzadores de playbooks](#lanzadores-de-playbooks)
2. [change-hostname](#change-hostname)
3. [create-lliurex-user](#create-lliurex-user)
4. [exec-remote-script](#exec-remote-script)
5. [klavaro-ktouch-install](#klavaro-ktouch-install)
6. [pinta-install](#pinta-install)
7. [poweroff](#poweroff)
8. [restart](#restart)
9. [ssh-check](#ssh-check)
10. [unityhub-install](#unityhub-install)
11. [veyon-install](#veyon-install)
12. [wake-on-lan](#wake-on-lan)
13. [Ficheros de apoyo](#ficheros-de-apoyo)

---

## change-hostname

| Playbook | Qué hace |
|---|---|
| `change_host_name.yml` | Cambia el nombre de host (`host_name`) con el módulo `hostname` y actualiza `/etc/hosts` (línea `127.0.1.1`). |

### Uso detallado

**Propósito**: Cambiar el nombre de host (hostname) en máquinas remotas

**Ubicación**: `playbooks/change-hostname/`

**Archivos**:
- `change_host_name.yml` - Playbook principal
- `ansible.cfg` - Configuración del playbook

**Descripción**:
Automatiza el cambio de hostname en máquinas Linux. Actualiza:
- Archivo `/etc/hostname`
- Archivo `/etc/hosts` (sustituye el hostname anterior y fija siempre
  `127.0.1.1` al nombre nuevo, aunque `/etc/hosts` conservara el nombre de la imagen
  original o no tuviera esa línea)
- Configuración actual del sistema (módulo `hostname`)

**Uso**:
```bash
ansible-playbook playbooks/change-hostname/change_host_name.yml \
  -i inventories/inventory.ini \
  -e "host_name=nuevo-nombre"
```

**Variables requeridas**:
- `host_name`: Nuevo nombre de host (ej: `lab-pc-01`)

**Requisitos**:
- Acceso sudo a las máquinas
- Grupo de hosts definido como `devices` en inventario

**Notas**:
- Requiere reinicio para aplicar completamente en algunos casos

---

## create-lliurex-user

| Playbook | Qué hace |
|---|---|
| `create_user_basic.yml` | Crea un usuario con contraseña y, opcionalmente, sudo. Valida que se pasa la contraseña. |
| `create_user_like_lliurex.yml` | Crea un usuario con los mismos grupos secundarios que `lliurex` en cada equipo (los lee de cada máquina). No cambia la contraseña de un usuario existente. |

### Uso detallado

**Propósito**: Crear nuevos usuarios en máquinas LliureX

**Ubicación**: `playbooks/create-lliurex-user/`

**Archivos**:
- `create_user_basic.yml` - Crea un usuario con los datos indicados
- `create_user_like_lliurex.yml` - Crea un usuario con los mismos grupos que `lliurex`
- `group_vars.yml` - Variables comunes
- `LEEME.txt` - Instrucciones de uso

**Descripción**:
Automatiza la creación de usuarios locales en máquinas Linux/LliureX con:
- Creación de cuenta de usuario
- Configuración de shell (bash)
- Permisos sudo (opcional)
- Directorios home

**Uso**:
```bash
ansible-playbook playbooks/create-lliurex-user/create_user_basic.yml \
  -i inventories/inventory.ini \
  -e "username=nuevouser"
```

**Variables** (`create_user_basic.yml`):
- `username`: Nombre de usuario a crear (ej: `alumno01`)
- `user_password`: Contraseña (opcional, puede ser vacía)
- `sudoers`: Boolean para agregar a grupo sudo (true/false)

**Requisitos**:
- Acceso sudo
- Sistema operativo compatible con LliureX

**Variante `create_user_like_lliurex.yml`**: crea un usuario con los **mismos grupos
secundarios que el usuario `lliurex` de cada equipo** (los lee con `id -Gn lliurex` en
cada máquina, así no hay lista fija que se desfase: p. ej. `dialout` o `vboxusers` no
están en todos los equipos). Con `update_password: on_create` no cambia la contraseña de
un usuario que ya existe.
```bash
ansible-playbook playbooks/create-lliurex-user/create_user_like_lliurex.yml \
  -i inventories/inventory.ini -u usuario --ask-become-pass \
  -e new_user=<usuario> -e new_user_password=<contraseña>
```
- `new_user`, `new_user_password`: obligatorias.
- `reference_user` (por defecto `lliurex`): usuario del que se copian los grupos.
- Si Ansible falla con `cannot import name 'environmentfilter'`, hay un `jinja2` en
  `~/.local` que choca con el de Ansible: lanzar con `PYTHONNOUSERSITE=1`.

---

## exec-remote-script

| Playbook | Qué hace |
|---|---|
| `exec_remote_script.yml` | Ejecuta como root un script de la máquina de control en todos los equipos (módulo `script`: copia, ejecuta y borra). |

### Uso detallado

**Propósito**: Ejecutar en los equipos cualquier script local (instaladores, ajustes...)
sin tener que escribir un playbook para cada uno.

**Ubicación**: `playbooks/exec-remote-script/`

**Archivos**:
- `exec_remote_script.yml` - Playbook principal
- `Ansible ejecutar script remoto.odt` - Propuesta original (copiaba el script a
  `/opt/lliurex/scripts/software/` y lo dejaba allí); se mantiene solo como referencia

**Descripción**:
Usa `ansible.builtin.script`: copia el script a un directorio temporal del equipo, lo
ejecuta con `sudo` y lo borra al terminar, así que no deja copias en los equipos. El script
se ejecuta con su propia línea `#!` y con `DEBIAN_FRONTEND=noninteractive`, para que
`apt` no se quede esperando una respuesta. El equipo se da por fallido si el script
termina con un código distinto de 0.

**Variables**:
- `script_path` (obligatoria): ruta del script en la máquina de control (mejor absoluta).
- `script_args`: argumentos del script (por defecto ninguno).
- `script_timeout`: segundos máximos por equipo (por defecto `1800`). En Ansible 2.10 el
  módulo `script` no admite `async` en Linux, así que el límite se aplica con
  `setsid -w timeout` en el equipo remoto; si se agota, el equipo falla con `rc=124` y se
  matan también los procesos hijos del script. El `setsid` es necesario: sin él, un script
  que toque el terminal (p. ej. `apt-get` al terminar) se queda detenido por SIGTTOU.
- `script_creates`: fichero remoto; si existe, el script no se ejecuta en ese equipo.

**Uso**:
```bash
ansible-playbook playbooks/exec-remote-script/exec_remote_script.yml \
  -i inventories/inventory.ini -u usuario --ask-pass --ask-become-pass \
  -e script_path=/ruta/instalar_algo.sh

# Con argumentos, más tiempo y sin repetir donde ya está instalado
ansible-playbook playbooks/exec-remote-script/exec_remote_script.yml \
  -i inventories/inventory.ini -u usuario --ask-pass --ask-become-pass \
  -e script_path=/ruta/instalar_algo.sh -e "script_args='--opcion valor'" \
  -e script_timeout=3600 -e script_creates=/usr/bin/algo

# Con el lanzador genérico (inventory generado desde un fichero de MACs)
sudo -E playbooks/playbook_launcher.sh -p exec-remote-script/exec_remote_script.yml \
  -m <fichero_macs> -r <red> -- -u usuario --ask-pass \
  -e script_path=/ruta/instalar_algo.sh
```

**Requisitos**:
- Acceso sudo en los equipos
- El script debe terminar con un código distinto de 0 cuando falla (p. ej. `set -e`)
- Probar primero en un equipo con `--limit`
- El ssh de Ansible asigna una pseudo-tty al script, así que stderr llega mezclado con
  stdout

---

## klavaro-ktouch-install

| Playbook | Qué hace |
|---|---|
| `playbook_klavaro_ktouch_install.yml` | Instala Klavaro y KTouch en LliureX 23 (Ubuntu 22.04). Solo avisa si el sistema no es LliureX 23. |

### Uso detallado

**Propósito**: Instalar herramientas educativas de mecanografía

**Ubicación**: `playbooks/klavaro-ktouch-install/`

**Archivos**:
- `playbook_klavaro_ktouch_install.yml` - Playbook principal
- `ansible.cfg` - Configuración del playbook

**Descripción**:
Instala automáticamente las aplicaciones educativas:
- **Klavaro**: Software de mecanografía avanzado
- **KTouch**: Tutor de mecanografía para KDE

**Uso**:
```bash
ansible-playbook playbooks/klavaro-ktouch-install/playbook_klavaro_ktouch_install.yml \
  -i inventories/inventory.ini \
  -l lab_machines
```

**Requisitos**:
- Máquinas con gestor de paquetes (apt/yum)
- Acceso sudo
- Conectividad a repositorios de paquetes

---

## pinta-install

| Playbook | Qué hace |
|---|---|
| `instalar_pinta_basic.yml` | Instala Pinta en todos los equipos (copia y ejecuta `pinta-latest-install.sh`). |
| `instalar_pinta_advanced.yml` | Igual, pero salta los equipos que ya tienen Pinta instalado. |

Script auxiliar: `pinta-latest-install.sh`.

### Uso detallado

**Propósito**: Instalar Pinta (editor de imágenes educativo)

**Ubicación**: `playbooks/pinta-install/`

**Archivos**:
- `instalar_pinta_basic.yml` - Instalación sencilla
- `instalar_pinta_advanced.yml` - Instalación con opciones adicionales
- `pinta-latest-install.sh` - Script auxiliar de instalación
- `ansible.cfg` - Configuración del playbook

**Descripción**:
Instala Pinta, una herramienta educativa de edición de imágenes similar a Paint.

**Uso**:
```bash
ansible-playbook playbooks/pinta-install/instalar_pinta_basic.yml \
  -i inventories/inventory.ini
```

**Requisitos**:
- Acceso sudo
- Gestor de paquetes disponible

---

## poweroff

| Playbook | Qué hace |
|---|---|
| `poweroff_basic.yml` | Apaga los equipos en segundo plano con un pequeño retardo. |
| `poweroff_nowait.yml` | Igual que el básico, pensado para lanzarse sin esperar al equipo. |
| `poweroff_enhanced.yml` | Apaga con `shutdown +N`, que programa el apagado y vuelve enseguida. |
| `poweroff_delayed.yml` | Programa el apagado para unos minutos concretos. |
| `poweroff_cancel.yml` | Cancela un apagado programado. |
| `poweroff_multi_os.yml` | Apaga equipos con varios sistemas operativos (apagado multiplataforma). |

⚠️ Operación destructiva: confirmar antes de ejecutar.

### Uso detallado

**Propósito**: Apagar máquinas remotas

**Ubicación**: `playbooks/poweroff/`

**Archivos** (variantes según el caso):
- `poweroff_basic.yml` - Apagado directo
- `poweroff_delayed.yml` - Apagado con retardo
- `poweroff_enhanced.yml` - Apagado con comprobaciones adicionales
- `poweroff_nowait.yml` - Apagado en segundo plano, sin esperar al equipo
- `poweroff_cancel.yml` - Cancela un apagado programado
- `poweroff_multi_os.yml` - Apagado en equipos con varios sistemas operativos
- `LEEME.txt` - Instrucciones de uso

**Uso**:
```bash
ansible-playbook playbooks/poweroff/poweroff_basic.yml \
  -i inventories/inventory.ini \
  -l machines_to_shutdown
```

**Advertencia**: ⚠️ Operación destructiva, requiere confirmación

---

## restart

| Playbook | Qué hace |
|---|---|
| `restart.yml` | Reinicio por tandas del 25 %, espera a que cada equipo vuelva y comprueba SSH. |
| `restart_fast.yml` | Lanza el reinicio en segundo plano y no espera a que el equipo vuelva. Comprobar después con `wake-on-lan/verify_boot.yml`. |

### Uso detallado

**Propósito**: Reiniciar máquinas remotas

**Ubicación**: `playbooks/restart/`

**Archivos**:
- `restart.yml` - Reinicio ordenado por tandas del 25 % (`serial`), con espera a que el equipo vuelva (`reboot_timeout: 600`)
- `restart_fast.yml` - Reinicio sin esperar: lanza `shutdown -r` en segundo plano y no comprueba que el equipo vuelva
- `LEEME.txt` - Instrucciones de uso
- `ansible.cfg` - Configuración del playbook

**Uso**:
```bash
ansible-playbook playbooks/restart/restart.yml \
  -i inventories/inventory.ini

# Sin esperar a que vuelvan (comprobar después con wake-on-lan/verify_boot.yml)
ansible-playbook playbooks/restart/restart_fast.yml \
  -i inventories/inventory.ini
```

**Comportamiento de `restart.yml`**:
- Muestra el tiempo de actividad (`uptime`) antes de reiniciar
- Espera a que el equipo vuelva y responda por SSH
- Comprueba que el puerto 22 está abierto; si no, avisa sin dar error

**Comportamiento de `restart_fast.yml`**:
- Cada ejecución reinicia los equipos; la tarea siempre se marca como cambiada
- No hay confirmación de que hayan vuelto

---

## ssh-check

| Playbook | Qué hace |
|---|---|
| `ssh_check_basic.yaml` | Comprueba si cada equipo responde por SSH (sí/no). |
| `ssh_check_advanced.yaml` | Distingue encendido/apagado, puerto cerrado y error de autenticación. |

### Uso detallado

**Propósito**: Verificar conectividad SSH a hosts

**Ubicación**: `playbooks/ssh-check/`

**Archivos principales**:
- `ssh_check_basic.yaml` - Comprobación rápida (ping SSH, conexión sí/no)
- `ssh_check_advanced.yaml` - Comprobación detallada (distingue encendido/apagado, puerto cerrado, error de autenticación, etc.)

**Descripción**:
Verifica que la conectividad SSH esté disponible en todos los hosts del inventario. Útil para:
- Diagnosticar problemas de conectividad
- Validar configuración SSH
- Probar nuevos hosts

**Uso**:
```bash
ansible-playbook playbooks/ssh-check/ssh_check_basic.yaml \
  -i inventories/inventory.ini

# Variante con detalle de estados (puerto cerrado, auth fallida, etc.)
ansible-playbook playbooks/ssh-check/ssh_check_advanced.yaml \
  -i inventories/inventory.ini
```

**Output**:
- Lista de hosts accesibles
- Lista de hosts no accesibles
- Detalles de errores de conexión

---

## unityhub-install

| Playbook | Qué hace |
|---|---|
| `unityhub_install.yml` | Instala Unity Hub en LliureX 23 (repositorio con clave ASCII). |

### Uso detallado

**Propósito**: Instalar Unity Hub (plataforma de desarrollo de juegos)

**Ubicación**: `playbooks/unityhub-install/`

**Archivos**:
- `unityhub_install.yml` - Playbook principal
- `ansible.cfg` - Configuración del playbook

**Descripción**:
Instala Unity Hub en máquinas para desarrollo de aplicaciones Unity. Útil en:
- Laboratorios de programación
- Cursos de desarrollo de juegos
- Entornos educativos

**Uso**:
```bash
ansible-playbook playbooks/unityhub-install/unityhub_install.yml \
  -i inventories/inventory.ini \
  -l development_machines
```

**Requisitos**:
- Sistema operativo compatible
- Suficiente espacio en disco (Unity requiere varios GB)
- Acceso sudo

---

## veyon-install

| Playbook | Qué hace |
|---|---|
| `install_veyon_client_llx23.yml` | Instala y configura el cliente Veyon en LliureX 23. |
| `verify_veyon_client.yml` | Solo lectura: comprueba la instalación de Veyon. |
| `fix_veyon_session.yml` | Corrige el problema de sesión de Veyon en LliureX 23. |
| `config_systemd_restart_veyon.yml` | Añade un override de systemd para reiniciar Veyon con los cambios de sesión. |
| `unconfig_systemd_restart_veyon.yml` | Revierte el override de `config_systemd_restart_veyon.yml`. |

### Uso detallado

**Propósito**: Instalar Veyon (software de supervisión educativa)

**Ubicación**: `playbooks/veyon-install/`

**Archivos**:
- `install_veyon_client_llx23.yml` - Instalación del cliente en equipos LliureX 23
- `verify_veyon_client.yml` - Comprueba la instalación del cliente
- `config_systemd_restart_veyon.yml` / `unconfig_systemd_restart_veyon.yml` - Activa o desactiva el reinicio de Veyon con systemd
- `fix_veyon_session.yml` - Corrige la sesión de Veyon
- `veyon_config_verify.sh` - Script auxiliar de verificación
- `ansible.cfg` - Configuración del playbook

**Descripción**:
Instala Veyon, software de supervisión y control remoto diseñado para aulas educativas. Permite:
- Ver pantallas de alumnos
- Controlar máquinas remotamente
- Ejecutar lecciones guiadas

**Uso**:
```bash
ansible-playbook playbooks/veyon-install/install_veyon_client_llx23.yml \
  -i inventories/inventory.ini \
  -l lab_machines
```

**Componentes**:
- Veyon Server (en máquinas a supervisar)
- Veyon Master (en máquina del profesor)

**Requisitos**:
- Acceso sudo en todas las máquinas
- Conectividad de red entre máquinas

---

## wake-on-lan

| Playbook | Qué hace |
|---|---|
| `wake_on_lan_simple.yml` | Envía el paquete mágico (broadcast `255.255.255.255` por defecto, o `-e wol_broadcast=<IP>`). |
| `wake_on_lan.yml` | Igual, y después comprueba que los equipos han arrancado. |
| `verify_boot.yml` | Solo lectura: estado, servicios y carga de los equipos. |

Requiere la colección de `requirements.yml` (`community.general`) y WOL activo en BIOS.

### Uso detallado

**Propósito**: Encender máquinas remotas usando Wake-on-LAN (WOL)

**Ubicación**: `playbooks/wake-on-lan/`

**Archivos**:
- `wake_on_lan.yml` - Encendido con WOL y comprobación posterior
- `wake_on_lan_simple.yml` - Encendido con WOL sin comprobaciones
- `verify_boot.yml` - Comprueba que los equipos han arrancado (estado, servicios, carga)
- `requirements.yml` - Colecciones necesarias
- `LEEME.txt` - Instrucciones de uso

**Broadcast**: por defecto `255.255.255.255` (solo llega al mismo segmento). Para otra
subred, indicar `-e wol_broadcast=<IP_broadcast_de_la_subred>`.

**Uso**:
```bash
ansible-playbook playbooks/wake-on-lan/wake_on_lan_simple.yml \
  -i inventories/inventory.ini \
  -e "target_host=lab-pc-01" \
  -e wol_broadcast=<IP_broadcast>
```

**Variables**:
- `target_host`: Host a encender
- `mac_address`: Dirección MAC de la interfaz de red

**Requisitos**:
- Wake-on-LAN debe estar habilitado en BIOS
- Host debe estar en la misma subred
- Herramienta `wakeonlan` instalada

---

## Ficheros de apoyo

No son playbooks, pero los usan:

- `create-lliurex-user/group_vars.yml`: variables del usuario que crea `create_user_basic.yml`.
- `wake-on-lan/requirements.yml`: colecciones de Ansible necesarias.
- Los `LEEME.txt` de cada carpeta: instrucciones de uso.

---

## Lanzadores de playbooks

Los playbooks se lanzan con dos tipos de script que comparten la misma librería:

- **`playbooks/playbook_launcher_lib.sh`**: librería (no se ejecuta sola). Lee las
  opciones, genera un inventory **temporal en /tmp** a partir de un fichero de MACs y
  lanza el playbook con `scripts/run_playbook.sh`, que borra el inventory al terminar.
- **`playbooks/playbook_launcher.sh`**: lanzador genérico. Ejecuta **cualquier**
  playbook de `playbooks/`; el playbook se elige con `-p`.
- **Wrappers** (`do-*.sh`, `do_*.sh`, etc., en cada carpeta de playbook del repo de datos
  del centro): definen su playbook y sus valores y llaman a `launch_playbook "$@"`.
  Ver `README-PRIVADO.md` del repo de datos.

**Uso del lanzador genérico**:
```bash
sudo -E playbooks/playbook_launcher.sh -p restart/restart.yml -m <fichero_macs> -r <red>
sudo -E playbooks/playbook_launcher.sh -p ssh-check/ssh_check_basic.yaml -m <fichero_macs> -r <red> -l <equipo>
```

**Opciones**:
- `-p, --playbook RUTA`: playbook dentro de `playbooks/` (solo en el lanzador genérico; obligatorio).
- `-m, --macs FICHERO`: fichero de MACs de `macs/` de `ANSIBLE_CENTER_PATH` (obligatorio).
- `-r, --red RED`: nombre de `inventories/available_networks.json` o CIDR (obligatorio).
  Se usa para escanear la red y resolver las IP por MAC.
- `-l, --limit EQUIPOS`: limita la ejecución a esos equipos (opcional, por defecto todos).
- `--sin-escaneo`: no escanea la red; el inventory solo tiene MAC y hostname. No necesita sudo.
- `-B, --broadcast IP`: solo en wrappers de Wake-on-LAN; si no se indica, se calcula de `-r`.
- `-h, --help`: muestra las opciones, los valores por defecto del lanzador y los
  ficheros de MACs y redes disponibles.
- `-- ARGS`: todo lo que sigue se pasa tal cual a `ansible-playbook`.

**Comportamiento**:
- Si falta `-m` o `-r`, o la red no existe en `available_networks.json`, el lanzador
  muestra las opciones válidas y termina sin ejecutar nada.
- Con escaneo, usa `sudo -E` (nmap). Hay que tener `ANSIBLE_CENTER_PATH` definido.
- Si `ANSIBLE_REMOTE_USER` no está definido, no se pasa `-u` a ansible.

**Variables que definen los wrappers** (antes de `launch_playbook "$@"`):
- `LZ_TITULO`, `LZ_PLAYBOOK`: título y playbook (ruta dentro de `playbooks/`).
- `LZ_LIMIT`: límite por defecto (vacío = todos los equipos).
- `LZ_ARGS`: argumentos por defecto de `ansible-playbook`.
- `LZ_SIN_ESCANEO=1`, `LZ_WOL=1`, `LZ_GENERICO=1`: modos especiales (ver arriba).

---

---

## Matriz de compatibilidad

| Playbook | LliureX | Ubuntu | Debian | RHEL | Notas |
|----------|---------|--------|--------|------|-------|
| change-hostname | ✅ | ✅ | ✅ | ✅ | Universal |
| create-lliurex-user | ✅ | ✅ | ✅ | ✅ | Ajustable |
| exec-remote-script | ✅ | ✅ | ✅ | ✅ | Depende del script |
| klavaro-ktouch-install | ✅ | ✅ | ✅ | ⚠️ | Apt-based |
| pinta-install | ✅ | ✅ | ✅ | ⚠️ | Apt-based |
| poweroff | ✅ | ✅ | ✅ | ✅ | Universal |
| restart | ✅ | ✅ | ✅ | ✅ | Universal |
| ssh-check | ✅ | ✅ | ✅ | ✅ | Universal |
| unityhub-install | ⚠️ | ✅ | ⚠️ | ⚠️ | Arquitectura |
| veyon-install | ✅ | ✅ | ✅ | ⚠️ | Apt-based |
| wake-on-lan | ✅ | ✅ | ✅ | ✅ | Requiere WOL |

**Leyenda**: ✅ Soportado | ⚠️ Parcialmente soportado | ❌ No soportado

---
