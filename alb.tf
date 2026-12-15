# ==============================================================================
# APPLICATION LOAD BALANCERS (REFACTORIZADO CON FOR_EACH) - EFT (AUY1103)
# ==============================================================================

resource "aws_lb" "this" {
  for_each = local.albs

  name               = each.value.nombre
  internal           = false
  load_balancer_type = "application"
  security_groups    = [each.value.sg_id]
  subnets            = module.vpc.public_subnets

  enable_deletion_protection = false

  tags = merge(
    local.tags_comunes,
    {
      Name = each.value.nombre
      Rol  = each.value.rol
    }
  )
}

resource "aws_lb_target_group" "this" {
  for_each = local.albs

  name        = each.value.tg_nombre
  port        = 80
  protocol    = "HTTP"
  vpc_id      = module.vpc.vpc_id
  target_type = "instance"

  deregistration_delay = 10

  health_check {
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(
    local.tags_comunes,
    {
      Name = each.value.tg_nombre
    }
  )
}

resource "aws_lb_listener" "http" {
  for_each = local.albs

  load_balancer_arn = aws_lb.this[each.key].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this[each.key].arn
  }
}

resource "aws_lb_target_group_attachment" "this" {
  for_each = local.alb_attachments

  target_group_arn = aws_lb_target_group.this[each.value.alb_key].arn
  target_id        = local.albs[each.value.alb_key].target_ids[each.value.idx]
  port             = 80
}
