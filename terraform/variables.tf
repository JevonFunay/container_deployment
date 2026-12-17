variable "aws_region" {
  description = "Region AWS untuk deployment EC2"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "Tipe instance EC2"
  type        = string
  default     = "t3.medium"
}

variable "key_name" {
  description = "Nama EC2 Key Pair (opsional, biarkan null untuk EC2 Instance Connect)"
  type        = string
  default     = null
}

variable "elastic_ip" {
  description = "Elastic IP eksisting yang terhubung ke domain imel.fti.ukdw.ac.id"
  type        = string
  default     = "184.193.170.18"
}

variable "repo_url" {
  description = "URL repository GitHub yang berisi manifest Kubernetes"
  type        = string
  default     = "https://github.com/JevonFunay/container_deployment.git"
}

variable "db_name" {
  type    = string
  default = "inventaris"
}

variable "db_user" {
  type    = string
  default = "inventaris"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "mysql_root_password" {
  type      = string
  sensitive = true
}
