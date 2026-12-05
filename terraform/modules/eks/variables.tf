variable "cluster_name" {
  type = string
}

variable "eks_version" {
  type    = string
  default = "1.31"
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "private_nodes_sg_id" {
  type = string
}

variable "kms_key_arn" {
  type = string
}

variable "base_node_instance_type" {
  type    = string
  default = "t3.medium"
}
