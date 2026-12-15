# AGENTS.md - Playbooks Disponibles

Documentación detallada de todos los playbooks Ansible disponibles en este proyecto. Cada "agente" es un playbook especializado para una tarea específica de administración de sistemas.

## 📑 Playbooks

El catálogo de playbooks y el uso detallado de cada grupo (ubicación, archivos,
variables, requisitos y ejemplos) están en [`PLAYBOOKS.md`](PLAYBOOKS.md).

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

