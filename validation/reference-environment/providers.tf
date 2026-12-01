provider "aws" {
  region  = var.region
  profile = var.aws_profile

  # Refuse to run against any account other than the one declared for the
  # reference environment.
  allowed_account_ids = [var.expected_account_id]

  default_tags {
    tags = {
      Project            = "open-cybersecurity-infrastructure-reference-implementation"
      Environment        = "reference-validation"
      Stage              = var.stage
      ManagedBy          = "opentofu"
      DataClassification = "synthetic"
    }
  }
}
