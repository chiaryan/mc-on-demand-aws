data aws_iam_policy_document lambda_assume_role {
  version = "2012-10-17"
  statement {
    actions = [ "sts:AssumeRole" ]
    effect = "Allow"
    principals {
      type = "Service"
      identifiers = [ "lambda.amazonaws.com" ]
    }
  }
}

resource aws_iam_role lambda {
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

// execution role

resource aws_iam_role_policy_attachment write_logs {
  role = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

// runtask role

data aws_iam_policy_document run_task {
  version = "2012-10-17"
  statement {
    actions = [ "ecs:RunTask" ]
    effect = "Allow"
    resources = [ aws_ecs_task_definition.main.arn ]
    condition {
      test = "StringEquals"
      variable = "ecs:cluster"
      values = [ aws_ecs_cluster.main.arn ]
    }
  }

  statement {
    actions = [ "ecs:ListTasks" ]
    effect = "Allow"
    resources = [ "*" ]
    condition {
      test = "StringEquals"
      variable = "ecs:cluster"
      values = [ aws_ecs_cluster.main.arn ]
    }
  }

  statement {
    actions = [ "ecs:DescribeTasks" ]
    effect = "Allow"
    resources = [ "*" ]
    condition {
      test = "StringEquals"
      variable = "ecs:cluster"
      values = [ aws_ecs_cluster.main.arn ]
    }
  }

  statement {
    effect = "Allow"
    actions = ["ec2:DescribeNetworkInterfaces"]
    resources = ["*"]
    condition {
      test = "StringEquals"
      variable = "ec2:Region"
      values = [ var.region ]
    }
  }
}

resource aws_iam_role_policy run_task {
  role = aws_iam_role.lambda.name
  policy = data.aws_iam_policy_document.run_task.json
}

// passrole role

data aws_iam_policy_document pass_role {
  version = "2012-10-17"
  statement {
    actions = [ "iam:PassRole" ]
    effect = "Allow"
    resources = [ aws_iam_role.task.arn ]
  }
}

resource aws_iam_role_policy pass_role {
  role = aws_iam_role.lambda.name
  policy = data.aws_iam_policy_document.pass_role.json
}
