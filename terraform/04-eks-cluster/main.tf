terraform {
  required_version = ">= 1.6.0"

  backend "s3" {
    bucket         = "praveen-ecommerce-tfstate-mumbai-01"
    key            = "eks/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "ecommerce-devsecops-tflock"
    encrypt        = true
  }

  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.70" }
    tls = { source = "hashicorp/tls", version = "~> 4.0" }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "cluster_name" {
  type    = string
  default = "ecommerce-prod-eks"
}

variable "eks_version" {
  type    = string
  default = "1.31"
}

variable "base_node_instance_type" {
  type    = string
  default = "t3.medium"
}

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "praveen-ecommerce-tfstate-mumbai-01"
    key    = "network/terraform.tfstate"
    region = "ap-south-1"
  }
}

module "eks" {
  source                  = "../modules/eks"
  cluster_name            = var.cluster_name
  eks_version             = var.eks_version
  base_node_instance_type = var.base_node_instance_type
  vpc_id                  = data.terraform_remote_state.network.outputs.vpc_id
  private_subnet_ids      = data.terraform_remote_state.network.outputs.private_subnet_ids
  private_nodes_sg_id     = data.terraform_remote_state.network.outputs.private_nodes_sg_id
  kms_key_arn             = data.terraform_remote_state.network.outputs.kms_key_arn
}

output "cluster_name" { value = module.eks.cluster_name }
output "cluster_endpoint" { value = module.eks.cluster_endpoint }
output "cluster_security_group_id" { value = module.eks.cluster_security_group_id }
output "oidc_provider_arn" { value = module.eks.oidc_provider_arn }
output "oidc_provider_url" { value = module.eks.oidc_provider_url }

resource "null_resource" "ec2_spot_slr" {
  provisioner "local-exec" {
    command = "aws iam create-service-linked-role --aws-service-name https://amazonaws.com 2>/dev/null || true"
  }
}
