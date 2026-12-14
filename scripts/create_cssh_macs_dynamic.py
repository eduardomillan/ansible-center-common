#!/usr/bin/env python3
"""
Script para convertir archivo de MACs a formato CSSH
Uso: python create_cssh_macs_dynamic.py archivo_macs.txt [nombre_grupo]
"""

import os
import sys
import re
import tempfile

def macs_to_cssh(macs_file, group_name="grupo"):
    """
    Convierte archivo de MACs a formato CSSH
    
    Args:
        macs_file (str): Ruta al archivo de MACs
        group_name (str): Nombre base para los grupos CSSH
    
    Returns:
        str: Contenido del archivo CSSH generado
    """
    try:
        with open(macs_file, 'r') as f:
            lines = f.readlines()
    except FileNotFoundError:
        print(f"Error: No se pudo encontrar el archivo {macs_file}")
        return None
    except Exception as e:
        print(f"Error al leer el archivo: {e}")
        return None
    
    # Procesar las líneas
    hosts = []
    for line in lines:
        line = line.strip()
        if not line or line.startswith('#') or 'DOWN' in line:
            continue

        if ',' in line:
            # Formato MAC,HOSTNAME (sin IP; ver AGENTS.md, seccion "Generacion
            # de macs_inventari.txt"). ClusterSSH necesita una IP para
            # conectar, que este formato no trae: se omite con aviso en vez
            # de intentar construir un host sin direccion.
            print(f"Aviso: '{line}' usa formato MAC,nombre sin IP; ClusterSSH necesita una IP "
                  f"para conectar. Genera antes un inventory con createinv_macs_v4.py. Línea omitida.")
            continue

        # Extraer MAC, IP y nombre
        parts = line.split()
        if len(parts) >= 3:
            mac = parts[0]
            ip = parts[1]
            name = parts[2]

            # Limpiar el nombre (remover caracteres no válidos)
            clean_name = re.sub(r'[^a-zA-Z0-9_-]', '', name)
            if clean_name:
                hosts.append((clean_name, ip))
    
    if not hosts:
        print("No se encontraron hosts válidos en el archivo")
        return None
    
    # Generar contenido CSSH
    cssh_content = "# Archivo CSSH generado automáticamente desde MACs\n"
    cssh_content += f"# Ejemplo de uso: cssh -c archivo_cssh.txt {group_name} -l usuario\n\n"
    
    # Agrupar por prefijo de IP (primeros tres octetos)
    ip_groups = {}
    for name, ip in hosts:
        ip_parts = ip.split('.')
        prefix = '.'.join(ip_parts[:3])
        if prefix not in ip_groups:
            ip_groups[prefix] = []
        ip_groups[prefix].append((name, ip))
    
    # Generar grupos CSSH
    for prefix, host_list in ip_groups.items():
        # Usar el nombre del grupo proporcionado o generar uno automático
        if len(ip_groups) == 1:
            # Si solo hay un grupo, usar el nombre proporcionado
            current_group_name = group_name
        else:
            # Si hay múltiples grupos, añadir sufijo con el prefijo IP
            current_group_name = f"{group_name}_{prefix.replace('.', '_')}"
        
        ips = [ip for _, ip in host_list]
        host_names = [name for name, _ in host_list]
        
        cssh_content += f"# {current_group_name}: {', '.join(host_names)}\n"
        
        # Extraer los últimos octetos
        last_octets = [int(ip.split('.')[-1]) for ip in ips]
        last_octets.sort()
        
        # Formato CSSH correcto: grupo prefijo.{octeto1,octeto2,...}
        if len(last_octets) > 1:
            # Múltiples hosts - usar formato con llaves
            octets_str = ','.join(map(str, last_octets))
            cssh_content += f"{current_group_name} {prefix}.{{{octets_str}}}\n"
        else:
            # Solo un host
            cssh_content += f"{current_group_name} {prefix}.{last_octets[0]}\n"
        
        cssh_content += "\n"
    
    return cssh_content

def _determinar_directorio_salida():
    """Directorio TEMPORAL donde guardar el fichero ClusterSSH (en /tmp).

    Igual que createinv_macs_v4.py: usa $ANSIBLE_CENTER_TMPDIR si apunta a un
    directorio existente; si no, crea uno nuevo y privado (modo 700) bajo el
    directorio temporal del sistema. Bajo sudo, lo pasa al usuario que invocó
    sudo para que pueda leerlo y borrarlo.
    """
    dir_env = os.environ.get('ANSIBLE_CENTER_TMPDIR')
    if dir_env and os.path.isdir(dir_env):
        return dir_env
    directorio = tempfile.mkdtemp(prefix='ansible-center-', dir=tempfile.gettempdir())
    sudo_uid, sudo_gid = os.environ.get('SUDO_UID'), os.environ.get('SUDO_GID')
    if sudo_uid and sudo_gid:
        try:
            os.chown(directorio, int(sudo_uid), int(sudo_gid))
        except (OSError, ValueError):
            pass
    return directorio

def main():
    if len(sys.argv) < 2:
        print("Uso: python create_cssh_macs_dynamic.py archivo_macs.txt [nombre_grupo]")
        print("Ejemplo: python create_cssh_macs_dynamic.py macs_1fpb_alu.txt")
        print("Ejemplo: python create_cssh_macs_dynamic.py macs_1fpb_alu.txt biblioteca")
        sys.exit(1)
    
    macs_file = sys.argv[1]
    group_name = sys.argv[2] if len(sys.argv) >= 3 else "grupo"
    
    # Validar nombre del grupo (solo letras, números y guiones)
    if not re.match(r'^[a-zA-Z0-9_-]+$', group_name):
        print("Error: El nombre del grupo solo puede contener letras, números, guiones y guiones bajos")
        sys.exit(1)
    
    cssh_content = macs_to_cssh(macs_file, group_name)
    
    if cssh_content:
        # Salida TEMPORAL en /tmp (nunca en el repo). Solo el nombre base del
        # fichero de MACs, para no depender del directorio de macs_file.
        base_name = os.path.basename(macs_file).replace('.txt', '')
        output_file = os.path.join(_determinar_directorio_salida(),
                                   f"cssh_{base_name}_generated.txt")
        
        # Guardar archivo
        try:
            with open(output_file, 'w') as f:
                f.write(cssh_content)
            print(f"Archivo CSSH generado: {output_file}")
            
            # Mostrar contenido en pantalla
            print("\nContenido del archivo generado:")
            print("=" * 50)
            print(cssh_content)
            
        except Exception as e:
            print(f"Error al guardar el archivo: {e}")
    else:
        sys.exit(1)

if __name__ == "__main__":
    main()