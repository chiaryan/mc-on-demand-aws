terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }

    archive = {
      source = "hashicorp/archive"
      version = "~> 2.8"
    }

    # digitalocean = {
    #   source  = "digitalocean/digitalocean"
    #   version = "~> 2.0"
    # }
  }
}

# Configure the AWS Provider
provider aws {
  region = "ap-southeast-1"
}

resource random_id main {
  byte_length = 8
}