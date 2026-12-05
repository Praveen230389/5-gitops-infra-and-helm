output "vpc_id" {
  value = aws_vpc.main.id
}

output "vpc_cidr" {
  value = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  value = [aws_subnet.public_1.id, aws_subnet.public_2.id]
}

output "private_subnet_ids" {
  value = [aws_subnet.private_1.id, aws_subnet.private_2.id]
}

output "private_route_table_id" {
  value = aws_route_table.private.id
}

output "private_nodes_sg_id" {
  value = aws_security_group.private_nodes.id
}

output "kms_key_arn" {
  value = aws_kms_key.ecommerce.arn
}

output "db_secret_arn" {
  value = aws_secretsmanager_secret.db_credentials.arn
}
