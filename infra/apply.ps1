param(
    [string]$AdminCidr = ""
)

$ErrorActionPreference = "Stop"
$started = Get-Date

Write-Host "Checking AWS Learner Lab credentials..."
try {
    aws sts get-caller-identity | Out-Host
} catch {
    Write-Host "AWS credentials are missing or expired. Start or refresh the Learner Lab, then rerun this script." -ForegroundColor Red
    exit 1
}

if (-not $AdminCidr) {
    Write-Host "AdminCidr is required, for example -AdminCidr 203.0.113.10/32" -ForegroundColor Yellow
    exit 1
}


terraform init
terraform apply -var "admin_cidr=$AdminCidr"

$elapsed = (Get-Date) - $started
Write-Host "Apply elapsed time: $($elapsed.ToString())"
$alb = terraform output -raw alb_dns_name
Write-Host "ALB URL: http://$alb"
