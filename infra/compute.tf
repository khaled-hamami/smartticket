# Web launch template: private EC2 instance, no public IP, encrypted gp3 root.
resource "aws_launch_template" "web" {
  name_prefix   = "${var.name}-web-"
  image_id      = var.amazon_linux_2023_ami_id
  instance_type = var.web_instance_type
  key_name      = var.key_name

  iam_instance_profile {
    name = var.instance_profile_name
  }

  vpc_security_group_ids = [aws_security_group.web.id]

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  user_data = base64encode(templatefile("${path.module}/userdata/web.sh.tftpl", {
    application_repository_url = var.application_repository_url
    application_git_ref        = var.application_git_ref
    frontend_api_origin        = "http://${aws_lb.main.dns_name}"
    log_bucket_name            = var.log_bucket_name
    region                     = var.region
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.name}-web"
      Tier = "web"
    }
  }
}

# API launch template: private EC2 instance, no public IP, encrypted gp3 root.
resource "aws_launch_template" "api" {
  name_prefix   = "${var.name}-api-"
  image_id      = var.amazon_linux_2023_ami_id
  instance_type = var.api_instance_type
  key_name      = var.key_name

  iam_instance_profile {
    name = var.instance_profile_name
  }

  vpc_security_group_ids = [aws_security_group.api.id]

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  user_data = base64encode(templatefile("${path.module}/userdata/api.sh.tftpl", {
    application_repository_url = var.application_repository_url
    application_git_ref        = var.application_git_ref
    app_upload_bucket_name     = var.app_upload_bucket_name
    db_name                    = var.db_name
    frontend_url               = "http://${aws_lb.main.dns_name}"
    jwt_secret_name            = aws_secretsmanager_secret.app_jwt.name
    log_bucket_name            = var.log_bucket_name
    rds_endpoint               = var.enable_database ? aws_db_instance.main[0].address : ""
    rds_secret_name            = var.enable_database ? aws_secretsmanager_secret.db[0].name : ""
    region                     = var.region
    smtp_secret_name           = var.smtp_secret_name
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.name}-api"
      Tier = "api"
    }
  }
}

# Web ASG spans both private app subnets and stays attached to the web target group.
resource "aws_autoscaling_group" "web" {
  name                      = "${var.name}-web-asg"
  min_size                  = 2
  max_size                  = 4
  desired_capacity          = 2
  vpc_zone_identifier       = aws_subnet.app[*].id
  health_check_type         = "ELB"
  health_check_grace_period = 1800
  target_group_arns         = [aws_lb_target_group.web.arn]
  capacity_rebalance        = true
  enabled_metrics = [
    "GroupDesiredCapacity",
    "GroupMinSize",
    "GroupMaxSize",
    "GroupInServiceInstances"
  ]

  availability_zone_distribution {
    capacity_distribution_strategy = "balanced-best-effort"
  }

  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }

  lifecycle {
    ignore_changes = [desired_capacity]
  }

  tag {
    key                 = "Name"
    value               = "${var.name}-web"
    propagate_at_launch = true
  }

  tag {
    key                 = "Tier"
    value               = "web"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = "SmartTicket"
    propagate_at_launch = true
  }
}

# API ASG spans both private app subnets and stays attached to the API target group.
resource "aws_autoscaling_group" "api" {
  name                      = "${var.name}-api-asg"
  min_size                  = 2
  max_size                  = 4
  desired_capacity          = 2
  vpc_zone_identifier       = aws_subnet.app[*].id
  health_check_type         = "ELB"
  health_check_grace_period = 1800
  target_group_arns         = [aws_lb_target_group.api.arn]
  capacity_rebalance        = true
  depends_on                = [aws_secretsmanager_secret_version.db, aws_secretsmanager_secret_version.app_jwt]
  enabled_metrics = [
    "GroupDesiredCapacity",
    "GroupMinSize",
    "GroupMaxSize",
    "GroupInServiceInstances"
  ]

  availability_zone_distribution {
    capacity_distribution_strategy = "balanced-best-effort"
  }

  launch_template {
    id      = aws_launch_template.api.id
    version = "$Latest"
  }

  lifecycle {
    ignore_changes = [desired_capacity]
  }

  tag {
    key                 = "Name"
    value               = "${var.name}-api"
    propagate_at_launch = true
  }

  tag {
    key                 = "Tier"
    value               = "api"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = "SmartTicket"
    propagate_at_launch = true
  }
}

# CPU alarms and simple scaling policies for the web ASG.
resource "aws_cloudwatch_metric_alarm" "web_high" {
  alarm_name          = "${var.name}-web-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = var.cpu_high_threshold
  alarm_actions       = [aws_autoscaling_policy.web_scale_out.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.web.name
  }

  tags = {
    Name = "${var.name}-web-cpu-high"
  }
}

resource "aws_cloudwatch_metric_alarm" "web_low" {
  alarm_name          = "${var.name}-web-cpu-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = var.cpu_low_threshold
  alarm_actions       = [aws_autoscaling_policy.web_scale_in.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.web.name
  }

  tags = {
    Name = "${var.name}-web-cpu-low"
  }
}

resource "aws_autoscaling_policy" "web_scale_out" {
  name                   = "${var.name}-web-scale-out"
  autoscaling_group_name = aws_autoscaling_group.web.name
  adjustment_type        = "ChangeInCapacity"
  policy_type            = "SimpleScaling"
  scaling_adjustment     = 1
  cooldown               = 300
}

resource "aws_autoscaling_policy" "web_scale_in" {
  name                   = "${var.name}-web-scale-in"
  autoscaling_group_name = aws_autoscaling_group.web.name
  adjustment_type        = "ChangeInCapacity"
  policy_type            = "SimpleScaling"
  scaling_adjustment     = -1
  cooldown               = 300
}

# CPU alarms and simple scaling policies for the API ASG.
resource "aws_cloudwatch_metric_alarm" "api_high" {
  alarm_name          = "${var.name}-api-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = var.cpu_high_threshold
  alarm_actions       = [aws_autoscaling_policy.api_scale_out.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.api.name
  }

  tags = {
    Name = "${var.name}-api-cpu-high"
  }
}

resource "aws_cloudwatch_metric_alarm" "api_low" {
  alarm_name          = "${var.name}-api-cpu-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = var.cpu_low_threshold
  alarm_actions       = [aws_autoscaling_policy.api_scale_in.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.api.name
  }

  tags = {
    Name = "${var.name}-api-cpu-low"
  }
}

resource "aws_autoscaling_policy" "api_scale_out" {
  name                   = "${var.name}-api-scale-out"
  autoscaling_group_name = aws_autoscaling_group.api.name
  adjustment_type        = "ChangeInCapacity"
  policy_type            = "SimpleScaling"
  scaling_adjustment     = 1
  cooldown               = 300
}

resource "aws_autoscaling_policy" "api_scale_in" {
  name                   = "${var.name}-api-scale-in"
  autoscaling_group_name = aws_autoscaling_group.api.name
  adjustment_type        = "ChangeInCapacity"
  policy_type            = "SimpleScaling"
  scaling_adjustment     = -1
  cooldown               = 300
}
