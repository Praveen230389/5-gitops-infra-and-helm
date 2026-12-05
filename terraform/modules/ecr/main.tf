# ECR Module: Creates immutable, KMS-encrypted, scan-on-push repositories
# for all 4 independent microservices.

resource "aws_ecr_repository" "repos" {
  count                = length(var.repo_names)
  name                 = var.repo_names[count.index]
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "KMS"
    kms_key         = var.kms_key_arn
  }

  tags = {
    Name        = var.repo_names[count.index]
    Environment = "prod"
  }
}

resource "aws_ecr_lifecycle_policy" "repos" {
  count      = length(var.repo_names)
  repository = aws_ecr_repository.repos[count.index].name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Retain latest 10 immutable images per microservice"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 10
        }
        action = { type = "expire" }
      }
    ]
  })
}
