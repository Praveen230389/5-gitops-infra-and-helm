variable "kms_key_arn" {
  type = string
}

variable "repo_names" {
  type = list(string)
  default = [
    "ecommerce-frontend",
    "ecommerce-product-catalog",
    "ecommerce-cart-service",
    "ecommerce-order-payment",
  ]
}
