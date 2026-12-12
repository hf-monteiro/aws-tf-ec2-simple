variable "vpc_id" {
  description = "VPC ID"
  type        = string
  default     = "vpc-0000w0000"
}

variable "subnet_ids" {
  description = "Subnets for the internal ALB, in at least two availability zones"
  type        = list(string)
  default     = ["subnet-0000w0000", "subnet-1111w1111"]
}

variable "cidr_blocks" {
  description = "network range"
  type        = list(string)
  default     = ["172.31.0.0/16"]
}

variable "target_instance_ids" {
  description = "EC2 instance IDs registered in the target group; Terragrunt passes the central and failover instances"
  type        = list(string)
  default     = []
}

variable "certificate_arn" {
  description = "ACM certificate ARN for the HTTPS listener; when null, the ALB only listens on HTTP"
  type        = string
  default     = null
}

variable "health_check_path" {
  description = "Path the target group health check requests on the instances"
  type        = string
  default     = "/"
}
