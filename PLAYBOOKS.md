# PLAYBOOKS.md - Catálogo de playbooks

Catálogo de todos los playbooks de `playbooks/`, agrupados por carpeta. Para el
procedimiento de cada grupo (variables, requisitos, ejemplos), ver `AGENTS.md`.

Todos los comandos de ejemplo usan `-i inventories/inventory.ini`. Con los lanzadores
(`playbooks/playbook_launcher.sh`) no hace falta inventario: se genera desde un fichero de MACs.

## 📑 Índice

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
11. [Ficheros de apoyo](#ficheros-de-apoyo)

---

## change-hostname

| Playbook | Qué hace |
|---|---|
| `change_host_name.yml` | Cambia el nombre de host (`host_name`) con el módulo `hostname` y actualiza `/etc/hosts` (línea `127.0.1.1`). |

---

## create-lliurex-user

| Playbook | Qué hace |
|---|---|
| `create_user_basic.yml` | Crea un usuario con contraseña y, opcionalmente, sudo. Valida que se pasa la contraseña. |
| `create_user_like_lliurex.yml` | Crea un usuario con los mismos grupos secundarios que `lliurex` en cada equipo (los lee de cada máquina). No cambia la contraseña de un usuario existente. |

---

## klavaro-ktouch-install

| Playbook | Qué hace |
|---|---|
| `playbook_klavaro_ktouch_install.yml` | Instala Klavaro y KTouch en LliureX 23 (Ubuntu 22.04). Solo avisa si el sistema no es LliureX 23. |

---

## pinta-install

| Playbook | Qué hace |
|---|---|
| `instalar_pinta_basic.yml` | Instala Pinta en todos los equipos (copia y ejecuta `pinta-latest-install.sh`). |
| `instalar_pinta_advanced.yml` | Igual, pero salta los equipos que ya tienen Pinta instalado. |

Script auxiliar: `pinta-latest-install.sh`.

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

---

## restart

| Playbook | Qué hace |
|---|---|
| `restart.yml` | Reinicio por tandas del 25 %, espera a que cada equipo vuelva y comprueba SSH. |
| `restart_fast.yml` | Lanza el reinicio en segundo plano y no espera a que el equipo vuelva. Comprobar después con `wake-on-lan/verify_boot.yml`. |

---

## ssh-check

| Playbook | Qué hace |
|---|---|
| `ssh_check_basic.yaml` | Comprueba si cada equipo responde por SSH (sí/no). |
| `ssh_check_advanced.yaml` | Distingue encendido/apagado, puerto cerrado y error de autenticación. |

---

## unityhub-install

| Playbook | Qué hace |
|---|---|
| `unityhub_install.yml` | Instala Unity Hub en LliureX 23 (repositorio con clave ASCII). |

---

## veyon-install

| Playbook | Qué hace |
|---|---|
| `install_veyon_client_llx23.yml` | Instala y configura el cliente Veyon en LliureX 23. |
| `verify_veyon_client.yml` | Solo lectura: comprueba la instalación de Veyon. |
| `fix_veyon_session.yml` | Corrige el problema de sesión de Veyon en LliureX 23. |
| `config_systemd_restart_veyon.yml` | Añade un override de systemd para reiniciar Veyon con los cambios de sesión. |
| `unconfig_systemd_restart_veyon.yml` | Revierte el override de `config_systemd_restart_veyon.yml`. |

---

## wake-on-lan

| Playbook | Qué hace |
|---|---|
| `wake_on_lan_simple.yml` | Envía el paquete mágico (broadcast `255.255.255.255` por defecto, o `-e wol_broadcast=<IP>`). |
| `wake_on_lan.yml` | Igual, y después comprueba que los equipos han arrancado. |
| `verify_boot.yml` | Solo lectura: estado, servicios y carga de los equipos. |

Requiere la colección de `requirements.yml` (`community.general`) y WOL activo en BIOS.

---

## Ficheros de apoyo

No son playbooks, pero los usan:

- `create-lliurex-user/group_vars.yml`: variables del usuario que crea `create_user_basic.yml`.
- `wake-on-lan/requirements.yml`: colecciones de Ansible necesarias.
- Los `LEEME.txt` de cada carpeta: instrucciones de uso.
