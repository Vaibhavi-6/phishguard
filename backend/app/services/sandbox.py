"""
PhishGuard Sandbox Analysis Service
====================================
Isolated analysis engine for URLs, QR codes, redirect chains, and APK files.

URL/QR Mode:
  - Playwright headless browser visits the target in isolation
  - Captures full redirect chain, screenshot, page HTML, outgoing network requests
  - Detects login forms, auto-downloads, JS obfuscation
  - Cross-checks PhishTank and Google Safe Browsing

APK Mode:
  - Static analysis: apktool + jadx decompilation
  - Extracts AndroidManifest, permissions, hardcoded strings, suspicious method calls
  - Detects C2 IPs, SMS exfiltration, RAT patterns
"""

import asyncio
import base64
import hashlib
import json
import logging
import os
import re
import shutil
import subprocess
import tempfile
import time
import uuid
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import httpx

from backend.app.config import settings
from backend.app.services.safe_browsing import check_safe_browsing

logger = logging.getLogger("phishguard.sandbox")

# ─────────────────────────────────────────────
# Risk thresholds
# ─────────────────────────────────────────────
RISK_SAFE = "SAFE"
RISK_SUSPICIOUS = "SUSPICIOUS"
RISK_MALICIOUS = "MALICIOUS"

# Dangerous Android permissions
HIGH_RISK_PERMISSIONS = {
    "READ_SMS", "RECEIVE_SMS", "SEND_SMS",
    "READ_CALL_LOG", "PROCESS_OUTGOING_CALLS",
    "READ_CONTACTS", "RECORD_AUDIO",
    "CAMERA", "READ_PHONE_STATE",
    "ACCESS_FINE_LOCATION", "ACCESS_BACKGROUND_LOCATION",
    "BIND_DEVICE_ADMIN", "SYSTEM_ALERT_WINDOW",
    "REQUEST_INSTALL_PACKAGES", "RECEIVE_BOOT_COMPLETED",
}

# Suspicious method call patterns in decompiled code
SUSPICIOUS_METHODS = [
    r"sendTextMessage", r"sendMultipartTextMessage",
    r"getDeviceId", r"getSubscriberId", r"getSimSerialNumber",
    r"Runtime\.exec", r"ProcessBuilder",
    r"getLastKnownLocation", r"requestLocationUpdates",
    r"getInstalledPackages", r"getRunningAppProcesses",
    r"registerReceiver.*BOOT_COMPLETED",
    r"TelephonyManager", r"SmsManager",
    r"ContentResolver.*sms", r"Cursor.*call_log",
    r"DexClassLoader", r"PathClassLoader",   # dynamic code loading
    r"Base64\.decode.*exec",
    r"cipher\.getInstance.*AES",             # encrypted payloads
]

# C2 / exfiltration URL patterns
C2_PATTERNS = [
    r"\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}",   # raw IPs in code
    r"http[s]?://(?!play\.google|android\.com|googleapis\.com|gstatic\.com)",  # non-google HTTP
    r"\.onion",          # Tor hidden service
    r"ngrok\.io",
    r"serveo\.net",
    r"localhost\.run",
]


# ═══════════════════════════════════════════════════════════
#  URL / QR SANDBOX
# ═══════════════════════════════════════════════════════════


async def _check_phishtank(url: str) -> Dict[str, Any]:
    """Query PhishTank API for known phishing URLs."""
    api_key = getattr(settings, "PHISHTANK_API_KEY", None)
    try:
        params = {"url": url, "format": "json"}
        if api_key:
            params["app_key"] = api_key
        async with httpx.AsyncClient(timeout=8) as client:
            resp = await client.post(
                "https://checkurl.phishtank.com/checkurl/",
                data=params,
            )
            if resp.status_code == 200:
                data = resp.json()
                result = data.get("results", {})
                return {
                    "in_database": result.get("in_database", False),
                    "valid": result.get("valid", False),
                    "verified": result.get("verified", False),
                }
    except Exception as e:
        logger.warning("PhishTank query failed: %s", e)
    return {"in_database": False, "valid": False, "verified": False}


async def _playwright_sandbox(url: str) -> Dict[str, Any]:
    """
    Run URL inside an isolated Playwright headless browser.
    Captures redirect chain, screenshot, HTML, network requests, form fields.
    Falls back gracefully if playwright is not installed.
    """
    result = {
        "redirect_chain": [url],
        "final_url": url,
        "title": "",
        "html_snippet": "",
        "screenshot_b64": None,
        "network_requests": [],
        "has_login_form": False,
        "has_password_field": False,
        "auto_download_detected": False,
        "js_obfuscation_detected": False,
        "form_actions": [],
        "meta_tags": {},
        "error": None,
    }

    try:
        from playwright.async_api import async_playwright, TimeoutError as PWTimeout

        async with async_playwright() as p:
            browser = await p.chromium.launch(
                headless=True,
                args=[
                    "--no-sandbox",
                    "--disable-setuid-sandbox",
                    "--disable-dev-shm-usage",
                    "--disable-gpu",
                    "--disable-extensions",
                    "--disable-plugins",
                    "--disable-popup-blocking",
                ],
            )
            context = await browser.new_context(
                viewport={"width": 1280, "height": 720},
                user_agent="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
                ignore_https_errors=True,
                java_script_enabled=True,
            )
            page = await context.new_page()

            network_requests: List[str] = []
            redirect_chain: List[str] = [url]

            page.on("request", lambda req: network_requests.append(req.url))
            page.on("response", lambda resp: redirect_chain.append(resp.url)
                    if resp.status in (301, 302, 307, 308) else None)

            try:
                response = await page.goto(url, wait_until="networkidle", timeout=20_000)
                await asyncio.sleep(2)  # Let JS settle

                final_url = page.url
                title = await page.title()
                html = await page.content()

                # Screenshot (base64 PNG)
                screenshot_bytes = await page.screenshot(full_page=False, type="png")
                screenshot_b64 = base64.b64encode(screenshot_bytes).decode()

                # Form analysis
                has_password = await page.locator("input[type='password']").count() > 0
                has_login_form = await page.locator(
                    "form, input[type='email'], input[name*='user'], input[name*='login']"
                ).count() > 0

                form_actions = []
                forms = await page.locator("form").all()
                for form in forms[:5]:
                    action = await form.get_attribute("action") or ""
                    form_actions.append(action)

                # Meta tags
                meta_tags = {}
                metas = await page.locator("meta").all()
                for meta in metas[:20]:
                    name = await meta.get_attribute("name") or await meta.get_attribute("property") or ""
                    content = await meta.get_attribute("content") or ""
                    if name:
                        meta_tags[name] = content

                # JS obfuscation detection
                js_obfuscated = bool(re.search(
                    r"eval\(|atob\(|String\.fromCharCode|\\x[0-9a-f]{2}|\\u[0-9a-f]{4}",
                    html[:50000], re.IGNORECASE
                ))

                # Auto-download detection
                auto_dl = bool(re.search(
                    r'<a[^>]+download|window\.location.*\.exe|\.apk|\.zip|Content-Disposition.*attachment',
                    html[:50000], re.IGNORECASE
                ))

                result.update({
                    "redirect_chain": list(dict.fromkeys(redirect_chain)),
                    "final_url": final_url,
                    "title": title,
                    "html_snippet": html[:3000],
                    "screenshot_b64": screenshot_b64,
                    "network_requests": list(dict.fromkeys(network_requests))[:30],
                    "has_login_form": has_login_form,
                    "has_password_field": has_password,
                    "auto_download_detected": auto_dl,
                    "js_obfuscation_detected": js_obfuscated,
                    "form_actions": form_actions,
                    "meta_tags": meta_tags,
                })

            except PWTimeout:
                result["error"] = "Page load timeout (20s)"
            except Exception as e:
                result["error"] = str(e)

            await context.close()
            await browser.close()

    except ImportError:
        result["error"] = "playwright_not_installed"
        logger.warning("Playwright not installed — running lightweight HTTP sandbox")
        # Lightweight fallback: just follow redirects with httpx
        try:
            async with httpx.AsyncClient(
                follow_redirects=True, timeout=15, verify=False
            ) as client:
                resp = await client.get(url, headers={
                    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
                })
                redirect_chain = [str(r.url) for r in resp.history] + [str(resp.url)]
                html = resp.text[:5000]
                has_password = bool(re.search(r"type=['\"]password['\"]", html, re.I))
                has_login = bool(re.search(r"type=['\"]email['\"]|name=['\"]user|login|signin", html, re.I))
                result.update({
                    "redirect_chain": redirect_chain,
                    "final_url": str(resp.url),
                    "title": re.findall(r"<title[^>]*>([^<]+)", html, re.I)[0] if re.findall(r"<title[^>]*>([^<]+)", html, re.I) else "",
                    "html_snippet": html,
                    "has_login_form": has_login,
                    "has_password_field": has_password,
                    "network_requests": [str(r.url) for r in resp.history],
                    "error": None,
                })
        except Exception as e2:
            result["error"] = str(e2)

    return result


async def analyze_url_sandbox(url: str) -> Dict[str, Any]:
    """Full URL sandbox analysis pipeline."""
    scan_id = f"sb_{uuid.uuid4().hex[:12]}"
    started_at = time.time()
    reasons: List[str] = []
    risk_score = 0

    # 1. Playwright sandbox + API checks in parallel
    browser_data, pt_result, sb_result = await asyncio.gather(
        _playwright_sandbox(url),
        _check_phishtank(url),
        check_safe_browsing(url),
    )

    # 2. Risk scoring
    if pt_result.get("valid"):
        risk_score += 35
        reasons.append("PhishTank: confirmed phishing URL in database")

    if sb_result.get("hit"):
        risk_score += 40
        reasons.append("Google Safe Browsing: flagged as malicious")

    if browser_data.get("has_password_field"):
        risk_score += 20
        reasons.append("Password input field detected — potential phishing login page")

    if browser_data.get("has_login_form"):
        risk_score += 10
        reasons.append("Login/credential form found on page")

    redirect_chain = browser_data.get("redirect_chain", [url])
    if len(redirect_chain) > 2:
        hops = len(redirect_chain) - 1
        risk_score += min(15, hops * 5)
        reasons.append(f"Multiple redirects ({hops} hops) used to hide final destination")

    if browser_data.get("auto_download_detected"):
        risk_score += 25
        reasons.append("Auto-download trigger detected — potential drive-by malware")

    if browser_data.get("js_obfuscation_detected"):
        risk_score += 15
        reasons.append("Obfuscated JavaScript detected (eval/atob/fromCharCode patterns)")

    final_url = browser_data.get("final_url", url)
    if final_url != url and "." in final_url:
        final_domain = final_url.split("/")[2] if "/" in final_url else ""
        orig_domain = url.split("/")[2] if "/" in url else ""
        if final_domain and orig_domain and final_domain != orig_domain:
            risk_score += 20
            reasons.append(f"Final domain ({final_domain}) differs from original — hidden redirect")

    risk_score = min(100, risk_score)
    if risk_score >= 70:
        risk_level = RISK_MALICIOUS
        verdict = "PHISHING"
    elif risk_score >= 35:
        risk_level = RISK_SUSPICIOUS
        verdict = "SUSPICIOUS"
    else:
        risk_level = RISK_SAFE
        verdict = "CLEAN"

    return {
        "scan_id": scan_id,
        "input": url,
        "input_type": "URL",
        "redirect_chain": redirect_chain,
        "final_url": final_url,
        "screenshot_b64": browser_data.get("screenshot_b64"),
        "page_title": browser_data.get("title", ""),
        "html_snippet": browser_data.get("html_snippet", "")[:1000],
        "network_requests": browser_data.get("network_requests", [])[:20],
        "has_login_form": browser_data.get("has_login_form", False),
        "has_password_field": browser_data.get("has_password_field", False),
        "auto_download_detected": browser_data.get("auto_download_detected", False),
        "js_obfuscation_detected": browser_data.get("js_obfuscation_detected", False),
        "form_actions": browser_data.get("form_actions", []),
        "risk_level": risk_level,
        "risk_score": risk_score,
        "reasons": reasons,
        "virustotal": {"flagged": 0, "total": 0, "result": "disabled"},
        "phishtank": {
            "in_database": pt_result.get("in_database", False),
            "verified_phishing": pt_result.get("valid", False),
        },
        "safe_browsing_hit": sb_result.get("hit", False),
        "verdict": verdict,
        "sandbox_error": browser_data.get("error"),
        "scan_duration_ms": int((time.time() - started_at) * 1000),
    }


# ═══════════════════════════════════════════════════════════
#  APK SANDBOX
# ═══════════════════════════════════════════════════════════

def _run_cmd(cmd: List[str], cwd: str = None, timeout: int = 120) -> Tuple[str, str, int]:
    """Run shell command, return (stdout, stderr, returncode)."""
    try:
        proc = subprocess.run(
            cmd, capture_output=True, text=True, timeout=timeout, cwd=cwd
        )
        return proc.stdout, proc.stderr, proc.returncode
    except subprocess.TimeoutExpired:
        return "", "TIMEOUT", -1
    except FileNotFoundError:
        return "", f"Tool not found: {cmd[0]}", -2


def _extract_permissions(manifest_xml: str) -> List[str]:
    """Extract uses-permission entries from AndroidManifest.xml."""
    return re.findall(
        r'uses-permission[^>]*android:name="android\.permission\.([^"]+)"',
        manifest_xml
    )


def _find_hardcoded_urls(code_text: str) -> List[str]:
    """Find hardcoded HTTP(S) URLs in decompiled code."""
    urls = re.findall(r'https?://[^\s\'"<>]{10,150}', code_text)
    # Deduplicate and filter out common benign ones
    safe_domains = {"google.com", "android.com", "googleapis.com", "gstatic.com",
                    "github.com", "stackoverflow.com", "w3.org", "mozilla.org"}
    filtered = []
    for u in dict.fromkeys(urls):
        domain = u.split("/")[2].lower() if "/" in u else ""
        if not any(safe in domain for safe in safe_domains):
            filtered.append(u)
    return filtered[:30]


def _find_suspicious_methods(code_text: str) -> List[str]:
    """Scan decompiled code for suspicious API calls."""
    found = []
    for pattern in SUSPICIOUS_METHODS:
        if re.search(pattern, code_text):
            found.append(pattern.replace(r"\\", "").replace(".*", " ").strip())
    return found


def _find_hardcoded_ips(code_text: str) -> List[str]:
    """Extract raw IP addresses from decompiled code (potential C2 servers)."""
    ips = re.findall(r'\b(?:\d{1,3}\.){3}\d{1,3}\b', code_text)
    # Filter private/loopback
    filtered = [ip for ip in dict.fromkeys(ips)
                if not (ip.startswith("127.") or ip.startswith("10.")
                        or ip.startswith("192.168.") or ip.startswith("0.")
                        or ip == "255.255.255.255")]
    return filtered[:20]


async def analyze_apk_sandbox(apk_path: str) -> Dict[str, Any]:
    """
    Static APK sandbox analysis.
    Uses apktool for manifest/resource extraction and jadx for decompiled Java code.
    """
    scan_id = f"apk_{uuid.uuid4().hex[:12]}"
    started_at = time.time()
    reasons: List[str] = []
    risk_score = 0
    work_dir = tempfile.mkdtemp(prefix="phishguard_apk_")

    try:
        apk_file = Path(apk_path)
        if not apk_file.exists():
            return {"scan_id": scan_id, "error": "APK file not found", "risk_level": RISK_SUSPICIOUS}

        # Hash the APK
        with open(apk_path, "rb") as f:
            apk_hash = hashlib.sha256(f.read()).hexdigest()

        # ── Step 1: apktool decode ──────────────────────────────
        apktool_out = os.path.join(work_dir, "apktool_out")
        apktool_cmd = ["apktool", "d", "-f", "-o", apktool_out, apk_path]
        stdout, stderr, rc = _run_cmd(apktool_cmd, timeout=90)

        manifest_text = ""
        permissions: List[str] = []
        package_name = ""

        manifest_path = os.path.join(apktool_out, "AndroidManifest.xml")
        if os.path.exists(manifest_path):
            manifest_text = open(manifest_path).read()
            permissions = _extract_permissions(manifest_text)
            pkg_match = re.search(r'package="([^"]+)"', manifest_text)
            package_name = pkg_match.group(1) if pkg_match else ""

        # ── Step 2: jadx decompile ─────────────────────────────
        jadx_out = os.path.join(work_dir, "jadx_out")
        jadx_cmd = ["jadx", "-d", jadx_out, "--no-res", apk_path]
        stdout2, stderr2, rc2 = _run_cmd(jadx_cmd, timeout=120)

        all_code = ""
        if os.path.exists(jadx_out):
            for java_file in Path(jadx_out).rglob("*.java"):
                try:
                    all_code += java_file.read_text(errors="ignore")
                    if len(all_code) > 2_000_000:  # cap at 2MB
                        break
                except Exception:
                    pass

        # ── Step 3: Analyze findings ────────────────────────────
        high_risk_perms = [p for p in permissions if p in HIGH_RISK_PERMISSIONS]
        hardcoded_urls = _find_hardcoded_urls(all_code + manifest_text)
        hardcoded_ips = _find_hardcoded_ips(all_code)
        suspicious_methods = _find_suspicious_methods(all_code)

        # ── Step 4: VirusTotal hash lookup ──────────────────────
        vt_hash_result = {"available": False, "flagged": 0, "total": 0}
        api_key = getattr(settings, "VIRUSTOTAL_API_KEY", None)
        if api_key:
            try:
                async with httpx.AsyncClient(timeout=10) as client:
                    resp = await client.get(
                        f"https://www.virustotal.com/api/v3/files/{apk_hash}",
                        headers={"x-apikey": api_key},
                    )
                    if resp.status_code == 200:
                        data = resp.json()
                        stats = data.get("data", {}).get("attributes", {}).get("last_analysis_stats", {})
                        vt_hash_result = {
                            "available": True,
                            "flagged": stats.get("malicious", 0),
                            "total": sum(stats.values()),
                        }
            except Exception:
                pass

        # ── Step 5: Risk scoring ────────────────────────────────
        if vt_hash_result["flagged"] > 0:
            risk_score += min(45, vt_hash_result["flagged"] * 4)
            reasons.append(f"VirusTotal: APK flagged by {vt_hash_result['flagged']}/{vt_hash_result['total']} AV engines")

        if high_risk_perms:
            risk_score += min(30, len(high_risk_perms) * 5)
            reasons.append(f"High-risk permissions: {', '.join(high_risk_perms[:5])}")

        if hardcoded_ips:
            risk_score += min(25, len(hardcoded_ips) * 8)
            reasons.append(f"Hardcoded IP addresses found (potential C2): {', '.join(hardcoded_ips[:3])}")

        if suspicious_methods:
            risk_score += min(20, len(suspicious_methods) * 4)
            reasons.append(f"Suspicious API calls: {', '.join(suspicious_methods[:4])}")

        if "READ_SMS" in high_risk_perms or "RECEIVE_SMS" in high_risk_perms:
            risk_score += 15
            reasons.append("SMS read/receive permission — can steal OTPs and messages")

        if "READ_CALL_LOG" in high_risk_perms:
            risk_score += 10
            reasons.append("Call log access — can monitor communication patterns")

        if "BIND_DEVICE_ADMIN" in high_risk_perms:
            risk_score += 20
            reasons.append("Device administrator binding — malware persistence mechanism")

        if "REQUEST_INSTALL_PACKAGES" in high_risk_perms:
            risk_score += 15
            reasons.append("Can silently install additional APKs — dropper behavior")

        # Suspicious package name patterns
        if package_name:
            if re.search(r"com\.(google|android|system|whatsapp|facebook)\.", package_name.lower()):
                if not any(legit in package_name for legit in ["com.google.android", "com.android.vending"]):
                    risk_score += 20
                    reasons.append(f"Package name '{package_name}' impersonates a trusted app")

        risk_score = min(100, risk_score)

        if risk_score >= 65:
            risk_level = RISK_MALICIOUS
            verdict = "MALWARE"
        elif risk_score >= 30:
            risk_level = RISK_SUSPICIOUS
            verdict = "SUSPICIOUS"
        else:
            risk_level = RISK_SAFE
            verdict = "CLEAN"

        return {
            "scan_id": scan_id,
            "input": apk_file.name,
            "input_type": "APK",
            "apk_hash_sha256": apk_hash,
            "package_name": package_name,
            "permissions": permissions,
            "high_risk_permissions": high_risk_perms,
            "hardcoded_urls": hardcoded_urls[:15],
            "hardcoded_ips": hardcoded_ips,
            "suspicious_methods": suspicious_methods,
            "risk_level": risk_level,
            "risk_score": risk_score,
            "reasons": reasons,
            "virustotal": {
                "flagged": vt_hash_result["flagged"],
                "total": vt_hash_result["total"],
                "result": f"{vt_hash_result['flagged']}/{vt_hash_result['total']} AV engines" if vt_hash_result["available"] else "Not found in VT database",
            },
            "verdict": verdict,
            "apktool_available": rc != -2,
            "jadx_available": rc2 != -2,
            "manifest_snippet": manifest_text[:2000],
            "scan_duration_ms": int((time.time() - started_at) * 1000),
        }

    finally:
        shutil.rmtree(work_dir, ignore_errors=True)
