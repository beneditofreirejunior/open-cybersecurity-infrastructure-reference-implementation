variable "name" {
  description = "Name prefix applied to every resource created by this module."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}$", var.name))
    error_message = "The name must have 2 to 31 characters: lowercase letters, digits, and hyphens."
  }
}

variable "vpc_id" {
  description = "ID of the existing VPC that hosts the enclave. The VPC must have DNS support and DNS hostnames enabled for interface endpoints."
  type        = string
}

variable "tiers" {
  description = "Enclave tiers keyed by tier name, for example app and data. Each tier gets its own subnet, route table, network ACL, and security group."
  type = map(object({
    cidr              = string
    availability_zone = string
  }))

  validation {
    condition     = length(var.tiers) >= 1 && length(var.tiers) <= 9
    error_message = "Define between 1 and 9 tiers."
  }

  validation {
    condition     = alltrue([for tier in values(var.tiers) : can(cidrnetmask(tier.cidr))])
    error_message = "Every tier cidr must be a valid IPv4 CIDR block."
  }
}

variable "allowed_flows" {
  description = "Flows allowed between tiers. Any flow not listed here is denied."
  type = list(object({
    description      = string
    source_tier      = string
    destination_tier = string
    protocol         = string
    port             = number
  }))
  default = []

  validation {
    condition     = length(var.allowed_flows) <= 99
    error_message = "Define at most 99 allowed flows."
  }

  validation {
    condition     = alltrue([for flow in var.allowed_flows : contains(["tcp", "udp"], flow.protocol)])
    error_message = "The protocol of every allowed flow must be tcp or udp."
  }

  validation {
    condition     = alltrue([for flow in var.allowed_flows : flow.port >= 1 && flow.port <= 65535])
    error_message = "The port of every allowed flow must be between 1 and 65535."
  }
}

variable "external_ingress" {
  description = "Traffic from outside the enclave, such as an integration boundary subnet, allowed into a tier. This variable opens the tier network ACL; the matching security group rule is created by the caller, for example by the integration-boundary module."
  type = list(object({
    description      = string
    destination_tier = string
    source_cidr      = string
    protocol         = string
    port             = number
  }))
  default = []

  validation {
    condition     = length(var.external_ingress) <= 99
    error_message = "Define at most 99 external ingress entries."
  }

  validation {
    condition     = alltrue([for entry in var.external_ingress : contains(["tcp", "udp"], entry.protocol) && can(cidrnetmask(entry.source_cidr))])
    error_message = "Every external ingress entry needs protocol tcp or udp and a valid IPv4 source_cidr."
  }
}

variable "interface_endpoints" {
  description = "AWS services reached through interface VPC endpoints, so that enclave workloads never need a route to the internet."
  type        = list(string)
  default     = ["ssm", "ssmmessages", "ec2messages", "logs"]
}

variable "endpoint_tier" {
  description = "Tier whose subnet hosts the interface endpoints."
  type        = string
  default     = "app"
}

variable "enable_s3_gateway_endpoint" {
  description = "Create an S3 gateway endpoint attached to the enclave route tables, for package repositories and other S3 access without internet."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "Retention period of the flow log group, in days."
  type        = number
  default     = 90

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.flow_log_retention_days)
    error_message = "The retention must be one of the values accepted by CloudWatch Logs."
  }
}

variable "flow_log_kms_key_arn" {
  description = "Optional ARN of a customer managed KMS key used to encrypt the flow log group. When null, CloudWatch Logs default encryption applies."
  type        = string
  default     = null
}

variable "flow_log_max_aggregation_interval" {
  description = "Maximum interval, in seconds, during which a flow is captured before it is aggregated into a flow log record. Accepted values: 60 or 600."
  type        = number
  default     = 60

  validation {
    condition     = contains([60, 600], var.flow_log_max_aggregation_interval)
    error_message = "The aggregation interval must be 60 or 600 seconds."
  }
}

variable "tags" {
  description = "Tags applied to every resource created by this module."
  type        = map(string)
  default     = {}
}
