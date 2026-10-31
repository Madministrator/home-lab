# Development tofu/helm config
# Requires the tofu config in the parent directory to be applied first and
# a script run to fetch the kube config so the helm provider can run against
# the VM's K3s cluster.
#
# Uses Helm to configure resources in the K3s cluster, deploying applications
# as I desire.

terraform {
  required_providers {
    helm = {
      source  = "opentofu/helm"
      version = "3.3.0"
    }
    kubernetes = {
      source = "opentofu/kubernetes"
    }
  }
}

locals {
  kubeconfig_path        = abspath("${path.module}/../output/k3s.yaml")
  repository_config_path = abspath("${path.module}/helm_repository_config.yaml")
}

provider "helm" {
  kubernetes = {
    # Helm needs the k3s credentials from the file the parent fetched
    config_path = local.kubeconfig_path
  }
  repository_config_path = local.repository_config_path
}

provider "kubernetes" {
  config_path = local.kubeconfig_path
}

# Check kube config file exists before attempting to use it for helm
resource "terraform_data" "kubeconfig_precondition" {
  input = local.kubeconfig_path

  lifecycle {
    precondition {
      condition     = fileexists(local.kubeconfig_path)
      error_message = "K3s kubeconfig not found at ${local.kubeconfig_path}. Apply the parent development configuration before planning Helm resources."
    }
  }
}

# Add Headlamp so I have a Kubernetes Web UI
## The ingress should make the application reachable at http://<VM IP address>/headlamp/ (the trailing slash is essential)
resource "helm_release" "k3s-headlamp" {
  name      = "k3s-headlamp"
  namespace = "kube-system"
  chart     = "headlamp/headlamp"

  create_namespace = false
  wait             = true
  atomic           = true

  values = [yamlencode({
    config = {
      baseURL = "/headlamp"
    }
    ingress = {
      enabled          = true
      ingressClassName = "traefik"
      hosts = [{
        host = ""
        paths = [{
          path = "/headlamp"
          type = "Prefix"
        }]
      }]
    }
  })]
}

# Create a service account for headlamp access to K3s resources (enables logging in with headlamp)
## After the binding applies, get headlamp token with `multipass k3s-kubectl -- create token headlamp-login -n kube-system`
resource "kubernetes_service_account_v1" "headlamp_login" {
  metadata {
    name      = "headlamp-login"
    namespace = "kube-system"
  }
}

resource "kubernetes_cluster_role_binding_v1" "headlamp_login_binding" {
  metadata {
    name = "headlamp-login-admin"
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.headlamp_login.metadata[0].name
    namespace = kubernetes_service_account_v1.headlamp_login.metadata[0].namespace
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }
}

# Use a helm chart to deploy a kube-prometheus-grafana stack to its own dedicated namespace.
# Prometheus and Grafana are exposed at /prometheus/ and /grafana/ respectively.
resource "helm_release" "monitoring-stack" {
  name      = "kube-prometheus-grafana"
  namespace = "monitoring"
  chart     = "prometheus-community/kube-prometheus-stack"
  version   = "92.13.1"

  create_namespace = true
  wait             = true

  values = [yamlencode({
    alertmanager = {
      enabled = false
    }
    kubeControllerManager = {
      jobNameOverride = "k3s-server"
    }
    kubeScheduler = {
      jobNameOverride = "k3s-server"
    }
    kubeProxy = {
      jobNameOverride = "k3s-server"
    }
    kubeEtcd = {
      enabled = false
    }
    prometheus = {
      ingress = {
        enabled          = true
        ingressClassName = "traefik"
        paths            = ["/prometheus"]
        pathType         = "Prefix"
      }
      prometheusSpec = {
        externalUrl   = "/prometheus"
        routePrefix   = "/prometheus"
        retention     = "1d"
        retentionSize = "512MiB"
        storageSpec = {
          volumeClaimTemplate = {
            spec = {
              storageClassName = "local-path"
              accessModes      = ["ReadWriteOnce"]
              resources = {
                requests = {
                  storage = "1Gi"
                }
              }
            }
          }
        }
      }
    }
    grafana = {
      "grafana.ini" = {
        server = {
          root_url            = "%(protocol)s://%(domain)s/grafana/"
          serve_from_sub_path = true
        }
      }
      ingress = {
        enabled          = true
        ingressClassName = "traefik"
        hosts            = [""]
        path             = "/grafana"
        pathType         = "Prefix"
      }
    }
  })]
}

# Create a Jellyfin server
resource "kubernetes_config_map_v1" "jellyfin_network_seed" {
  metadata {
    name      = "jellyfin-network-seed"
    namespace = "default"
  }

  data = {
    "network.xml" = file("${path.module}/config-files/jellyfin-network.xml")
  }
}

resource "helm_release" "jellyfin" {
  name      = "jellyfin"
  namespace = "default"
  chart     = "jellyfin/jellyfin"

  create_namespace = false
  wait             = true
  atomic           = true

  values = [yamlencode({
    persistence = {
      config = {
        size = "3Gi"
      }
      media = {
        size = "5Gi"
      }
    }
    extraInitContainers = [{
      name    = "seed-network-config"
      image   = "busybox:1.36.1" # https://hub.docker.com/_/busybox
      command = ["/bin/sh", "-ec"]
      args = [
        "mkdir -p /config/config; if [ ! -e /config/config/network.xml ]; then cp /seed/network.xml /config/config/network.xml; fi"
      ]
      volumeMounts = [
        {
          name      = "config"
          mountPath = "/config"
        },
        {
          name      = "network-seed"
          mountPath = "/seed"
          readOnly  = true
        }
      ]
    }]
    volumes = [{
      name = "network-seed"
      configMap = {
        name = kubernetes_config_map_v1.jellyfin_network_seed.metadata[0].name
      }
    }]
    ingress = {
      enabled   = true
      className = "traefik"
      hosts = [{
        host = ""
        paths = [{
          path     = "/jellyfin"
          pathType = "Prefix"
        }]
      }]
    }
  })]
}
