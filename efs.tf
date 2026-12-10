resource aws_efs_file_system main {
  availability_zone_name = var.availability_zone
  encrypted = true
  lifecycle {
    prevent_destroy = true
  }
}

resource aws_efs_mount_target main {
  file_system_id = aws_efs_file_system.main.id

  subnet_id = aws_subnet.main.id
  security_groups = [ aws_security_group.efs.id ]
}

resource aws_security_group efs {
  vpc_id = aws_vpc.main.id

  name_prefix = "nfs-"
}

resource aws_vpc_security_group_ingress_rule efs {
  security_group_id = aws_security_group.efs.id

  ip_protocol = "tcp"
  cidr_ipv4 = "0.0.0.0/0"
  from_port = 2049
  to_port = 2049
}

resource aws_vpc_security_group_egress_rule efs {
  security_group_id = aws_security_group.efs.id

  ip_protocol = -1
  cidr_ipv4 = "0.0.0.0/0"
}
