
variable "vpc_id" {
  description = "VPC ID"
  type        = string
  default     = "vpc-0000w0000"
}

variable "alb_vpc_id" {
  description = "ALB VPC ID"
  type        = list(string)
  default     = ["subnet-0000w0000", "subnet-04affbd43b99ee847"]
}

variable "cidr_blocks" {
  description = "network range"
  type        = list(string)
  default     = ["172.31.0.0/16"]
}

