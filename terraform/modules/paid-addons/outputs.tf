output "nat_gateway_id" {
  value = aws_nat_gateway.main.id
}

output "rds_endpoint" {
  value = var.enable_rds ? aws_db_instance.orders_db[0].endpoint : ""
}

output "redis_endpoint" {
  value = var.enable_redis ? aws_elasticache_cluster.cart_redis[0].cache_nodes[0].address : ""
}

output "cloudwatch_log_group_name" {
  value = aws_cloudwatch_log_group.eks_apps.name
}
