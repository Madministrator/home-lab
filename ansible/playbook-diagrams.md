# Diagrams
These mermaid diagrams are functionally the design doc for the ansible playbooks. They are flowcharts indicating
what I want the playbooks to do, but don't prescribe a specific implementation.

# Dev VM Playbook Workflow

```mermaid
flowchart TD
    pingServer["Ping (Check Connectivity)"]
    subgraph install_phase[Install Tooling]
        InstallSamba[Install Samba]
        InstallCompose[Install Docker Compose]
        InstallCockpit[Install Cockpit]
    end

    subgraph configure_server_phase[Manage Server Configuration]
        AddUsers["Add non-admin user with limited permissions"]
        GeneralConfig["Update general configuration"]
    end

    subgraph config_tooling_phase[Configure Tooling]
        ConfigureSamba[Configure Samba]
    end

    subgraph compose_phase[Compose Applications]
        composeJellyfin[Stand up Jellyfin]
        composeNavidrome[Stand up Navidrome]
    end

pingServer --> install_phase
pingServer --> configure_server_phase
InstallCompose --> compose_phase
AddUsers --> ConfigureSamba
InstallSamba --> ConfigureSamba
```

# Roles details
Each step in the diagram will function as a separate ansible role.

## Install Samba
- Install [Samba](https://www.samba.org/samba/) on the Ubuntu server

## Install Docker Compose
- [Install Docker Compose on the machine so we can stand up other applications](https://docs.docker.com/compose/)

## Install Cockpit
- [Cockpit install instructions for Ubuntu Server](https://cockpit-project.org/running.html#ubuntu).
- [Additional Cockpit applications/expanded functionality][https://cockpit-project.org/applications.html].
  - There's an application for docker compose specifically worth watching.

## Add non-admin user with limited permissions
I'd like other members of my household to be able to share files in the NAS _without_ having permissions
to modify the server config or otherwise mess with the rest of the server. To do that, I want to create
a non-admin user which has only the required permissions.

## Configure Samba
Once Samba is installed, I want to configure it to my preferences.

## Stand up Jellyfin
Run the application using docker compose and configure the application once it's running.

## Stand up Navidrome
Run the application using docker compose and configure the application once it's running.
