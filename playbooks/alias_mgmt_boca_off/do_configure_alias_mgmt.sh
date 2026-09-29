#ansible-playbook -i inventory_1fpb_alu.ini configure_subnet_alias.yml -e "id_aula=5"

ansible-playbook -i inventory_lab-pc.ini configure_alias_mgmt.yml -b -k --ask-become-pass --limit="lab-pc88,lab-pc89,lab-pc90,lab-pc91,lab-pc92" -e "id_aula=80" -e "interface_target=wlan0"
