variable "engine" {
  description = "RDS Engine"
  type        = string
  default     = "postgres"
}

variable "engine_version" {
  description = "RDS Engine version"
  type        = string
  default     = "11.15"
}

variable "instance_class" {
  description = "RDS instance type"
  type        = string
  default     = "db.t3.micro"
}

variable "allocated_storage" {
  description = "Storage allocated size"
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Storage max size"
  type        = number
  default     = 100
}

variable "port" {
  description = "RDS instance port"
  type        = number
  default     = 5432
}




variable "vpc_id" {
  description = "VPC ID"
  type        = string
  default     = "vpc-0000w0000"
}

variable "region" {
  description = "AWS Region"
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "RDS name"
  type        = string
  default     = "postgres"
}

variable "cidr_blocks" {
  description = "network range"
  type        = string
  default     = "172.31.0.0/16"
}
variable "master_db_instance_id" {
  description = "Identifier of the source DB instance (provided by Terragrunt from aws-rds-master)"
  type        = string
}
