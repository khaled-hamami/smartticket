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

  user_data_base64 = base64encode(<<-EOF
    #!/bin/bash
    set -euo pipefail

    dnf install -y amazon-cloudwatch-agent

    cat >/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'CWCONFIG'
    {
      "logs": {
        "logs_collected": {
          "files": {
            "collect_list": [
              {
                "file_path": "/var/log/cloud-init.log",
                "log_group_name": "/smartticket/bastion",
                "log_stream_name": "{instance_id}-cloud-init"
              },
              {
                "file_path": "/var/log/secure",
                "log_group_name": "/smartticket/bastion",
                "log_stream_name": "{instance_id}-secure"
              },
              {
                "file_path": "/var/log/messages",
                "log_group_name": "/smartticket/bastion",
                "log_stream_name": "{instance_id}-messages"
              }
            ]
          }
        }
      },
      "metrics": {
        "metrics_collected": {
          "cpu": { "resources": ["*"], "measurement": ["usage_active"] },
          "mem": { "measurement": ["mem_used_percent"] }
        }
      }
    }
    CWCONFIG

    /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
      -a fetch-config -m ec2 \
      -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json -s
  EOF
  )

  tags = {
    Name = "${var.name}-bastion"
  }
}
