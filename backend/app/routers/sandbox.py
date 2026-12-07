"""
PhishGuard Sandbox API Router
==============================
POST /v1/sandbox/url        → Analyze URL or QR code content in headless browser
POST /v1/sandbox/apk        → Upload APK for static + signature analysis
GET  /v1/sandbox/status     → Check if sandbox tools (playwright, apktool, jadx) are available
"""

import os
import tempfile
import uuid
from pathlib import Path
from typing import Optional

from fastapi import APIRouter, BackgroundTasks, File, Form, HTTPException, UploadFile
from pydantic import BaseModel

from backend.app.services.sandbox import (
    RISK_MALICIOUS, RISK_SAFE, RISK_SUSPICIOUS,
    analyze_apk_sandbox, analyze_url_sandbox,
)

router = APIRouter(prefix="/sandbox", tags=["Sandbox"])

# Temp directory for uploaded APKs
APK_UPLOAD_DIR = Path(tempfile.gettempdir()) / "phishguard_apk_uploads"
APK_UPLOAD_DIR.mkdir(parents=True, exist_ok=True)

# Max APK size: 100MB
MAX_APK_SIZE_BYTES = 100 * 1024 * 1024


# ─────────────────────────────
# Request / Response models
# ─────────────────────────────

class SandboxURLRequest(BaseModel):
    url: str
    source: str = "direct"   # direct, qr, redirect, sms


class SandboxURLResponse(BaseModel):
    scan_id: str
    input: str
    input_type: str
    redirect_chain: list
    final_url: str
    screenshot_b64: Optional[str] = None
    page_title: str = ""
    network_requests: list = []
    has_login_form: bool = False
    has_password_field: bool = False
    auto_download_detected: bool = False
    js_obfuscation_detected: bool = False
    form_actions: list = []
    risk_level: str
    risk_score: int
    reasons: list
    virustotal: dict
    phishtank: dict
    safe_browsing_hit: bool
    verdict: str
    sandbox_error: Optional[str] = None
    scan_duration_ms: int


class SandboxAPKResponse(BaseModel):
    scan_id: str
    input: str
    input_type: str
    apk_hash_sha256: str
    package_name: str = ""
    permissions: list = []
    high_risk_permissions: list = []
    hardcoded_urls: list = []
    hardcoded_ips: list = []
    suspicious_methods: list = []
    risk_level: str
    risk_score: int
    reasons: list
    virustotal: dict
    verdict: str
    apktool_available: bool = False
    jadx_available: bool = False
    manifest_snippet: str = ""
    scan_duration_ms: int


class SandboxStatusResponse(BaseModel):
    playwright_available: bool
    apktool_available: bool
    jadx_available: bool
    virustotal_configured: bool
    phishtank_configured: bool


# ─────────────────────────────
# Routes
# ─────────────────────────────

@router.get("/status", response_model=SandboxStatusResponse)
async def sandbox_status():
    """Check which sandbox analysis tools are available on this backend."""
    import shutil
    try:
        from playwright.async_api import async_playwright
        pw = True
    except ImportError:
        pw = False

    from backend.app.config import settings
    return SandboxStatusResponse(
        playwright_available=pw,
        apktool_available=shutil.which("apktool") is not None,
        jadx_available=shutil.which("jadx") is not None,
        virustotal_configured=bool(getattr(settings, "VIRUSTOTAL_API_KEY", None)),
        phishtank_configured=bool(getattr(settings, "PHISHTANK_API_KEY", None)),
    )


@router.post("/url", response_model=SandboxURLResponse)
async def sandbox_analyze_url(payload: SandboxURLRequest):
    """
    Run a URL or QR-decoded content through the PhishGuard sandbox.
    
    The sandbox:
    - Follows all redirects and logs the full redirect chain
    - Visits the page inside a headless Chromium browser (isolated)
    - Captures screenshot, HTML, form fields, network calls
    - Cross-checks VirusTotal, PhishTank, and Google Safe Browsing
    - Returns a SAFE / SUSPICIOUS / MALICIOUS verdict
    """
    url = payload.url.strip()
    if not url:
        raise HTTPException(status_code=400, detail="URL cannot be empty")

    if not url.startswith(("http://", "https://")):
        url = "https://" + url

    try:
        result = await analyze_url_sandbox(url)
        return SandboxURLResponse(**result)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Sandbox error: {str(e)}")


@router.post("/apk", response_model=SandboxAPKResponse)
async def sandbox_analyze_apk(
    file: UploadFile = File(...),
    background_tasks: BackgroundTasks = None,
):
    """
    Upload an APK file for static sandbox analysis.
    
    The sandbox:
    - Decompiles the APK using apktool (manifest, resources)
    - Decompiles Java code using jadx
    - Extracts permissions, hardcoded IPs, suspicious method calls
    - Checks the APK SHA256 hash against VirusTotal
    - Returns a SAFE / SUSPICIOUS / MALICIOUS verdict with full findings
    
    Max file size: 100MB
    """
    if not file.filename or not file.filename.lower().endswith(".apk"):
        raise HTTPException(status_code=400, detail="Only .apk files are accepted")

    content = await file.read()
    if len(content) > MAX_APK_SIZE_BYTES:
        raise HTTPException(
            status_code=413,
            detail=f"APK file too large. Max size: {MAX_APK_SIZE_BYTES // 1024 // 1024}MB"
        )

    # Save to temp file
    safe_name = f"{uuid.uuid4().hex}.apk"
    apk_path = APK_UPLOAD_DIR / safe_name
    apk_path.write_bytes(content)

    try:
        result = await analyze_apk_sandbox(str(apk_path))
        result["input"] = file.filename  # restore original filename in response
        return SandboxAPKResponse(**result)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"APK analysis error: {str(e)}")
    finally:
        # Clean up uploaded file
        try:
            apk_path.unlink(missing_ok=True)
        except Exception:
            pass


@router.post("/qr")
async def sandbox_analyze_qr(payload: SandboxURLRequest):
    """
    Analyze a QR code's decoded content in the sandbox.
    Accepts the decoded string from a QR scan (URL, text, vCard, etc.)
    If it's a URL, runs it through the full URL sandbox.
    """
    content = payload.url.strip()
    if not content:
        raise HTTPException(status_code=400, detail="QR content cannot be empty")

    # Check if QR content is a URL
    if content.startswith(("http://", "https://", "www.")):
        payload.source = "qr"
        return await sandbox_analyze_url(payload)

    # Non-URL QR (vCard, WiFi credentials, plain text)
    return {
        "scan_id": f"qr_{uuid.uuid4().hex[:12]}",
        "input": content,
        "input_type": "QR_TEXT",
        "redirect_chain": [],
        "final_url": "",
        "risk_level": RISK_SAFE,
        "risk_score": 0,
        "reasons": ["QR content is plain text (not a URL)"],
        "verdict": "CLEAN",
        "content_preview": content[:500],
    }
