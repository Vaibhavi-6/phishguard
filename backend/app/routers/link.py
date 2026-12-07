import time
import uuid
from fastapi import APIRouter, HTTPException
from backend.app.config import settings
from backend.app.models.schemas import AnalyzeResponse, LinkAnalyzeRequest, VerdictEnum
from backend.app.services.blocklist import is_domain_blocklisted, add_or_update_blocklist
from backend.app.services.brand_check import check_brand_impersonation
from backend.app.services.domain_intel import trace_redirects, inspect_ssl
from backend.app.services.fusion import fuse_signals, predict_url_probability
from backend.app.services.gemini import explain_verdict
from backend.app.services.safe_browsing import check_safe_browsing
from backend.app.services.url_features import extract_url_features
from urllib.parse import urlparse

router = APIRouter(prefix="/analyze", tags=["Analysis"])


@router.post("/link", response_model=AnalyzeResponse)
async def analyze_link(payload: LinkAnalyzeRequest):
    """Analyzes a URL for phishing risk with lexical features, domain intelligence, brand impersonation, and explainability."""
    url = payload.url.strip()
    if not url:
        raise HTTPException(status_code=400, detail="URL cannot be empty")

    scan_id = f"scan_{uuid.uuid4().hex[:12]}"

    # 1. Normalization & Fast-path Blocklist Check
    if not url.startswith(("http://", "https://")):
        url = "https://" + url

    is_blocked, block_info = is_domain_blocklisted(url)
    brand_name, is_brand_impersonation, brand_reason, official_domain = check_brand_impersonation(url)

    # 2. Extract lexical features & model score
    url_feats = extract_url_features(url)
    url_prob = predict_url_probability(url_feats)

    # 3. Domain intelligence & Redirect chain
    redirect_chain, final_url = await trace_redirects(url)
    parsed_final = urlparse(final_url)
    ssl_info = inspect_ssl(parsed_final.hostname or "") if parsed_final.hostname else {"valid": True}

    # 4. Google Safe Browsing
    sb_result = await check_safe_browsing(final_url)

    # 5. Signal Fusion & Risk Scoring
    verdict, risk_score, confidence, signals, category = fuse_signals(
        url_prob=url_prob,
        text_prob=0.0,
        url_features=url_feats,
        domain_intel={"ssl": ssl_info},
        safe_browsing_hit=sb_result.get("hit", False),
        blocklist_hit=is_blocked,
        brand_impersonated=brand_name if is_brand_impersonation else None,
        redirect_count=len(redirect_chain),
    )

    # Auto-promote to blocklist if confidence and risk score are very high (> 0.90)
    if risk_score >= settings.MODEL_BLOCKLIST_THRESHOLD:
        add_or_update_blocklist(url, source="model", increment_report=False, model_score=risk_score)

    # 6. Plain-language Explanation via Gemini (with 3s fallback)
    brand_context = f"{brand_name} (Official: {official_domain})" if (is_brand_impersonation and brand_name) else None
    explanation_data = await explain_verdict(
        target=url,
        verdict=verdict,
        risk_score=risk_score,
        signals=signals,
        brand_impersonated=brand_context,
        lang=payload.lang,
    )

    # Deep scan is available for Suspicious or Borderline links
    deep_scan_available = verdict in (VerdictEnum.SUSPICIOUS, VerdictEnum.DANGEROUS)

    return AnalyzeResponse(
        scan_id=scan_id,
        verdict=verdict,
        risk_score=risk_score,
        confidence=confidence,
        category=explanation_data.get("category", category),
        signals=signals,
        highlights=[],
        explanation=explanation_data.get("explanation", ""),
        advice=explanation_data.get("advice", []),
        redirect_chain=redirect_chain,
        brand_impersonated=brand_context,
        deep_scan_available=deep_scan_available,
    )
