# Bastion: the only public SSH entry into private application and data subnets.
resource "aws_instance" "bastion" {
  ami                         = var.amazon_linux_2023_ami_id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.public[0].id
  key_name                    = var.key_name
  iam_instance_profile        = var.instance_profile_name
  vpc_security_group_ids      = [aws_security_group.bastion.id]
  associate_public_ip_address = true

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "${var.name}-bastion"
  }
}
