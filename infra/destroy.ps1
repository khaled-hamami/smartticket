$ErrorActionPreference = "Stop"
$started = Get-Date

Write-Host "Checking AWS Learner Lab credentials..."
try {
    aws sts get-caller-identity | Out-Host
} catch {
    Write-Host "AWS credentials are missing or expired. Start or refresh the Learner Lab, then rerun this script." -ForegroundColor Red
    exit 1
}

terraform destroy -auto-approve

$rows = @()
function Add-Row($Type, $Count, $Status) {
    $script:rows += [PSCustomObject]@{ Type=$Type; Count=$Count; Status=$Status }
}

$nat = aws ec2 describe-nat-gateways --filter "Name=tag:Project,Values=SmartTicket" --query "natGateways[?state!='deleted'].natGatewayId" --output text
$lbs = aws elbv2 describe-load-balancers --query "LoadBalancers[].LoadBalancerArn" --output text
$instances = aws ec2 describe-instances --filters "Name=tag:Project,Values=SmartTicket" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query "Reservations[].Instances[].InstanceId" --output text
$eips = aws ec2 describe-addresses --filters "Name=tag:Project,Values=SmartTicket" --query "Addresses[].AllocationId" --output text
$asgs = aws autoscaling describe-auto-scaling-groups --query "AutoScalingGroups[?Tags[?Key=='Project' && Value=='SmartTicket']].AutoScalingGroupName" --output text
$rds = aws rds describe-db-instances --query "DBInstances[?DBInstanceStatus!='deleted'].DBInstanceIdentifier" --output text
$snapshots = aws rds describe-db-snapshots --snapshot-type manual --query "DBSnapshots[].DBSnapshotIdentifier" --output text
$buckets = aws s3api list-buckets --query "Buckets[].Name" --output text

Add-Row "NAT gateways" ($(if ($nat) { ($nat -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Load balancers" ($(if ($lbs) { ($lbs -split '\s+').Count } else { 0 })) "remaining"
Add-Row "EC2 instances" ($(if ($instances) { ($instances -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Elastic IPs" ($(if ($eips) { ($eips -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Auto Scaling groups" ($(if ($asgs) { ($asgs -split '\s+').Count } else { 0 })) "remaining"
Add-Row "RDS instances" ($(if ($rds) { ($rds -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Manual RDS snapshots" ($(if ($snapshots) { ($snapshots -split '\s+').Count } else { 0 })) "remaining"
Add-Row "S3 buckets" ($(if ($buckets -match 'smartticket') { ($buckets -split '\s+' | Where-Object { $_ -match 'smartticket' }).Count } else { 0 })) "remaining"

$rows | Format-Table -AutoSize
$remaining = ($rows | Measure-Object -Property Count -Sum).Sum

$elapsed = (Get-Date) - $started
Write-Host "Destroy elapsed time: $($elapsed.ToString())"
if ($remaining -gt 0) {
    Write-Host "Some billable or tagged resources may still remain. Review the table above." -ForegroundColor Red
    exit 1
}
Write-Host "No matching billable resources remain." -ForegroundColor Green
