output "vpc_id" {
  value = aws_vpc.main.id
}

output "availability_zones" {
  value = local.azs
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "app_subnet_ids" {
  value = aws_subnet.app[*].id
}

output "data_subnet_ids" {
  value = aws_subnet.data[*].id
}

output "alb_dns_name" {
  description = "DNS name of the public Application Load Balancer"
  value       = aws_lb.main.dns_name
}

output "nat_gateway_public_ip" {
  description = "Elastic IP used by the outbound NAT gateway"
  value       = aws_eip.nat.public_ip
}

output "bastion_public_ip" {
  description = "Public IP of the SSH bastion"
  value       = aws_instance.bastion.public_ip
}

output "web_asg_name" {
  description = "Name of the web Auto Scaling group"
  value       = aws_autoscaling_group.web.name
}

output "api_asg_name" {
  description = "Name of the API Auto Scaling group"
  value       = aws_autoscaling_group.api.name
}

output "ssh_jump_command" {
  description = "Example SSH command that jumps through the bastion to a private IP"
  value       = "ssh -i <labsuser.pem> -J ec2-user@${aws_instance.bastion.public_ip} ec2-user@<private-ip>"
}

output "rds_endpoint" {
  description = "Private RDS MySQL endpoint"
  value       = var.enable_database ? aws_db_instance.main[0].endpoint : null
  sensitive   = true
}
