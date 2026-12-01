# ---------------------------------------------------------------------------
# Synthetic test certificate authority and certificates for mutual TLS.
# They are generated on every apply and exist only in the local state, which
# is never committed. They have no value outside this test environment.
# ---------------------------------------------------------------------------

locals {
  proxy_private_ip = cidrhost(var.boundary_subnet_cidr, 10)
}

resource "tls_private_key" "ca" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem       = tls_private_key.ca.private_key_pem
  is_ca_certificate     = true
  validity_period_hours = var.certificate_validity_hours
  allowed_uses          = ["cert_signing", "crl_signing"]

  subject {
    common_name  = "Synthetic Test CA"
    organization = "Synthetic reference environment"
  }
}

# Server certificate of the boundary proxy.
resource "tls_private_key" "proxy" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_cert_request" "proxy" {
  private_key_pem = tls_private_key.proxy.private_key_pem
  ip_addresses    = [local.proxy_private_ip]

  subject {
    common_name  = "boundary-proxy"
    organization = "Synthetic reference environment"
  }
}

resource "tls_locally_signed_cert" "proxy" {
  cert_request_pem      = tls_cert_request.proxy.cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = var.certificate_validity_hours
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth"]
}

# Client certificate of the simulated vendor, signed by the test CA.
resource "tls_private_key" "vendor_client" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_cert_request" "vendor_client" {
  private_key_pem = tls_private_key.vendor_client.private_key_pem

  subject {
    common_name  = "simulated-vendor"
    organization = "Synthetic reference environment"
  }
}

resource "tls_locally_signed_cert" "vendor_client" {
  cert_request_pem      = tls_cert_request.vendor_client.cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = var.certificate_validity_hours
  allowed_uses          = ["digital_signature", "client_auth"]
}

# Self-signed client certificate NOT issued by the test CA, used to show that
# the boundary refuses certificates from any other issuer.
resource "tls_private_key" "untrusted_client" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_self_signed_cert" "untrusted_client" {
  private_key_pem       = tls_private_key.untrusted_client.private_key_pem
  validity_period_hours = var.certificate_validity_hours
  allowed_uses          = ["digital_signature", "client_auth"]

  subject {
    common_name  = "untrusted-client"
    organization = "Synthetic reference environment"
  }
}
