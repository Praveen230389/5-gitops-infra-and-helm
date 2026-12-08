terraform {
  required_version = ">= 1.6.0"

  backend "s3" {
    bucket         = "praveen-ecommerce-tfstate-mumbai-01"
    key            = "master-orchestrator/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "ecommerce-devsecops-tflock"
    encrypt        = true
  }
}

variable "tf_root" {
  type        = string
  description = "Path to the 7 modular Terraform layers"
  default     = ".."
}

# ==============================================================================
# PHASE 1: Free / Foundational Layers (01 -> 02 -> 03)
# Kept intact during overnight cost-saving destroy so ECR images & VPC survive
# ==============================================================================
resource "terraform_data" "layer_01_remote_state" {
  triggers_replace = [filesha256("${var.tf_root}/01-remote-state/main.tf")]

  provisioner "local-exec" {
    working_dir = "${var.tf_root}/01-remote-state"
    command     = "terraform init -reconfigure && terraform apply -auto-approve"
  }
}

resource "terraform_data" "layer_02_network_security" {
  depends_on       = [terraform_data.layer_01_remote_state]
  triggers_replace = [filesha256("${var.tf_root}/02-network-security/main.tf")]

  provisioner "local-exec" {
    working_dir = "${var.tf_root}/02-network-security"
    command     = "terraform init -reconfigure && terraform apply -auto-approve"
  }
}

resource "terraform_data" "layer_03_ecr_repos" {
  depends_on       = [terraform_data.layer_02_network_security]
  triggers_replace = [filesha256("${var.tf_root}/03-ecr-repos/main.tf")]

  provisioner "local-exec" {
    working_dir = "${var.tf_root}/03-ecr-repos"
    command     = "terraform init -reconfigure && terraform apply -auto-approve"
  }
}

# ==============================================================================
# PHASE 2: NAT Gateway & Paid AWS Addons (06) BEFORE EKS Nodes (04)
# Ensures Private Subnets have outbound internet before EKS worker nodes boot!
# ==============================================================================
resource "terraform_data" "layer_06_paid_addons" {
  depends_on       = [terraform_data.layer_03_ecr_repos]
  triggers_replace = [filesha256("${var.tf_root}/06-paid-aws-addons/main-paid.tf")]

  provisioner "local-exec" {
    working_dir = "${var.tf_root}/06-paid-aws-addons"
    command     = "terraform init -reconfigure && terraform apply -auto-approve"
  }

  provisioner "local-exec" {
    when        = destroy
    working_dir = "${self.input}/06-paid-aws-addons"
    command     = "terraform init -reconfigure && terraform destroy -auto-approve"
  }

  input = var.tf_root
}

# ==============================================================================
# PHASE 3: EKS Cluster (04) -> IAM/IRSA (05) -> Helm Controllers (07)
# ==============================================================================
resource "terraform_data" "layer_04_eks_cluster" {
  depends_on       = [terraform_data.layer_06_paid_addons]
  triggers_replace = [filesha256("${var.tf_root}/04-eks-cluster/main.tf")]

  provisioner "local-exec" {
    working_dir = "${var.tf_root}/04-eks-cluster"
    command     = "terraform init -reconfigure && terraform apply -auto-approve"
  }

  provisioner "local-exec" {
    when        = destroy
    working_dir = "${self.input}/04-eks-cluster"
    command     = "terraform init -reconfigure && terraform destroy -auto-approve"
  }

  input = var.tf_root
}

resource "terraform_data" "layer_05_iam_irsa" {
  depends_on       = [terraform_data.layer_04_eks_cluster]
  triggers_replace = [filesha256("${var.tf_root}/05-iam-irsa/main.tf")]

  provisioner "local-exec" {
    working_dir = "${var.tf_root}/05-iam-irsa"
    command     = "terraform init -reconfigure && terraform apply -auto-approve"
  }
}

resource "terraform_data" "layer_07_eks_addons_helm" {
  depends_on       = [terraform_data.layer_05_iam_irsa]
  triggers_replace = [filesha256("${var.tf_root}/07-eks-addons-helm/main.tf")]

  provisioner "local-exec" {
    working_dir = "${var.tf_root}/07-eks-addons-helm"
    command     = "terraform init -reconfigure && terraform apply -auto-approve"
  }

  provisioner "local-exec" {
    when        = destroy
    working_dir = "${self.input}/07-eks-addons-helm"
    command     = "kubectl delete nodepools --all --ignore-not-found=true && kubectl delete nodeclaims --all --ignore-not-found=true && sleep 15 && terraform init -reconfigure && terraform destroy -auto-approve"
  }

  input = var.tf_root
}

resource "null_resource" "layer_08_gitops_bootstrap" {
  depends_on = [terraform_data.layer_07_eks_addons_helm]

  provisioner "local-exec" {
    command = <<-EOT
      aws eks update-kubeconfig --region ap-south-1 --name ecommerce-prod-eks
      kubectl create namespace devops-tools 2>/dev/null || true
      kubectl create serviceaccount jenkins-ci-sa -n devops-tools 2>/dev/null || true
      kubectl annotate serviceaccount jenkins-ci-sa -n devops-tools "eks.https://amazonaws.com" --overwrite
      kubectl apply -f "${path.module}/../../helm-charts/cluster-addons/karpenter-nodepool.yaml"
      kubectl apply -f "${path.module}/../../argocd/argocd-applications.yaml"
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      aws eks update-kubeconfig --region ap-south-1 --name ecommerce-prod-eks 2>/dev/null || true
      kubectl delete ingress --all -n prod --ignore-not-found=true || true
      kubectl delete applicationset ecommerce-microservices -n argocd --ignore-not-found=true || true
      kubectl delete application cluster-addons-policies -n argocd --ignore-not-found=true || true
      kubectl delete nodepools --all --ignore-not-found=true || true
      kubectl delete nodeclaims --all --ignore-not-found=true || true
      kubectl delete ns dev devops-tools --ignore-not-found=true || true
      sleep 25
    EOT
  }
}
