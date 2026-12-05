output "alb_controller_role_arn" {
  value = aws_iam_role.alb_controller.arn
}

output "eso_role_arn" {
  value = aws_iam_role.eso.arn
}

output "karpenter_controller_role_arn" {
  value = aws_iam_role.karpenter_controller.arn
}

output "karpenter_interruption_queue_name" {
  value = aws_sqs_queue.karpenter_interruption.name
}
