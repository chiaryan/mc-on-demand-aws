variable "region" {
  type = string
  default = "ap-southeast-1"
}

variable "availability_zone" {
  type = string
  default = "ap-southeast-1a"
}

variable "itzg_env" {
  type = map(string)
  default = {
    EULA = true
  }
}
