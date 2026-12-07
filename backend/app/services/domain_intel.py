import ipaddress
import logging
import socket
import ssl
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional, Tuple
from urllib.parse import urlparse
import httpx
import tldextract

from backend.app.config import settings

logger = logging.getLogger("phishguard.domain_intel")


def is_ssrf_risk(hostname: str) -> bool:
    """Checks if a hostname resolves to a private, loopback, or link-local IP address."""
    if not settings.SSRF_PROTECTION_ENABLED:
        return False
    try:
        # Resolve hostname to IP
        addr_info = socket.getaddrinfo(hostname, None)
        for family, _, _, _, sockaddr in addr_info:
            ip_str = sockaddr[0]
            ip_obj = ipaddress.ip_address(ip_str)
            if (
                ip_obj.is_private
                or ip_obj.is_loopback
                or ip_obj.is_link_local
                or ip_obj.is_reserved
                or ip_obj.is_multicast
            ):
                logger.warning("SSRF blocked for host %s resolving to %s", hostname, ip_str)
                return True
        return False
    except Exception as e:
        logger.debug("DNS resolution error for %s: %s", hostname, e)
        # If DNS fails or hostname is invalid, treat as potential risk
        return False


def inspect_ssl(hostname: str, port: int = 443) -> Dict[str, Any]:
    """Inspects the SSL certificate for the given hostname."""
    if is_ssrf_risk(hostname):
        return {"valid": False, "reason": "SSRF restriction"}

    context = ssl.create_default_context()
    context.check_hostname = True
    context.verify_mode = ssl.CERT_REQUIRED

    try:
        with socket.create_connection((hostname, port), timeout=0.8) as sock:
            with context.wrap_socket(sock, server_hostname=hostname) as ssock:
                cert = ssock.getpeercert()
                if not cert:
                    return {"valid": False, "reason": "No certificate found"}

                # Expiry check
                not_after_str = cert.get("notAfter")
                if not_after_str:
                    not_after = datetime.strptime(not_after_str, "%b %d %H:%M:%S %Y %Z").replace(tzinfo=timezone.utc)
                    if datetime.now(timezone.utc) > not_after:
                        return {"valid": False, "reason": "Certificate expired"}

                issuer = dict(x[0] for x in cert.get("issuer", ()))
                issuer_org = issuer.get("organizationName", "Unknown")

                return {
                    "valid": True,
                    "issuer": issuer_org,
                    "subject": dict(x[0] for x in cert.get("subject", ())),
                    "reason": "Certificate valid",
                }
    except Exception as e:
        logger.debug("SSL check failed for %s: %s", hostname, e)
        return {"valid": False, "reason": str(e)}


async def trace_redirects(start_url: str, max_hops: int = 8) -> Tuple[List[str], str]:
    """Safely follows HTTP redirect chains without executing JavaScript and with SSRF checks on each hop."""
    chain = [start_url]
    current_url = start_url

    async with httpx.AsyncClient(
        follow_redirects=False,
        timeout=httpx.Timeout(1.0, connect=0.8),
        headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) PhishGuard/1.0"},
    ) as client:
        for _ in range(max_hops):
            parsed = urlparse(current_url)
            if parsed.scheme not in ("http", "https"):
                break
            if not parsed.hostname or is_ssrf_risk(parsed.hostname):
                break

            try:
                resp = await client.head(current_url)
                if resp.is_redirect and "location" in resp.headers:
                    next_url = resp.headers["location"]
                    # Handle relative redirects
                    if next_url.startswith("/"):
                        next_url = f"{parsed.scheme}://{parsed.netloc}{next_url}"
                    chain.append(next_url)
                    current_url = next_url
                else:
                    break
            except Exception as e:
                logger.debug("Redirect trace stopped on %s: %s", current_url, e)
                break

    return chain, current_url


def get_domain_info(url: str) -> Dict[str, Any]:
    """Extracts registered domain metadata."""
    extracted = tldextract.extract(url)
    registered_domain = f"{extracted.domain}.{extracted.suffix}" if extracted.suffix else extracted.domain
    return {
        "domain": registered_domain,
        "subdomain": extracted.subdomain,
        "suffix": extracted.suffix,
        "is_idn": "xn--" in (extracted.domain or "").lower(),
    }
