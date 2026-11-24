# Latest Amazon Linux 2023 AMI for the launch templates.
data "aws_ami" "compute_al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

# Web launch template: private EC2 instance, no public IP, encrypted gp3 root.
resource "aws_launch_template" "web" {
  name_prefix   = "${var.name}-web-"
  image_id      = data.aws_ami.compute_al2023.id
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

  user_data = base64encode(templatefile("${path.module}/userdata/web.sh.tftpl", {}))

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
  image_id      = data.aws_ami.compute_al2023.id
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

  user_data = base64encode(templatefile("${path.module}/userdata/api.sh.tftpl", {}))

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
  min_size                  = 1
  max_size                  = 4
  desired_capacity          = var.server_count
  vpc_zone_identifier       = aws_subnet.app[*].id
  health_check_type         = "ELB"
  health_check_grace_period = 300
  target_group_arns         = [aws_lb_target_group.web.arn]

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
  min_size                  = 1
  max_size                  = 4
  desired_capacity          = var.server_count
  vpc_zone_identifier       = aws_subnet.app[*].id
  health_check_type         = "ELB"
  health_check_grace_period = 300
  target_group_arns         = [aws_lb_target_group.api.arn]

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
