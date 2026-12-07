output "application_insights_id" {
  value = module.application_insights.id
}

output "gateway_backend" {
  value = {
    account_id    = module.account.id
    endpoint      = module.account.endpoint
    deployment_id = module.model.id
    model_version = module.model.model_version
  }
}

output "project_id" {
  value = module.project.id
}

output "project_principal_id" {
  value = module.project.principal_id
}
