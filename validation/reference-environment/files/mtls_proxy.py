"""Mutual TLS proxy of the reference environment integration boundary.

Accepts a vendor connection only when the client presents a certificate
issued by the synthetic test certificate authority, then relays the traffic
to the payment application inside the enclave. Every accepted or rejected
handshake is logged with its UTC time to the system journal and to the
instance console. The proxy has no shell access path, so the validation
tests read the console through the EC2 API to cite the result of each test.
"""

import logging
import os
import socket
import ssl
import threading
import time

LISTEN_PORT = int(os.environ.get("LISTEN_PORT", "443"))
UPSTREAM_HOST = os.environ["UPSTREAM_HOST"]
UPSTREAM_PORT = int(os.environ["UPSTREAM_PORT"])
TLS_DIR = "/opt/ocir/tls"
HANDSHAKE_TIMEOUT_SECONDS = 15

logging.Formatter.converter = time.gmtime
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
    datefmt="%Y-%m-%dT%H:%M:%SZ",
)
log = logging.getLogger("mtls-proxy")


def build_context():
    """Return a server TLS context that requires a client certificate."""
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.minimum_version = ssl.TLSVersion.TLSv1_2
    context.verify_mode = ssl.CERT_REQUIRED
    context.load_cert_chain(
        os.path.join(TLS_DIR, "server.crt"),
        os.path.join(TLS_DIR, "server.key"),
    )
    context.load_verify_locations(os.path.join(TLS_DIR, "ca.crt"))
    return context


def relay(source, destination):
    """Copy bytes from source to destination until either side closes."""
    try:
        while True:
            data = source.recv(65536)
            if not data:
                break
            destination.sendall(data)
    except OSError:
        pass
    finally:
        for sock in (source, destination):
            try:
                sock.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass


def handle(context, client, address):
    """Authenticate one vendor connection and relay it to the application."""
    client.settimeout(HANDSHAKE_TIMEOUT_SECONDS)
    try:
        tls_client = context.wrap_socket(client, server_side=True)
    except (ssl.SSLError, OSError) as error:
        log.warning("rejected handshake from %s: %s", address[0], error)
        client.close()
        return

    tls_client.settimeout(None)
    subject = dict(item[0] for item in tls_client.getpeercert().get("subject", ()))
    log.info(
        "accepted client certificate %s from %s",
        subject.get("commonName", "unknown"),
        address[0],
    )

    try:
        upstream = socket.create_connection((UPSTREAM_HOST, UPSTREAM_PORT), timeout=10)
    except OSError as error:
        log.error("upstream %s:%d unavailable: %s", UPSTREAM_HOST, UPSTREAM_PORT, error)
        tls_client.close()
        return

    threading.Thread(target=relay, args=(tls_client, upstream), daemon=True).start()
    relay(upstream, tls_client)


def main():
    context = build_context()
    server = socket.create_server(("0.0.0.0", LISTEN_PORT))
    log.info(
        "listening on port %d, relaying to %s:%d",
        LISTEN_PORT,
        UPSTREAM_HOST,
        UPSTREAM_PORT,
    )
    while True:
        client, address = server.accept()
        threading.Thread(target=handle, args=(context, client, address), daemon=True).start()


if __name__ == "__main__":
    main()
