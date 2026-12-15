# AGENTS.md - Playbooks Disponibles

Documentación detallada de todos los playbooks Ansible disponibles en este proyecto. Cada "agente" es un playbook especializado para una tarea específica de administración de sistemas.

## 📑 Índice de Playbooks

1. [change-hostname](#change-hostname)
2. [create-lliurex-user](#create-lliurex-user)
3. [klavaro-ktouch-install](#klavaro-ktouch-install)
4. [pinta-install](#pinta-install)
5. [poweroff](#poweroff)
6. [restart](#restart)
7. [ssh-check](#ssh-check)
8. [unityhub-install](#unityhub-install)
9. [veyon-install](#veyon-install)
10. [wake-on-lan](#wake-on-lan)

Los playbooks que son específicos de un centro (red, alias, interfaces virtuales,
escaneo) no están aquí: viven en el repo privado de datos del centro.

---

## change-hostname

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

## klavaro-ktouch-install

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

## 🧭 Lanzadores de playbooks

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

## 🏷️ Generación de `macs_inventari.txt` (ficheros de MACs para el inventario)

**Propósito**: Documentar cómo se obtiene el fichero `macs/macs_inventari.txt`
(consumido por `scripts/` según `scripts/SCRIPTS_HOWTO.md` para generar inventarios,
convertir a ClusterSSH, verificar MAC/IP, etc.) a partir de una fuente de datos externa
(típicamente una hoja de cálculo de inventario del centro).

**Importante**: lo que sigue es el **procedimiento general**, no algo ligado a un
fichero concreto. La fuente puede ser cualquier hoja de cálculo (`.ods`, `.xlsx`, CSV...)
y la extracción puede hacerse con cualquier script; lo que debe mantenerse estable es el
**formato de salida** y las **reglas de generación de MAC/nombre** descritas abajo, para
que cualquier origen de datos produzca un `macs_inventari.txt` compatible con los
playbooks y scripts de este proyecto.

### Formato de salida

Fichero de texto plano, una máquina por línea, separado por comas:

```
MAC,nombre
```

- **MAC**: en mayúsculas y con los 6 bytes separados por `:` (`B4:2E:99:44:1C:9B`), o uno
  de los valores centinela `no-mac` / `wrong-mac` (ver reglas más abajo). Estos centinelas
  **no cuentan como MAC real** a efectos de unicidad.
- **nombre**: nombre de host. Debe ser único en todo el fichero.

### Reglas de generación (aplicables a cualquier fuente de datos)

1. **Qué se incluye**: toda fila que represente una máquina real inventariada (por
   ejemplo, que tenga número de serie), independientemente de si tiene MAC o nombre.
2. **MAC válida**: se normaliza extrayendo únicamente los caracteres hexadecimales del
   campo origen; si resultan exactamente 12 (6 bytes), se formatea como
   `XX:XX:XX:XX:XX:XX` en mayúsculas. Esto corrige automáticamente separadores
   inconsistentes o erróneos (p. ej. un `.` en vez de `:`).
3. **Sin MAC o MAC inválida/incompleta**: si el campo MAC está vacío, es un marcador
   (`-`) o no contiene 12 hexadecimales (MAC incompleta), se escribe el valor
   `no-mac`. Este valor puede repetirse en varias filas: no se considera una MAC
   duplicada.
4. **MAC en conflicto real** (la misma MAC aparece en dos filas que son máquinas físicas
   distintas, p. ej. número de serie distinto): es un error de la fuente, no un alias
   legítimo. La fila con los datos menos fiables (placeholders como `?` en
   ID/Nº de serie) se marca como `wrong-mac` en vez de con la MAC real, y la fila con
   datos completos conserva la MAC. `wrong-mac` tampoco cuenta como MAC duplicada y debe
   revisarse y corregirse en la fuente cuando sea posible.
5. **Sin nombre**: si la máquina no tiene nombre propio en la fuente (campo vacío o `-`),
   se usa `host-ID`, donde `ID` son los **tres últimos bytes de la MAC**, juntos y en
   mayúsculas (sin separador). Ejemplo: MAC `B4:2E:99:44:1C:9B` → `host-441C9B`.
6. **Nombres duplicados**: si varias filas comparten el mismo nombre base (de origen o
   generado por la regla anterior), se añade a **cada una** el sufijo `-ID`:
   - Si la fila tiene una MAC real, `ID` son los tres últimos bytes de la MAC (como en
     la regla 5).
   - Si la fila no tiene MAC (`no-mac`/`wrong-mac`), `ID` son los **4 últimos
     caracteres del número de serie**, en mayúsculas.
   - Si tampoco hay número de serie usable (p. ej. `?`), se usa un identificador de
     respaldo basado en la fila de origen (p. ej. `ROW<n>`) y debe tratarse como aviso de
     datos a corregir en la fuente.
7. **Invariante final**: no puede haber ningún nombre de host repetido, ni ninguna MAC
   real repetida, en todo el fichero. Los valores centinela `no-mac` y `wrong-mac` son la
   única excepción permitida a la unicidad de MAC.

**Ejemplo de referencia**: el inventario de noviembre de 2026 del IES Bocairent
(`Inventari TIC CENTRE NOV-26.ods`, hoja `ORDINADORS`) se procesó extrayendo el
`content.xml` del `.ods` (es un zip) y parseándolo con `xml.etree.ElementTree`, mapeando
las columnas `Nom` y `MAC` de la hoja a las reglas anteriores. Cualquier otro origen
(otra hoja, otro centro, otro formato) debe seguir produciendo un `macs_inventari.txt`
que cumpla las mismas reglas 1-7.

---

## ⚙️ Variable de entorno ANSIBLE_CENTER_PATH

Antes de ejecutar cualquier playbook, `ANSIBLE_CENTER_PATH` debe apuntar a
`../ansible-center-boca` (el repo privado de datos del centro, hermano de
este repo). Los scripts de `scripts/` (ver `scripts/SCRIPTS_HOWTO.md`) y
`scripts/run_playbook.sh` la usan para localizar `inventories/`,
`available_networks.json`, los ficheros de MACs y el `ansible.cfg` real del
centro.

**Comprobar antes de cada ejecución de playbooks**:
```bash
echo "ANSIBLE_CENTER_PATH: ${ANSIBLE_CENTER_PATH:-<no definida>}"
test -d "${ANSIBLE_CENTER_PATH:-}" && echo "✅ Ruta válida" || echo "❌ Ruta no encontrada o variable sin definir"
```

Si no está definida o apunta a una ruta inexistente, exportarla antes de
lanzar `ansible-playbook` o `run_playbook.sh`:
```bash
export ANSIBLE_CENTER_PATH="../ansible-center-boca"
```

---

## 🚀 Ejecución General

### Ejecutar todos los playbooks en orden

```bash
# Cada playbook se lanza por separado; ver la sección de cada uno arriba
ansible-playbook playbooks/restart/restart.yml -i inventories/inventory.ini
ansible-playbook playbooks/ssh-check/ssh_check_basic.yaml -i inventories/inventory.ini
```

### Ejecutar con verbosidad para debugging

```bash
# Verbosidad normal
ansible-playbook playbook.yml -i inventories/inventory.ini -v

# Verbosidad extendida
ansible-playbook playbook.yml -i inventories/inventory.ini -vv

# Verbosidad máxima
ansible-playbook playbook.yml -i inventories/inventory.ini -vvv
```

### Ejecución en paralelo

```bash
# Ejecutar en 5 máquinas simultáneamente (por defecto es 5)
ansible-playbook playbook.yml -i inventories/inventory.ini --forks 10
```

### Ejecución con límite de hosts

```bash
# Solo en host1 y host2
ansible-playbook playbook.yml -i inventories/inventory.ini --limit host1,host2

# Solo en grupo específico
ansible-playbook playbook.yml -i inventories/inventory.ini --limit lab_machines

# Excluir hosts
ansible-playbook playbook.yml -i inventories/inventory.ini --limit 'all:!host1'
```

---

## 📋 Matriz de Compatibilidad

| Playbook | LliureX | Ubuntu | Debian | RHEL | Notas |
|----------|---------|--------|--------|------|-------|
| change-hostname | ✅ | ✅ | ✅ | ✅ | Universal |
| create-lliurex-user | ✅ | ✅ | ✅ | ✅ | Ajustable |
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

## 🔍 Troubleshooting de Playbooks

### El playbook no ejecuta

1. Verificar conectividad: `ansible all -i inventories/inventory.ini -m ping`
2. Verificar permisos sudo: `ansible all -i inventories/inventory.ini -m command -a "sudo whoami"`
3. Revisar logs: `ansible-playbook playbook.yml -i inventories/inventory.ini -vvv`

### Errores de permisos

```bash
# Ejecutar con usuario específico
ansible-playbook playbook.yml -i inventories/inventory.ini -u ubuntu

# Especificar clave SSH
ansible-playbook playbook.yml -i inventories/inventory.ini --private-key=~/.ssh/id_rsa
```

### Timeout en conexiones

Aumentar timeout en `ansible.cfg`:
```ini
[ssh_connection]
timeout = 60
```

---

## 📚 Referencias

- Consultar archivos dentro de cada carpeta de playbook para detalles específicos
- Ver `README.md` para información general del proyecto
- Revisar `STRUCTURE.txt` para estructura recomendada de proyectos Ansible
- Ver `scripts/SCRIPTS_HOWTO.md` para la documentación de los scripts auxiliares (generación de inventarios, conversión a ClusterSSH, verificación MAC/IP, etc.) usados para alimentar los inventarios que consumen estos playbooks

