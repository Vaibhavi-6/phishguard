import asyncio
import hashlib
import json
import logging
from typing import Any, Dict, List, Optional
import google.generativeai as genai

from backend.app.config import settings
from backend.app.models.schemas import CategoryEnum, HighlightItem, SignalItem, VerdictEnum
from backend.app.services.redact import redact_pii

logger = logging.getLogger("phishguard.gemini")

# Explanation cache by input_hash
_EXPLANATION_CACHE: Dict[str, Dict[str, Any]] = {}

# Configure Gemini if API key is present
if settings.GEMINI_API_KEY:
    genai.configure(api_key=settings.GEMINI_API_KEY)


def get_cache_key(target: str, lang: str, verdict: str) -> str:
    key_str = f"{target.strip()}:{lang}:{verdict}"
    return hashlib.sha256(key_str.encode("utf-8")).hexdigest()


def generate_template_explanation(
    target: str,
    verdict: VerdictEnum,
    signals: List[SignalItem],
    brand_impersonated: Optional[str] = None,
    lang: str = "en",
) -> Dict[str, Any]:
    """Generates instant, deterministic explanation and actionable advice when Gemini is unavailable or timed out."""
    is_hindi = lang.startswith("hi")

    if verdict == VerdictEnum.SAFE:
        if is_hindi:
            explanation = "यह लिंक सुरक्षित प्रतीत होता है। आधिकारिक डोमेन पैटर्न और सुरक्षा प्रमाण पत्र वैध पाए गए हैं।"
            advice = ["सामान्य रूप से आगे बढ़ें।", "हमेशा सुनिश्चित करें कि ब्राउज़र में पैडलॉक (लॉक) आइकन दिखाई दे।"]
        else:
            explanation = "This link appears legitimate. Domain verification and security indicators match trusted sources."
            advice = ["Safe to proceed.", "Always verify the address bar matches the intended website."]
    elif verdict == VerdictEnum.DANGEROUS:
        signal_reasons = ", ".join(s.detail for s in signals[:2]) if signals else "deceptive domain characteristics"
        if is_hindi:
            explanation = f"चेतावनी! यह एक खतरनाक फ़िशिंग प्रयास है। {brand_impersonated or 'संस्था'} का रूप बनाकर आपके बैंक/खाते का डेटा चुराने का प्रयास किया जा रहा है ({signal_reasons})।"
            advice = [
                "अपना पासवर्ड, पिन या ओटीपी किसी के साथ साझा न करें।",
                "इस लिंक पर कोई भी जानकारी दर्ज न करें।",
                "आधिकारिक बैंक शाखा या उनके प्रमाणित मोबाइल ऐप से संपर्क करें।"
            ]
        else:
            brand_mention = f"pretending to be {brand_impersonated}" if brand_impersonated else "posing as an authorized service"
            explanation = f"Critical Risk: This link is a confirmed phishing threat {brand_mention}. Identified red flags: {signal_reasons}."
            advice = [
                "Do NOT enter your password, PIN, or OTP.",
                "Do NOT download any apps or attachments from this page.",
                "Verify directly through the company's verified app or helpline."
            ]
    else:  # SUSPICIOUS
        if is_hindi:
            explanation = "यह लिंक संदिग्ध है। इसमें कुछ असामान्य पैटर्न और नए डोमेन के लक्षण हैं जो फ़िशिंग में उपयोग किए जाते हैं।"
            advice = [
                "अतिरिक्त सावधानी बरतें और डीप स्कैन का उपयोग करें।",
                "अनपेक्षित लिंक पर संवेदनशील वित्तीय जानकारी न भरें।"
            ]
        else:
            explanation = "Caution advised: This link exhibits suspicious anomalies (e.g. unverified registrar or high-risk domain patterns)."
            advice = [
                "Perform Deep Scan before interacting with this site.",
                "Never provide payment details on unverified web pages."
            ]

    return {
        "explanation": explanation,
        "advice": advice,
        "category": CategoryEnum.BANK_KYC if brand_impersonated else CategoryEnum.OTHER,
    }


async def explain_verdict(
    target: str,
    verdict: VerdictEnum,
    risk_score: float,
    signals: List[SignalItem],
    brand_impersonated: Optional[str] = None,
    lang: str = "en",
) -> Dict[str, Any]:
    """Provides plain-language explainability and advice via Gemini with strict PII redaction and 3-second fallback."""
    # 1. Check local cache
    cache_key = get_cache_key(target, lang, verdict.value)
    if cache_key in _EXPLANATION_CACHE:
        logger.debug("Returning cached explanation for key %s", cache_key[:8])
        return _EXPLANATION_CACHE[cache_key]

    # 2. Redact all PII before sending to any external API
    redacted_target = redact_pii(target)

    # 3. If no API key configured, use template fallback immediately
    if not settings.GEMINI_API_KEY:
        fallback = generate_template_explanation(redacted_target, verdict, signals, brand_impersonated, lang)
        _EXPLANATION_CACHE[cache_key] = fallback
        return fallback

    # 4. Attempt Gemini call with 3-second timeout
    signals_summary = [f"{s.name}: {s.detail}" for s in signals]
    prompt = f"""
You are PhishGuard, a cybersecurity defense assistant. Explain why this input received the following verdict in a calm, concise, and non-alarmist manner.
Language requested: {lang} (if 'hi', respond in clear Hindi; if 'en', respond in concise English).

Verdict: {verdict.value} (Risk Score: {risk_score:.2f})
Target (Redacted): {redacted_target}
Brand Impersonation Flag: {brand_impersonated or 'None'}
Detected Technical Signals:
{json.dumps(signals_summary, indent=2)}

Respond with JSON adhering to this schema:
{{
  "explanation": "2-3 sentences explaining concretely why it is safe, suspicious, or dangerous.",
  "advice": ["Actionable step 1", "Actionable step 2"],
  "category": "bank_kyc | upi_collect | delivery | prize | job | tech_support | other"
}}
"""

    async def _call_gemini() -> Dict[str, Any]:
        last_error = None
        for model_name in ["gemini-3.8-flash"]:
            try:
                model = genai.GenerativeModel(model_name)
                loop = asyncio.get_running_loop()
                response = await loop.run_in_executor(
                    None,
                    lambda: model.generate_content(
                        prompt,
                        generation_config={"response_mime_type": "application/json"},
                    ),
                )
                content = response.text
                return json.loads(content)
            except Exception as e:
                last_error = e
                continue
        raise last_error or Exception("No Gemini models available")


    try:
        result = await asyncio.wait_for(_call_gemini(), timeout=settings.GEMINI_TIMEOUT_SECONDS)
        parsed_category = CategoryEnum.OTHER
        try:
            parsed_category = CategoryEnum(result.get("category", "other"))
        except ValueError:
            pass

        output = {
            "explanation": result.get("explanation", ""),
            "advice": result.get("advice", []),
            "category": parsed_category,
        }
        _EXPLANATION_CACHE[cache_key] = output
        return output
    except Exception as e:
        logger.warning("Gemini explanation failed or timed out: %s. Using template fallback.", e)
        fallback = generate_template_explanation(redacted_target, verdict, signals, brand_impersonated, lang)
        _EXPLANATION_CACHE[cache_key] = fallback
        return fallback
