variable "name" {
  description = "Name prefix applied to every resource created by this module."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,30}$", var.name))
    error_message = "The name must have 2 to 31 characters: lowercase letters, digits, and hyphens."
  }
}

variable "vpc_id" {
  description = "ID of the existing VPC that hosts the integration boundary."
  type        = string
}

variable "boundary_subnet" {
  description = "Subnet where vendor connections terminate before any explicitly opened path reaches the enclave."
  type = object({
    cidr              = string
    availability_zone = string
  })

  validation {
    condition     = can(cidrnetmask(var.boundary_subnet.cidr))
    error_message = "The boundary subnet cidr must be a valid IPv4 CIDR block."
  }
}

variable "vendor_connections" {
  description = "Vendor connections that terminate in the boundary. The connection itself (VPC peering, VPN, Direct Connect, or transit gateway) is created outside this module; the module only routes and filters traffic through it."
  type = list(object({
    name            = string
    vendor_cidr     = string
    connection_type = string
    connection_id   = string
    allowed_ports   = list(number)
  }))

  validation {
    condition     = length(var.vendor_connections) >= 1 && length(var.vendor_connections) <= 20
    error_message = "Define between 1 and 20 vendor connections."
  }

  validation {
    condition     = alltrue([for connection in var.vendor_connections : contains(["peering", "vpn", "dx", "tgw"], connection.connection_type)])
    error_message = "The connection_type must be peering, vpn, dx, or tgw."
  }

  validation {
    condition     = alltrue([for connection in var.vendor_connections : can(cidrnetmask(connection.vendor_cidr))])
    error_message = "Every vendor_cidr must be a valid IPv4 CIDR block."
  }

  validation {
    condition     = alltrue(flatten([for connection in var.vendor_connections : [for port in connection.allowed_ports : port >= 1 && port <= 65535]]))
    error_message = "Every allowed port must be between 1 and 65535."
  }
}

variable "enclave_targets" {
  description = "Enclave destinations that boundary workloads may reach. For each target, the module adds an ingress rule to the enclave security group that accepts only the boundary security group."
  type = list(object({
    description       = string
    security_group_id = string
    cidr              = string
    port              = number
  }))
  default = []

  validation {
    condition     = alltrue([for target in var.enclave_targets : target.port >= 1 && target.port <= 65535 && can(cidrnetmask(target.cidr))])
    error_message = "Every enclave target needs a port between 1 and 65535 and a valid IPv4 cidr."
  }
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
