# Simulación sin cambios reales
#ansible-playbook -i inventory_1fpb_alu.ini simulate_alias_mgmt.yml --check --diff

# Con aula específica
#ansible-playbook -i inventory_1fpb_alu.ini simulate_alias_mgmt.yml -e "id_aula=1" --check --diff

# Con output más detallado
#ansible-playbook -i inventory_1fpb_alu.ini simulate_alias_mgmt.yml -e "id_aula=1" --check -v

ansible-playbook -i inventory_lab-pc.ini simulate_alias_mgmt_simple.yml --check --diff -b -k --ask-become-pass --limit="lab-pc88,lab-pc89,lab-pc90,lab-pc91,lab-pc92" -e "id_aula=80"
