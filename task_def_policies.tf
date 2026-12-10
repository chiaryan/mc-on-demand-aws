data aws_iam_policy_document task_trust_policy {
  version = "2012-10-17"
  statement {
    actions = [ "sts:AssumeRole" ]
    effect = "Allow"
    principals {
      type = "Service"
      identifiers = [ "ecs-tasks.amazonaws.com" ]
    }
  }
}

resource aws_iam_role task {
  assume_role_policy = data.aws_iam_policy_document.task_trust_policy.json
}

resource aws_iam_role_policy_attachment task_base_policy {
  role = aws_iam_role.task.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data aws_iam_policy_document create_log_group {
  version = "2012-10-17"
  statement {
    effect = "Allow"
    actions = [ "logs:CreateLogGroup" ]
    resources = [ "*" ]
  }
}

resource aws_iam_role_policy create_log_group {
  role = aws_iam_role.task.name
  policy = data.aws_iam_policy_document.create_log_group.json
}