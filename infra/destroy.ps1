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
if ($lbs) {
    $lbsArns = ($lbs -split '\s+')
    $projectLbs = @()
    foreach ($lbArn in $lbsArns) {
        $tags = aws elbv2 describe-tags --resource-arns $lbArn --query "TagDescriptions[?Tags[?Key=='Project' && Value=='SmartTicket']].ResourceArn" --output text
        if ($tags) { $projectLbs += $lbArn }
    }
    $lbs = ($projectLbs -join ' ')
}
$instances = aws ec2 describe-instances --filters "Name=tag:Project,Values=SmartTicket" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query "Reservations[].Instances[].InstanceId" --output text
$eips = aws ec2 describe-addresses --filters "Name=tag:Project,Values=SmartTicket" --query "Addresses[].AllocationId" --output text
$asgs = aws autoscaling describe-auto-scaling-groups --query "AutoScalingGroups[?Tags[?Key=='Project' && Value=='SmartTicket']].AutoScalingGroupName" --output text
$rds = aws rds describe-db-instances --query "DBInstances[?DBInstanceStatus!='deleted'].DBInstanceIdentifier" --output text
$projectRds = @()
if ($rds) {
    foreach ($rdsId in ($rds -split '\s+')) {
        $arn = aws rds describe-db-instances --db-instance-identifier $rdsId --query "DBInstances[0].DBInstanceArn" --output text
        $tagged = aws rds list-tags-for-resource --resource-name $arn --query "TagList[?Key=='Project' && Value=='SmartTicket'].Value" --output text
        if ($tagged) { $projectRds += $rdsId }
    }
}
$rds = ($projectRds -join ' ')

$snapshots = aws rds describe-db-snapshots --snapshot-type manual --query "DBSnapshots[].DBSnapshotArn" --output text
$projectSnapshots = @()
if ($snapshots) {
    foreach ($snapshotArn in ($snapshots -split '\s+')) {
        $tagged = aws rds list-tags-for-resource --resource-name $snapshotArn --query "TagList[?Key=='Project' && Value=='SmartTicket'].Value" --output text
        if ($tagged) { $projectSnapshots += $snapshotArn }
    }
}
$buckets = @()
$logGroups = aws logs describe-log-groups --log-group-name-prefix "/smartticket" --query "logGroups[?contains(logGroupName, '/smartticket/')].logGroupName" --output text
$secrets = aws secretsmanager list-secrets --query "SecretList[?starts_with(Name, 'smartticket-rds-') || Name=='smartticket-app-jwt'].Name" --output text

Add-Row "NAT gateways" ($(if ($nat) { ($nat -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Load balancers" ($(if ($lbs) { ($lbs -split '\s+').Count } else { 0 })) "remaining"
Add-Row "EC2 instances" ($(if ($instances) { ($instances -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Elastic IPs" ($(if ($eips) { ($eips -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Auto Scaling groups" ($(if ($asgs) { ($asgs -split '\s+').Count } else { 0 })) "remaining"
Add-Row "RDS instances" ($(if ($rds) { ($rds -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Manual RDS snapshots" ($(if ($projectSnapshots) { $projectSnapshots.Count } else { 0 })) "remaining"
Add-Row "Managed existing buckets" 0 "preserved"
Add-Row "CloudWatch log groups" ($(if ($logGroups) { ($logGroups -split '\s+').Count } else { 0 })) "remaining"
Add-Row "Terraform-managed secrets" ($(if ($secrets) { ($secrets -split '\s+').Count } else { 0 })) "remaining"

Write-Host ""
Write-Host "Preserved resources (not deleted by this verification script):"
Write-Host "  Existing logo bucket: smartticketlogos"
Write-Host "  Existing log bucket: smartticketlogs"
Write-Host "  External application uploads bucket: smartticket-app-uploads"
Write-Host "  External SMTP secret: smartticket-smtp"
Write-Host "  Existing IAM role/profile: LabRole / LabInstanceProfile"
Write-Host "  Existing EC2 key pair: vockey"

$rows | Format-Table -AutoSize
$remaining = ($rows | Measure-Object -Property Count -Sum).Sum

$elapsed = (Get-Date) - $started
Write-Host "Destroy elapsed time: $($elapsed.ToString())"
if ($remaining -gt 0) {
    Write-Host "Some billable or tagged resources may still remain. Review the table above." -ForegroundColor Red
    exit 1
}
Write-Host "No matching billable resources remain." -ForegroundColor Green
