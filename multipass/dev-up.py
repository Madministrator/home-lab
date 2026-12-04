"""
Sets up a multipass VM suitable for local development of the home lab
- If the prerequisites to setup the VM are not met, will log the missing prerequisite and exit.
- If multipass does not already have an instance named "home-lab-dev", creates it.
- Else, starts the VM instance "home-lab-dev"
- Sets up the development ansible inventory so that it can reach the VM (IPv4 assignment is subject to change)
"""

from pathlib import Path
import json
import subprocess
import sys
import yaml

# Constants for VM config
VM_NAME = "home-lab-dev"
VM_CPU_COUNT = "2"
VM_MEMORY = "4G"
VM_DISK = "16G"
# Path constants
REPO_ROOT = Path(__file__).parent.parent
SSH_KEY = Path.joinpath(Path.home(), ".ssh/home-lab-dev")
CLOUD_INIT = Path.joinpath(REPO_ROOT, "multipass/dev-cloud-init.yml")
ANSIBLE_DIR = Path.joinpath(REPO_ROOT, "ansible")
DEV_INVENTORY = Path.joinpath(REPO_ROOT, "ansible/inventories/development/hosts.yml")

# Check prerequisite CLI tools are installed
for prerequisite in ["multipass", "ansible"]:
    try:
        # Simple version check, ignore output (keep terminal clean)
        subprocess.run(
            [prerequisite, "--version"],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.STDOUT,
        )
    # on non-zero exit code raise CalledProcessError, FileNotFound also possible for commands not installed
    except (subprocess.CalledProcessError, FileNotFoundError):
        print("Missing prerequisite: ", prerequisite)
        sys.exit()

print("Prerequisite checks complete.")

# Check the SSH key exists as expected
if not SSH_KEY.exists():
    print("SSH key for dev VM not found, please see repo README for instructions.")
    sys.exit

# Get list of multipass instances
multipass_list = subprocess.run(
    ["multipass", "list", "--format", "json"], capture_output=True, text=True
)
instances = json.loads(multipass_list.stdout)

# Fetch the state of the first instance whose name matches VM_NAME
instance_itr = next(
    (
        instance["state"]
        for instance in instances["list"]
        if instance["name"] == VM_NAME
    ),
    None,
)
match instance_itr:
    case "Running":
        print(VM_NAME, "already running.")
    case "Stopped":
        subprocess.run(["multipass", "start", VM_NAME])
    case None:  # Case if instance is not found in the multipass list
        subprocess.run(
            [
                "multipass",
                "launch",
                "--name",
                VM_NAME,
                "--cpus",
                VM_CPU_COUNT,
                "--memory",
                VM_MEMORY,
                "--disk",
                VM_DISK,
                "--cloud-init",
                str(CLOUD_INIT),
            ]
        )
    case _:
        print(
            "Unrecognized state {} for {}, please repair the config or delete the VM with 'multipass delete {}' and rerun this script to recreate it.".format(
                instance_itr, VM_NAME, VM_NAME
            )
        )
        sys.exit()

# By this point, the VM is running, fetch its IP address
multipass_info = subprocess.run(
    ["multipass", "info", VM_NAME, "--format", "json"], capture_output=True, text=True
)
vm_info = json.loads(multipass_info.stdout)
vm_ip = next(
    # Fetch the first ipv4 address in the VM info
    (ip for ip in vm_info["info"][VM_NAME]["ipv4"] if ip and ip != "N/A"),
    None,
)

if vm_ip == None:
    print("No IPv4 address became available for {}.".format(VM_NAME))
    sys.exit()

# Ensure that the development inventory file has the correct IP
with open(DEV_INVENTORY, mode="r", encoding="UTF-8") as inventory_file:
    inventory = yaml.safe_load(inventory_file)

inventory["development"]["hosts"][VM_NAME]["ansible_host"] = vm_ip

with open(DEV_INVENTORY, mode="w", encoding="UTF-8") as inventory_file:
    yaml.safe_dump(inventory, inventory_file, sort_keys=False)

# Ping VM with ansible to check that it can run correctly.
print("Checking Ansible connectivity to {} at {}...".format(VM_NAME, vm_ip))

import subprocess

subprocess.run(
    [
        "ansible",
        "-i",
        str(DEV_INVENTORY),
        "development",
        "-m",
        "ping",
        "--private-key",
        str(SSH_KEY),
        "-e",
        f"ansible_host={vm_ip}",
    ],
    cwd=ANSIBLE_DIR,
)
