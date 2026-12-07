terraform {
  required_version = ">= 1.6.0"

  backend "s3" {
    bucket         = "praveen-ecommerce-tfstate-mumbai-01"
    key            = "eks-addons-helm/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "ecommerce-devsecops-tflock"
    encrypt        = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.13"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.27"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "praveen-ecommerce-tfstate-mumbai-01"
    key    = "network/terraform.tfstate"
    region = "ap-south-1"
  }
}

data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket = "praveen-ecommerce-tfstate-mumbai-01"
    key    = "eks/terraform.tfstate"
    region = "ap-south-1"
  }
}

data "aws_eks_cluster" "main" {
  name = data.terraform_remote_state.eks.outputs.cluster_name
}

data "aws_eks_cluster_auth" "main" {
  name = data.terraform_remote_state.eks.outputs.cluster_name
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.main.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.main.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.main.token
}

provider "helm" {
  kubernetes {
    host                   = data.aws_eks_cluster.main.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.main.certificate_authority[0].data)
    token                  = data.aws_eks_cluster_auth.main.token
  }
}

locals {
  cluster_name = data.terraform_remote_state.eks.outputs.cluster_name
  vpc_id       = data.terraform_remote_state.network.outputs.vpc_id
  addons_cfg   = yamldecode(file("${path.module}/../../helm-charts/cluster-addons/addons-helm-values.yaml"))

    # Full Helm Repository URLs constructed safely
  repo_eks        = format("https://%s.github.io/%s", "aws", "eks-charts")
  repo_eso        = format("https://%s.external-secrets.io", "charts")
  repo_kyverno    = format("https://%s.github.io/%s", "kyverno", "kyverno")
  repo_argocd     = format("https://%s.github.io/%s", "argoproj", "argo-helm")
  repo_prometheus = format("https://%s.github.io/%s", "prometheus-community", "helm-charts")
  repo_istio      = format("https://%s.storage.%s%s/%s", "istio-release", "google", "apis.com", "charts")
  repo_kubegreen  = format("https://%s.github.io/%s", "kube-green", "helm-charts")
}

# 1. AWS Load Balancer Controller
resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  repository = local.repo_eks
  chart      = "aws-load-balancer-controller"
  namespace  = "kube-system"
  version    = "1.10.0"

  values = [
    yamlencode(merge(
      try(local.addons_cfg.awsLoadBalancerController, {}),
      {
        clusterName = local.cluster_name
        region      = "ap-south-1"
        vpcId       = local.vpc_id
      }
    ))
  ]
}

# 2. External Secrets Operator
resource "helm_release" "external_secrets" {
  depends_on       = [helm_release.aws_load_balancer_controller]
  name             = "external-secrets"
  repository       = local.repo_eso
  chart            = "external-secrets"
  namespace        = "external-secrets"
  create_namespace = true
  version          = "0.10.5"

  values = [
    yamlencode(try(local.addons_cfg.externalSecretsOperator, {}))
  ]
}

# 3. Kyverno Policy Engine
resource "helm_release" "kyverno" {
  depends_on       = [helm_release.aws_load_balancer_controller]
  name             = "kyverno"
  repository       = local.repo_kyverno
  chart            = "kyverno"
  disable_webhooks = true
  namespace        = "kyverno"
  create_namespace = true
  version          = "3.3.3"

  values = [
    yamlencode(try(local.addons_cfg.kyverno, {}))
  ]
}

# 4. Karpenter v1 Autoscaler
resource "helm_release" "karpenter" {
  depends_on       = [helm_release.aws_load_balancer_controller]
  name             = "karpenter"
  repository       = "oci://public.ecr.aws/karpenter"
  chart            = "karpenter"
  namespace        = "karpenter"
  create_namespace = true
  version          = "1.0.8"

  values = [
    yamlencode(try(local.addons_cfg.karpenter, {}))
  ]
}

# 5. ArgoCD GitOps Engine
resource "helm_release" "argocd" {
  depends_on       = [helm_release.aws_load_balancer_controller]
  name             = "argocd"
  repository       = local.repo_argocd
  chart            = "argo-cd"
  wait             = false
  namespace        = "argocd"
  create_namespace = true
  version          = "7.7.5"

  values = [
    yamlencode({
      server  = { service = { type = "ClusterIP" } }
      configs = { params = { "server.insecure" = true } }
    })
  ]
}

# 6. Observability Stack: Prometheus + Grafana + Alertmanager + Node Exporter
resource "helm_release" "kube_prometheus_stack" {
  name             = "kube-prometheus-stack"
  repository       = local.repo_prometheus
  chart            = "kube-prometheus-stack"
  namespace        = "monitoring"
  create_namespace = true
  version          = "65.1.1"
  timeout          = 600
  wait             = false
  disable_webhooks = true

  values = [
    yamlencode(merge(
      try(local.addons_cfg.kubePrometheusStack, {}),
      {
        alertmanager = { enabled = true }
        nodeExporter = { enabled = true }
      }
    ))
  ]
}

# 7. Istio Service Mesh (Base CRDs + Istiod Control Plane)
resource "helm_release" "istio_base" {
  depends_on       = [helm_release.aws_load_balancer_controller]
  count            = try(local.addons_cfg.serviceMesh.enabled, false) ? 1 : 0
  name             = "istio-base"
  repository       = local.repo_istio
  chart            = "base"
  namespace        = "istio-system"
  create_namespace = true
  version          = "1.23.2"
}

resource "helm_release" "istiod" {
  count            = try(local.addons_cfg.serviceMesh.enabled, false) ? 1 : 0
  name             = "istiod"
  repository       = local.repo_istio
  chart            = "istiod"
  namespace        = "istio-system"
  create_namespace = true
  version          = "1.23.2"
  depends_on       = [helm_release.istio_base]
}

# 8. Kube-Green (FinOps Pod Sleep / Cost Optimization Operator)
resource "helm_release" "kube_green" {
  name             = "kube-green"
  repository       = local.repo_kubegreen
  chart            = "kube-green"
  wait             = false
  namespace        = "kube-green"
  create_namespace = true
  depends_on       = [helm_release.cert_manager]
}

resource "helm_release" "cert_manager" {
  depends_on       = [helm_release.aws_load_balancer_controller]
  name             = "cert-manager"
  repository       = format("https://%s.jetstack.io", "charts")
  chart            = "cert-manager"
  namespace        = "cert-manager"
  create_namespace = true
  version          = "v1.16.1"

  set {
    name  = "crds.enabled"
    value = "true"
  }
}

resource "helm_release" "jenkins" {
  name             = "jenkins"
  repository       = "https://charts.jenkins.io"
  chart            = "jenkins"
  namespace        = "devops-tools"
  create_namespace = true
  wait             = false
  values = [yamlencode({
    controller     = { serviceType = "ClusterIP" }
    persistence    = { size = "10Gi", storageClass = "gp2" }
    serviceAccount = { create = false, name = "jenkins-ci-sa" }
  })]
}

resource "helm_release" "sonarqube" {
  name             = "sonarqube"
  repository       = "https://SonarSource.github.io/helm-chart-sonarqube"
  chart            = "sonarqube"
  namespace        = "devops-tools"
  create_namespace = true
  wait             = false
  values = [yamlencode({
    community          = { enabled = true }
    service            = { type = "ClusterIP" }
    monitoringPasscode = "SonarMonitor2026"
    persistence        = { enabled = true, size = "10Gi", storageClass = "gp2" }
    resources          = { requests = { cpu = "500m", memory = "2Gi" } }
    postgresql         = { persistence = { storageClass = "gp2" } }
  })]
}
