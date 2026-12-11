resource aws_ecs_cluster main {
  name = "mc-${random_id.main.hex}"
  
  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

module "ecs_container_definition" {
  source  = "terraform-aws-modules/ecs/aws//modules/container-definition"
  version = "7.7.0"

  name = "Main"
  image = "docker.io/itzg/minecraft-server:latest"
  memory = 4096
  portMappings = [
    {
      containerPort = 25565
      hostPort = 25565
    }
  ]
  environment = [
    for k, v in var.itzg_env : {name = k, value = v}
  ]
  mountPoints = [{
    sourceVolume = "data"
    containerPath = "/data"
  }]

  healthCheck = {
    command = ["CMD-SHELL", "mc-health || exit 1"]
    interval = 10
    retries = 10
  }
  readonlyRootFilesystem = false
}

resource aws_ecs_task_definition main {
  family = "mc-${random_id.main.hex}"
  execution_role_arn = aws_iam_role.task.arn
  requires_compatibilities = [ "FARGATE" ]
  network_mode = "awsvpc"
  
  cpu = var.cpu*1024
  memory = var.memory*1024
  
  container_definitions = jsonencode([module.ecs_container_definition.container_definition])

  volume {
    name = "data"
    efs_volume_configuration {
      file_system_id = aws_efs_file_system.main.id
    }
  }
}