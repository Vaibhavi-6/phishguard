import uuid
from fastapi import APIRouter, HTTPException
from backend.app.models.schemas import AnalyzeResponse, TextAnalyzeRequest, VerdictEnum
from backend.app.services.fusion import fuse_signals, predict_text_probability, predict_url_probability
from backend.app.services.gemini import explain_verdict
from backend.app.services.text_features import extract_text_highlights, extract_urls_from_text
from backend.app.services.url_features import extract_url_features
from backend.app.services.brand_check import check_brand_impersonation
from backend.app.services.blocklist import is_domain_blocklisted

router = APIRouter(prefix="/analyze", tags=["Analysis"])


@router.post("/text", response_model=AnalyzeResponse)
async def analyze_text(payload: TextAnalyzeRequest):
    """Analyzes an SMS or text message for smishing, financial fraud intent, and malicious links."""
    text = payload.text.strip()
    if not text:
        raise HTTPException(status_code=400, detail="Text cannot be empty")

    scan_id = f"scan_{uuid.uuid4().hex[:12]}"

    # 1. Text Model Inference
    text_prob = predict_text_probability(text)

    # 2. Extract Character Highlights for explainability
    highlights = extract_text_highlights(text)

    # 3. Check for any embedded URLs
    embedded_urls = extract_urls_from_text(text)
    url_prob = 0.0
    url_feats = None
    brand_impersonated = None
    blocklist_hit = False

    if embedded_urls:
        first_url = embedded_urls[0]
        url_feats = extract_url_features(first_url)
        url_prob = predict_url_probability(url_feats)
        brand_name, is_brand, _, off_d = check_brand_impersonation(first_url)
        if is_brand:
            brand_impersonated = f"{brand_name} (Official: {off_d})"
        is_blocked, _ = is_domain_blocklisted(first_url)
        blocklist_hit = is_blocked

    # 4. Signal Fusion
    verdict, risk_score, confidence, signals, category = fuse_signals(
        url_prob=url_prob,
        text_prob=text_prob,
        url_features=url_feats,
        safe_browsing_hit=False,
        blocklist_hit=blocklist_hit,
        brand_impersonated=brand_impersonated,
        redirect_count=1,
    )

    # 5. Gemini Explanation
    explanation_data = await explain_verdict(
        target=text,
        verdict=verdict,
        risk_score=risk_score,
        signals=signals,
        brand_impersonated=brand_impersonated,
        lang=payload.lang,
    )

    return AnalyzeResponse(
        scan_id=scan_id,
        verdict=verdict,
        risk_score=risk_score,
        confidence=confidence,
        category=explanation_data.get("category", category),
        signals=signals,
        highlights=highlights,
        explanation=explanation_data.get("explanation", ""),
        advice=explanation_data.get("advice", []),
        redirect_chain=embedded_urls,
        brand_impersonated=brand_impersonated,
        deep_scan_available=len(embedded_urls) > 0 and verdict in (VerdictEnum.SUSPICIOUS, VerdictEnum.DANGEROUS),
    )
