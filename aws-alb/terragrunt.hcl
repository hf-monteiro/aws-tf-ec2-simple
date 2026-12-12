include {
  path = find_in_parent_folders()
}

dependency "central" {
  config_path = "../aws-ec2-central"

  # Lets plan/validate run before the instances have been applied
  mock_outputs = {
    ec2_id = "i-00000000000000001"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

dependency "failover" {
  config_path = "../aws-ec2-failover"

  mock_outputs = {
    ec2_id = "i-00000000000000002"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  target_instance_ids = [dependency.central.outputs.ec2_id, dependency.failover.outputs.ec2_id]
}
