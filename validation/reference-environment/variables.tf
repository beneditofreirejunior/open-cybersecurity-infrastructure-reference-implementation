variable "expected_account_id" {
  description = "AWS account ID where the reference environment is allowed to run. Any other account is refused."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.expected_account_id))
    error_message = "The expected_account_id must have exactly 12 digits."
  }
}

variable "aws_profile" {
  description = "Named AWS CLI profile used by the provider. Leave null to use credentials from the environment."
  type        = string
  default     = null
}

variable "region" {
  description = "AWS region of the reference environment."
  type        = string
  default     = "us-east-1"
}

variable "availability_zone" {
  description = "Availability zone used by every subnet. A single zone keeps the reference environment small. The modules accept several."
  type        = string
  default     = "us-east-1a"
}

variable "stage" {
  description = "Validation stage. The baseline stage reproduces a flat network before adoption. The adoption stage applies the segmentation and integration boundary modules."
  type        = string
  default     = "baseline"

  validation {
    condition     = contains(["baseline", "adoption"], var.stage)
    error_message = "The stage must be baseline or adoption."
  }
}

variable "name" {
  description = "Name prefix for every resource of the reference environment."
  type        = string
  default     = "ocir-ref"
}

variable "instance_type" {
  description = "Instance type of the synthetic workloads."
  type        = string
  default     = "t4g.micro"
}

variable "institution_vpc_cidr" {
  description = "CIDR block of the synthetic institution VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "vendor_vpc_cidr" {
  description = "CIDR block of the simulated vendor VPC."
  type        = string
  default     = "10.30.0.0/16"
}

variable "boundary_subnet_cidr" {
  description = "CIDR block of the integration boundary subnet (adoption stage)."
  type        = string
  default     = "10.20.10.0/24"
}

variable "app_subnet_cidr" {
  description = "CIDR block of the enclave application tier (adoption stage)."
  type        = string
  default     = "10.20.20.0/24"
}

variable "data_subnet_cidr" {
  description = "CIDR block of the enclave data tier (adoption stage)."
  type        = string
  default     = "10.20.30.0/24"
}

variable "flat_subnet_cidr" {
  description = "CIDR block of the flat network used in the baseline stage."
  type        = string
  default     = "10.20.90.0/24"
}

variable "vendor_subnet_cidr" {
  description = "CIDR block of the simulated vendor subnet."
  type        = string
  default     = "10.30.10.0/24"
}

variable "app_port" {
  description = "Port of the synthetic payment application."
  type        = number
  default     = 8080
}

variable "data_port" {
  description = "Port of the synthetic data service."
  type        = number
  default     = 5432
}

variable "boundary_port" {
  description = "Port where the integration boundary accepts vendor connections with mutual TLS."
  type        = number
  default     = 443
}

variable "flow_log_retention_days" {
  description = "Retention of the flow log groups, in days. The policy of the reference environment is 12 months, as in PCI DSS requirement 10.5.1. It adds no cost here, because the groups are removed when the environment is destroyed."
  type        = number
  default     = 365
}

variable "certificate_validity_hours" {
  description = "Validity of the synthetic test certificates, in hours."
  type        = number
  default     = 72
}
