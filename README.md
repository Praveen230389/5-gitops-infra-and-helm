# 5-gitops-infra-and-helm

Central GitOps repository housing modular Terraform IaC (6 isolated state layers), reusable Helm chart, cluster security controllers, and ArgoCD ApplicationSets.

## Apply Order
1. `terraform/01-remote-state` -> S3 state bucket + DynamoDB lock table
2. `terraform/02-network-security` -> VPC, Subnets, KMS, Secrets Manager (`network/terraform.tfstate`)
3. `terraform/03-ecr-repos` -> 4 immutable KMS-encrypted ECR repos (`ecr/terraform.tfstate`)
4. `terraform/04-eks-cluster` -> EKS v1.31 + Karpenter SG tag (`eks/terraform.tfstate`)
5. `terraform/05-iam-irsa` -> IRSA roles + SQS Spot Interruption Queue (`iam/terraform.tfstate`)
6. `terraform/06-paid-aws-addons` -> Optional hourly resources: NAT GW, RDS, Redis, CloudWatch, GuardDuty (`paid-addons/terraform.tfstate`)
