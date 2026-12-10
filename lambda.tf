resource "terraform_data" "build_function" {
  input = "${path.module}/build/bootstrap"
  
  triggers_replace = sha1(join("", [
    for f in sort(tolist(fileset(path.module, "handler/**"))) : filesha1(f) 
  ]))

  provisioner "local-exec" {
    command = "GOOS=linux GOARCH=arm64 go build -C handler -tags lambda.norpc -o ../build/bootstrap main.go"
  }
}

data "archive_file" "function_zip" {
  type = "zip"
  source_file = terraform_data.build_function.output
  output_path = "${path.module}/build/function.zip"

  depends_on = [ terraform_data.build_function ]
}

resource aws_lambda_function main {
  function_name = "startmc-${random_id.main.hex}"
  role = aws_iam_role.lambda.arn

  runtime = "provided.al2023"
  architectures = ["arm64"]

  package_type = "Zip"
  filename = data.archive_file.function_zip.output_path
  code_sha256 = data.archive_file.function_zip.output_base64sha256
  handler = "bootstrap"

  environment {
    variables = {
      CLUSTER_ID = aws_ecs_cluster.main.arn
      TASK_DEFINITION_ID = aws_ecs_task_definition.main.arn_without_revision
      SUBNET_ID = aws_subnet.main.id
      SECURITY_GROUP_ID = aws_security_group.minecraft.id
      ENI_ID = aws_internet_gateway.main.id
    }
  }
}

resource aws_lambda_function_url main {
  function_name = aws_lambda_function.main.arn
  authorization_type = "NONE"

  cors {
    allow_origins = [ "*" ]
    allow_methods = [ "GET", "POST" ]
    allow_headers = [ "Content-Type" ]
  }
}
