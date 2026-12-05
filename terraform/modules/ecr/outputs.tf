output "repository_urls" {
  value = {
    for idx, name in var.repo_names : name => aws_ecr_repository.repos[idx].repository_url
  }
}
