# SmartTicket AWS infrastructure

This folder contains the Phase A AWS architecture for the SmartTicket student project.

## Files

- `providers.tf`: AWS provider and default tags.
- `variables.tf`: region, CIDRs, EC2 settings, scaling settings, and Phase B switches.
- `network.tf`: VPC, two availability zones, public/app/data subnets, and internet gateway.
- `routing.tf`: public and private route tables, NAT gateway, Elastic IP, and S3 gateway endpoint.
- `security.tf`: security groups and separate ingress/egress rules.
- `bastion.tf`: public SSH bastion instance.
- `alb.tf`: public Application Load Balancer, listeners, and web/API target groups.
- `compute.tf`: web/API launch templates, Auto Scaling groups, CloudWatch alarms, and scaling policies.
- `userdata/*.sh.tftpl`: placeholder web/API services.
- `outputs.tf`: ALB, NAT, bastion, ASG, and SSH output values.
- `data.tf`, `storage.tf`, `cdn.tf`: disabled Phase B scaffolds.

## Prepare

Set your public IP as a `/32` CIDR. You can find it in a browser or through an approved IP lookup service.

Copy the example values:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Edit `admin_cidr`, then set demo servers:

```hcl
admin_cidr = "203.0.113.10/32"
server_count = 2
```

Terraform does not contain AWS credentials.

## Apply

```powershell
.\apply.ps1 -AdminCidr "203.0.113.10/32"
```

The script verifies AWS credentials, initializes Terraform, applies the stack, and prints the ALB URL.

## SSH through the bastion

Use the private IP of a web or API EC2 instance:

```powershell
ssh -i <labsuser.pem> -J ec2-user@<bastion-public-ip> ec2-user@<private-ip>
```

The bastion is the only public SSH entry point.

## Test the NAT gateway

Open the ALB web URL. The page shows its instance ID, availability zone, and outbound public IP.

The outbound IP should match `nat_gateway_public_ip`.

For API traffic, use:

```text
http://<alb-dns>/api/health
```

## Test scaling

SSH into a web or API server and run a CPU stress process:

```bash
sudo dnf install -y stress-ng
stress-ng --cpu 2 --timeout 1200
```

Watch the corresponding ASG and CloudWatch alarm. The scale-out alarm requires CPU above the configured threshold for two 5-minute periods.

## Destroy

```powershell
.\destroy.ps1
```

The script destroys Terraform resources, prints elapsed time, and verifies common billable resource types. Treat a remaining-resource warning as a blocker to investigate.
