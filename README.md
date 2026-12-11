# My Home lab

I've previously used some simple GUI based software to setup a home server on an old laptop to host my digital media collection. However, all of it was managed in-app using pre-set controls in a very naive implementation. In the event of a catastrophic failure in which I need to replace home server hardware, I would have to start over from scratch. In my professional career as a Software Engineer working on cloud based server applications, I have developed skills working with terraform/openTofu, helm, and other infrastructure-as-code (IaC) solutions to manage both applications and Kubernetes clusters. While home lab server management does not have total overlap with cloud IaC, the IaC concepts still have a lot of overlap.

This project is the continued application and expansion of my professional skills as a software engineer to define a home server using IaC so that I can easily setup, teardown, monitor, and experiment with a home server without being concerned about losing settings. Additionally, defining IaC in this way will make it easier to recover my server should the old laptop server encounter physical device failure, or I simply upgrade to newer hardware.

# Design

There are two rules for this project:
1. Everything I use must be free and open source so that I am free to use my server however I want and nobody can withhold my server from me using a subscription tier.
2. This project is for my own self-improvement, I will not use AI to generate any code. Doing it myself is the best way for me to learn from this project.

# Infrastructure Technologies (and why)
- Docker compose to stand up application images
- Ansible to procedurally configure the server with infrastructure as code
- samba to setup the SMB share so the server acts like a proper NAS
- Beszel for server monitoring (hub and agent would have to run on server)

## Docker Compose
[Docker Compose](https://docs.docker.com/compose/) is a versatile tool for defining and running multi-container applications. It has everything I need for a single-server multi-container application configuration. It lets me define the applications I want using a YAML file, which is ideal for version control and IaC.

## Ansible
[Ansible](https://docs.ansible.com/) is an automation tool that like docker compose uses YAML "playbooks" to define procedures for configuring my home lab. Docker compose can define the applications I want to host on the server, but ansible is what will install docker on the server so that docker compose can run in the first place.

## Beszel
[Beszel](https://www.beszel.dev/guide/what-is-beszel) is a lightweight monitoring solution which allows me to monitor both the docker statistics as well as server hardware health.

## Multipass
[Multipass](https://canonical.com/multipass) is Canonical's lightweight VM manager for Linux, Windows, and macOS. It spins up Ubuntu instances in seconds, and I setup my home server with Ubuntu Server. So using multipass will allow me to test the server configuration on my local machine before pushing changes to my actual server. Multipass is only for local development, it won't be running on the server itself.

# Getting Started

## Repo structure
```
ansible/
├── ansible.cfg             # Project-wide defaults for Ansible commands.
├── inventories/
│   ├── development/
│   │   ├── hosts.yml       # Identifies the Multipass VM as the development target.
│   │   └── group_vars/
│   │       └── all.yml     # Defines settings for the VM host.
│   └── production/
│       ├── hosts.yml       # Identifies the home-lab server as the production target.
│       └── group_vars/
│           └── all.yml     # Defines settings for the home-lab host.
├── playbooks/
│   └── site.yml            # Runs each of the roles against the selected dev/prod environment
└── roles/
    ├── host_base/
    │   └── tasks/
    │       └── main.yml    # Configures basic operating-system settings and packages.
    ├── docker_engine/
    │   └── tasks/
    │       └── main.yml    # Installs and configures Docker on the target host.
    └── compose_stacks/
        └── tasks/
            └── main.yml    # Deploys or updates the Compose stacks on the target host.
multipass/
├── dev-cloud-init.yml      # Contains development VM first time setup config.
├── dev-up.py               # Creates or starts the VM and checks Ansible connectivity.
└── dev-down.py             # Stops the VM without deleting it.
stacks/
├── jellyfin/
│   ├── compose.yaml        # Defines the common Jellyfin services and configuration.
│   └── compose.dev.yaml    # Adds Jellyfin-specific settings needed only in development.
└── monitoring/
    └── compose.yaml        # Defines Beszel and its configuration
```

## Prerequisite tools
- Install [Ansible]((https://docs.ansible.com/projects/ansible/latest/installation_guide/intro_installation.html))
- Install [Multipass](https://canonical.com/multipass/install)
- Have Python 3.15.2 or later installed

I recommend setting up a Python virtual environment and installing the required python modules
```bash
pip install -r requirements.txt
```

## Local development
### Development VM setup
In order for Ansible to configure the VM, it needs to be able to SSH into the VM, which means the server needs to be started with an appropriate SSH key. For this development setup, we will create a dedicated SSH key just for this purpose and not reuse SSH keys.

1. Create the SSH key pair
```bash
ssh-keygen -t ed25519 -f ~/.ssh/home-lab-dev -C home-lab-dev
```

2. Copy the public key
```bash
cat ~/.ssh/home-lab-dev.pub | pbcopy
```

3. In `multipass/dev-cloud-init.yml` paste the key under the `ssh_authorized_keys` array.

4. Create or start the VM and check that Ansible can connect
```bash
python ./multipass/dev-up.py
```

5. Stop the VM when you are done. Its disk and configuration are preserved.
```bash
multipass stop home-lab-dev
```

Or, if you're aiming to test the entire dev playbook end-to-end:

```bash
multipass delete home-lab-dev && multipass purge
```

After the initial setup, only steps 4 & 5 need to be repeated to start and stop the dev VM.

### Running Molecule role tests
With the project's Python environment active and Docker running, run this from the repository root:
```bash
python ./scripts/run-molecule-tests.py
```
The runner discovers roles under `ansible/roles` that contain Molecule scenarios and runs all scenarios for each role in sequence.

### Using ansible-lint
To keep the ansible roles, tasks, and playbooks clean, use `ansible-lint` on the ansible folder.
```bash
ansible-lint ansible
```

### Running the Ansible playbooks
See the [playbook diagrams](./ansible/playbooks/playbook-diagrams.md) for a design doc explaining what the playbooks do.

#### First time setup
Run the following to ensure ansible has the required collections and roles to run the playbooks

```bash
ansible-galaxy role install -r requirements.yml
```

#### Development VM playbook
Run the following command to run the playbook against the home-lab-dev VM:
```bash
ansible-playbook -i ./ansible/hosts.yml ./ansible/dev-playbook.yml
```

## Deploying to an Ubuntu server
TODO: establish deployment guidelines. Will likely use an ansible command. 
