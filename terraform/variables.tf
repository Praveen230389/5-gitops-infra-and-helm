# Shared Terraform variable defaults across all 6 state layers.
# Pass via: terraform apply -var-file=../variables.tf  (or copy into each layer as terraform.tfvars)

variable "aws_region" {
  description = "Primary AWS region"
  type        = string
  default     = "ap-south-1"
}

variable "cluster_name" {
  description = "EKS cluster name referenced by VPC, EKS, IAM-IRSA, and Karpenter"
  type        = string
  default     = "ecommerce-prod-eks"
}

variable "eks_version" {
  description = "Kubernetes control plane version"
  type        = string
  default     = "1.31"
}

variable "base_node_instance_type" {
  description = "Base system node group EC2 size"
  type        = string
  default     = "t3.medium"
}

variable "enable_rds" {
  description = "Toggle RDS PostgreSQL inside 06-paid-aws-addons"
  type        = bool
  default     = true
}

variable "enable_redis" {
  description = "Toggle ElastiCache Redis inside 06-paid-aws-addons"
  type        = bool
  default     = true
}

variable "enable_guardduty" {
  description = "Toggle AWS GuardDuty inside 06-paid-aws-addons"
  type        = bool
  default     = true
}
