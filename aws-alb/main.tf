################################################################################
# Internal ALB in front of the central and failover EC2 instances
################################################################################

resource "aws_security_group" "alb" {
  name        = "Terraform ALB SG"
  description = "Security Group for ALB"
  vpc_id      = var.vpc_id

  #Only ports 80 and 443 allowed from IPs
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "TCP"
    description = "HTTP Allowed"
    cidr_blocks = var.cidr_blocks
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "TCP"
    description = "HTTPS Allowed"
    cidr_blocks = var.cidr_blocks
  }



  egress {
    from_port   = 0
    to_port     = 65535
    protocol    = "all"
    description = "All traffic out"
    # Lab/demo CIDR: restrict this to trusted networks before production use.
    cidr_blocks = ["0.0.0.0/0"]
  }

}

resource "aws_alb" "this" {
  name            = "Terraform-exampleshare-ALB"
  security_groups = [aws_security_group.alb.id]
  internal        = true
  subnets         = var.subnet_ids
}

resource "aws_alb_target_group" "group" {
  name     = "terraform-alb-target"
  port     = 443
  protocol = "HTTPS"
  vpc_id   = var.vpc_id
  stickiness {
    type = "lb_cookie"
  }
  health_check {
    protocol = "HTTPS"
    path     = var.health_check_path
    matcher  = "200-399"
  }
}

# Instance IDs come from the aws-ec2-central and aws-ec2-failover stacks (see terragrunt.hcl)
resource "aws_alb_target_group_attachment" "instances" {
  for_each = toset(var.target_instance_ids)

  target_group_arn = aws_alb_target_group.group.arn
  target_id        = each.value
  port             = 443
}

# With a certificate, HTTP redirects to HTTPS; without one, HTTP forwards to the targets
resource "aws_alb_listener" "listener_http" {
  load_balancer_arn = aws_alb.this.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = var.certificate_arn == null ? "forward" : "redirect"
    target_group_arn = var.certificate_arn == null ? aws_alb_target_group.group.arn : null

    dynamic "redirect" {
      for_each = var.certificate_arn == null ? [] : [1]
      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  }
}

resource "aws_alb_listener" "listener_https" {
  count = var.certificate_arn == null ? 0 : 1

  load_balancer_arn = aws_alb.this.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_alb_target_group.group.arn
  }
}
