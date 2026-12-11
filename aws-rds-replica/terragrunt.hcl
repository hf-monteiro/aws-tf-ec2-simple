include {
  path = find_in_parent_folders()
}

dependency "master" {
  config_path = "../aws-rds-master"

  # Lets plan/validate run before the master has been applied
  mock_outputs = {
    master_db_instance_id = "mock-master-db-instance-id"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  master_db_instance_id = dependency.master.outputs.master_db_instance_id
}
