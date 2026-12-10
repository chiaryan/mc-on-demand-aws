resource aws_vpc main {
  cidr_block = "10.0.0.0/16"
  enable_dns_hostnames = true

  tags = {
    Name = "mc-${random_id.main.hex}"
  }
}

resource aws_subnet main {
  vpc_id = aws_vpc.main.id
  cidr_block = "10.0.69.0/28"
  availability_zone = var.availability_zone

  map_public_ip_on_launch = true
}

resource aws_security_group minecraft {
  vpc_id = aws_vpc.main.id

  name_prefix = "task-"
}

resource aws_vpc_security_group_ingress_rule minecraft {
  security_group_id = aws_security_group.minecraft.id

  ip_protocol = "tcp"
  cidr_ipv4 = "0.0.0.0/0"
  from_port = 25565
  to_port = 25565
}

resource aws_vpc_security_group_egress_rule minecraft {
  security_group_id = aws_security_group.minecraft.id

  ip_protocol = -1
  cidr_ipv4 = "0.0.0.0/0"
}

resource "aws_internet_gateway" "main" {
    vpc_id = aws_vpc.main.id
}

resource "aws_route" "igw" {
  route_table_id = aws_vpc.main.main_route_table_id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id = aws_internet_gateway.main.id
}
