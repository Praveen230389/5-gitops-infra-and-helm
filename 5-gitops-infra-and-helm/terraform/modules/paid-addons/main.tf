# Paid Add-ons Module (Layer 06):
# Houses ALL optional hourly-billed AWS resources (NAT Gateway, RDS PostgreSQL,
# ElastiCache Redis, CloudWatch Logs, GuardDuty) so engineers can run
# `terraform destroy` on layer 06 alone overnight to eliminate idle hourly spend.

# 1. Hourly NAT Gateway attached to Private Route Table from Layer 02
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${var.cluster_name}-paid-nat-eip" }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = var.public_subnet_id
  tags          = { Name = "${var.cluster_name}-paid-nat-gw" }
}

resource "aws_route" "private_nat" {
  route_table_id         = var.private_route_table_id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

# 2. Optional RDS PostgreSQL (db.t4g.micro) for 4-order-payment-service
resource "aws_security_group" "data_tier" {
  name        = "${var.cluster_name}-paid-data-sg"
  description = "Restricts RDS and Redis access strictly to VPC CIDR"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  ingress {
    from_port   = 6379
    to_port     = 6379
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }
}

resource "aws_db_subnet_group" "rds" {
  count      = var.enable_rds ? 1 : 0
  name       = "${var.cluster_name}-rds-subnets"
  subnet_ids = var.private_subnet_ids
}

resource "random_password" "rds_master" {
  count   = var.enable_rds ? 1 : 0
  length  = 20
  special = false
}

resource "aws_db_instance" "orders_db" {
  count                   = var.enable_rds ? 1 : 0
  identifier              = "${var.cluster_name}-orders-db"
  engine                  = "postgres"
  engine_version          = "16.3"
  instance_class          = "db.t4g.micro"
  allocated_storage       = 20
  storage_encrypted       = true
  kms_key_id              = var.kms_key_arn
  db_name                 = "ecommerce_orders"
  username                = "ecommerce_app"
  password                = random_password.rds_master[0].result
  db_subnet_group_name    = aws_db_subnet_group.rds[0].name
  vpc_security_group_ids  = [aws_security_group.data_tier.id]
  publicly_accessible     = false
  skip_final_snapshot     = true
  backup_retention_period = 0
}

# 3. Optional ElastiCache Redis (cache.t4g.micro) for 3-cart-service
resource "aws_elasticache_subnet_group" "redis" {
  count      = var.enable_redis ? 1 : 0
  name       = "${var.cluster_name}-redis-subnets"
  subnet_ids = var.private_subnet_ids
}

resource "aws_elasticache_cluster" "cart_redis" {
  count                = var.enable_redis ? 1 : 0
  cluster_id           = "${var.cluster_name}-cart-redis"
  engine               = "redis"
  node_type            = "cache.t4g.micro"
  num_cache_nodes      = 1
  parameter_group_name = "default.redis7"
  port                 = 6379
  subnet_group_name    = aws_elasticache_subnet_group.redis[0].name
  security_group_ids   = [aws_security_group.data_tier.id]
}

# 4. CloudWatch Log Group & GuardDuty Threat Detection
resource "aws_cloudwatch_log_group" "eks_apps" {
  name              = "/aws/eks/${var.cluster_name}/workloads"
  retention_in_days = 7
  kms_key_id        = var.kms_key_arn
}

resource "aws_guardduty_detector" "main" {
  count  = var.enable_guardduty ? 1 : 0
  enable = true
}
