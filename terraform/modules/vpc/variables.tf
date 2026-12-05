variable "cluster_name" {
  type = string
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "az_1" {
  type    = string
  default = "ap-south-1a"
}

variable "az_2" {
  type    = string
  default = "ap-south-1b"
}
