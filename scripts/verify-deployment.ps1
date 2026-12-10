$ErrorActionPreference = "Stop"

$cluster = terraform output -raw cluster_name
$service = terraform output -raw service_name

Write-Host "Cluster: $cluster"
Write-Host "Service: $service"

aws ecs describe-services --cluster $cluster --services $service `
  --query "services[0].{status:status,running:runningCount,desired:desiredCount}" `
  --output table

terraform output