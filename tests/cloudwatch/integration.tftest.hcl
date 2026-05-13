variables {
  name        = "int-cw"
  environment = "staging"
}

run "apply_creates_sns_topic" {
  module {
    source = "./modules/cloudwatch"
  }
  command = apply
  assert {
    condition     = can(regex("^arn:aws:sns:", output.sns_topic_arn))
    error_message = "sns_topic_arn should be an SNS ARN."
  }
}

run "apply_creates_log_groups" {
  module {
    source = "./modules/cloudwatch"
  }
  command = apply
  variables {
    name            = "int-cw-logs"
    environment     = "staging"
    log_group_names = ["/app/a", "/app/b", "/app/c"]
  }
  assert {
    condition     = length(output.log_group_arns) == 3
    error_message = "Expected 3 log groups."
  }
}

run "apply_creates_alarms" {
  module {
    source = "./modules/cloudwatch"
  }
  command = apply
  variables {
    name        = "int-cw-alarms"
    environment = "staging"
    alarms = {
      cpu = {
        description         = "CPU alarm"
        namespace           = "AWS/EC2"
        metric_name         = "CPUUtilization"
        statistic           = "Average"
        period              = 300
        evaluation_periods  = 2
        threshold           = 80
        comparison_operator = "GreaterThanThreshold"
      }
      mem = {
        description         = "Memory alarm"
        namespace           = "CWAgent"
        metric_name         = "mem_used_percent"
        statistic           = "Average"
        period              = 300
        evaluation_periods  = 2
        threshold           = 90
        comparison_operator = "GreaterThanThreshold"
      }
    }
  }
  assert {
    condition     = length(output.alarm_arns) == 2
    error_message = "Expected 2 alarm ARNs."
  }
}

run "apply_creates_dashboard" {
  module {
    source = "./modules/cloudwatch"
  }
  command = apply
  variables {
    name        = "int-cw-dash"
    environment = "staging"
    dashboard_body = jsonencode({
      widgets = [{
        type       = "text"
        x          = 0
        y          = 0
        width      = 6
        height     = 3
        properties = { markdown = "hello" }
      }]
    })
  }
  assert {
    condition     = output.dashboard_arn != null
    error_message = "dashboard_arn should be non-null when dashboard_body provided."
  }
}
