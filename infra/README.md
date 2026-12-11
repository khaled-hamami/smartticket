# SmartTicket AWS infrastructure

This folder contains the Phase A AWS architecture for the SmartTicket student project.

## File guide

### Terraform configuration

- `providers.tf`: Sets the required Terraform/provider versions, configures the AWS region, and adds common project tags. AWS credentials are read from the local AWS credential chain, not stored here.
- `variables.tf`: Declares configurable values such as region, subnet CIDRs, AMI, instance sizes, access CIDRs, database options, bucket names, and application Git ref. Values without defaults must be supplied in `terraform.tfvars` or on the command line.
- `network.tf`: Creates the VPC, enables DNS, and creates the public, private application, and private database subnets in two configured Availability Zones.
- `routing.tf`: Creates route tables and subnet associations, the internet gateway route, the single NAT Gateway and Elastic IP for app-subnet egress, and an S3 Gateway Endpoint.
- `security.tf`: Defines the ALB, Web, API, Bastion, and database security groups and their individual ingress/egress rules.
- `bastion.tf`: Creates the public SSH jump host. Its startup script installs the CloudWatch Agent and forwards selected system logs and host metrics.
- `alb.tf`: Creates the public HTTP Application Load Balancer, Web and API target groups and health checks, and routes `/api/*` requests to the API tier.
- `compute.tf`: Defines Web and API launch templates, uses the bootstrap templates in `userdata/`, creates both Auto Scaling groups, and configures CPU alarms and scaling policies.
- `data.tf`: Creates the private MySQL RDS instance and subnet group when enabled. It generates the database password and JWT secret and stores their values in Secrets Manager.
- `monitoring.tf`: Creates the 14-day CloudWatch log groups, the dashboard for app/ALB/RDS/Auto Scaling metrics, and ALB health/error alarms.
- `storage.tf`: Intentionally creates no S3 buckets. The named application, logo, and log buckets are external resources and are not managed or deleted by this Terraform configuration.
- `outputs.tf`: Exposes useful deployment results, including the ALB DNS name, bastion address, subnet IDs, Auto Scaling group names, and private RDS endpoint.

### Instance bootstrap templates

- `userdata/web.sh.tftpl`: Runs on each Web instance. Installs dependencies, fetches and builds the configured frontend revision, starts it with systemd, and configures application/system log forwarding and S3 log archiving.
- `userdata/api.sh.tftpl`: Runs on each API instance. Installs dependencies, fetches and builds the backend, retrieves database/JWT/SMTP secrets, writes a restricted runtime environment file, starts the API with systemd, and configures log forwarding and archiving.

### Helper and local files

- `apply.ps1`: Checks AWS credentials, initializes Terraform, applies the configuration using the supplied administrator CIDR, and prints the ALB URL.
- `destroy.ps1`: Runs `terraform destroy -auto-approve`, then checks for common remaining SmartTicket resources. It does not preserve the RDS database data; review the destroy plan before using it.
- `terraform.tfvars.example`: Safe-to-copy example of the required local variable values. Replace placeholders before deploying.
- `terraform.tfvars`: Your local deployment values, including the administrator CIDR and AMI ID. Keep this local and do not share it.
- `.terraform.lock.hcl`: Terraform's provider dependency lock file; keep it under version control so provider selections are consistent.
- `terraform.tfstate` and `terraform.tfstate.backup`: Local Terraform state and its previous backup. State can contain sensitive values, including generated credentials. Do not edit, delete, share, or restore these manually; keep the active state until Terraform has finished managing/destroying the stack.

## Prepare

Before applying:

- Use a verified Amazon Linux 2023 x86_64 AMI ID for `us-east-1`.
- Set `admin_cidr` to your public `/32` address.
- Push the application and infrastructure changes to the configured public GitHub branch/ref before EC2 bootstrap.
- Create the private `smartticket-app-uploads` bucket separately. Terraform will not create or change it.
- Create a Secrets Manager secret named `smartticket-smtp` containing JSON keys `username` and `password`; optional keys are `host`, `port`, `secure`, and `from`.
- Verify `LabInstanceProfile` can read the RDS, generated JWT, and SMTP secrets; write `s3:PutObject`, `s3:GetObject`, and `s3:DeleteObject` to `smartticket-app-uploads`; archive logs to `smartticketlogs`; and publish CloudWatch logs/metrics.
- The existing external `LabRole` is not managed by Terraform. The minimum application permissions are documented below.
- The SMTP secret should use port 465 unless API security-group egress is deliberately updated; current SMTP egress allows port 465.
- The existing `smartticketlogos` and `smartticketlogs` buckets are not managed by Terraform. The application stores new uploads in the separate uploads bucket; neither existing bucket is modified by application storage.

### Minimum external LabRole permissions

Do not create or replace `LabRole` or `LabInstanceProfile` in Terraform. The external role attached to
the instances must allow the actions below for the named resources. Replace `ACCOUNT_ID` with the
AWS account ID and `REGION` with the configured region.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ReadApplicationSecrets",
      "Effect": "Allow",
      "Action": "secretsmanager:GetSecretValue",
      "Resource": [
        "arn:aws:secretsmanager:REGION:ACCOUNT_ID:secret:smartticket-rds-*",
        "arn:aws:secretsmanager:REGION:ACCOUNT_ID:secret:smartticket-app-jwt-*",
        "arn:aws:secretsmanager:REGION:ACCOUNT_ID:secret:smartticket-smtp-*"
      ]
    },
    {
      "Sid": "ApplicationUploads",
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject"
      ],
      "Resource": "arn:aws:s3:::smartticket-app-uploads/*"
    },
    {
      "Sid": "HourlyLogArchives",
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::smartticketlogs/*"
    },
    {
      "Sid": "CloudWatchAgentLogs",
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogStreams"
      ],
      "Resource": "arn:aws:logs:REGION:ACCOUNT_ID:log-group:/smartticket/*:*"
    },
    {
      "Sid": "CloudWatchAgentMetrics",
      "Effect": "Allow",
      "Action": "cloudwatch:PutMetricData",
      "Resource": "*"
    }
  ]
}
```

The policy can be limited further by replacing `smartticket-*` secret wildcards with exact secret ARNs
after Terraform apply. `s3:GetObject`, `s3:PutObject`, and `s3:DeleteObject` are needed for application
logos/uploads; the API and web hourly archive scripts also require `s3:PutObject` on
`smartticketlogs/*`. CloudWatch Agent permissions cover the `/smartticket/web`,
`/smartticket/api`, and `/smartticket/bastion` log groups.

Copy the example values:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
```

Edit `admin_cidr`, `amazon_linux_2023_ami_id`, and any bucket or Git ref overrides:

```hcl
admin_cidr = "YOUR.PUBLIC.IP/32"
amazon_linux_2023_ami_id = "ami-..."
application_git_ref = "main"
db_name = "smartticket_v1"
```

Terraform does not contain AWS credentials.

## Apply

```powershell
.\apply.ps1 -AdminCidr "YOUR.PUBLIC.IP/32"
```

The script verifies AWS credentials, initializes Terraform, applies the stack, and prints the ALB URL.

The EC2 instances build the application from the configured Git ref during first boot. The API JWT secret is generated by Terraform and stored in Secrets Manager. Keep Terraform state protected because it contains sensitive values.

After applying, initialize the empty database once from an API instance (SSH through the bastion):

```bash
sudo bash -c 'set -a; source /etc/smartticket/api.env; set +a; node /opt/smartticket/database/migrate.js'
```

This applies the base schema followed by migrations 001 through 008. Run it only once against the new, empty database; do not use it as an upgrade/reset procedure. The command assumes SSH access to an API instance and the generated runtime environment file.

After migrations complete, open `http://<alb-dns>/setup` and create the first PMO account. The setup endpoint works only while the `users` table is empty.

## SSH through the bastion

Use the private IP of a web or API EC2 instance:

```powershell
ssh -i <labsuser.pem> -J ec2-user@<bastion-public-ip> ec2-user@<private-ip>
```

The bastion is the only public SSH entry point.

## Test the NAT gateway

Open the ALB web URL to load the actual Next.js frontend.

For API traffic, use:

```text
http://<alb-dns>/api/health
```

The frontend is served at `/`; its browser API calls use the `/api` prefix routed by the ALB. The initial endpoint uses HTTP. Provide the SMTP secret before booting API instances or their bootstrap will stop rather than start with unsafe mail settings.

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
