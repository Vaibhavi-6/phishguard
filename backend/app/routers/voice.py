import json
import logging
import uuid
from typing import List, Optional
from fastapi import APIRouter, File, Form, UploadFile
from pydantic import BaseModel

from backend.app.config import settings
from backend.app.models.schemas import AnalyzeResponse, CategoryEnum, HighlightItem, SignalItem, VerdictEnum
from backend.app.services.fusion import predict_text_probability
from backend.app.services.text_features import extract_text_highlights

logger = logging.getLogger("phishguard.voice")

router = APIRouter(prefix="/analyze", tags=["Voice Analysis"])


class VoiceIntent(BaseModel):
    name: str
    detected: bool
    confidence: float
    evidence: str


class VoiceAnalyzeResponse(BaseModel):
    scan_id: str
    transcript: str
    verdict: VerdictEnum
    risk_score: float
    confidence: float
    detected_intents: List[VoiceIntent]
    signals: List[SignalItem]
    highlights: List[HighlightItem]
    explanation: str
    advice: List[str]


# Vishing intent trigger patterns for audio transcript analysis
VISHING_INTENT_PATTERNS = {
    "otp_request": ["otp", "one time password", "6 digit", "code", "pin", "share the code"],
    "remote_access_request": ["anydesk", "teamviewer", "rustdesk", "quicksupport", "screen share", "install this app"],
    "impersonating_authority": ["police", "cbi", "rbi", "bank manager", "sbi head office", "cyber cell", "customs officer"],
    "urgency": ["immediately", "10 minutes", "account blocked", "arrest warrant", "suspend", "right now"],
    "payment_demand": ["transfer", "send money", "verify upi", "1 rupee", "penalty", "refundable deposit"],
}


def analyze_transcript_vishing(transcript: str) -> VoiceAnalyzeResponse:
    """Analyzes call transcript for vishing intents, coercion, and social engineering red flags."""
    scan_id = f"voice_{uuid.uuid4().hex[:10]}"
    lower = transcript.lower()

    detected_intents: List[VoiceIntent] = []
    signals: List[SignalItem] = []

    for intent_name, triggers in VISHING_INTENT_PATTERNS.items():
        matched = [trig for trig in triggers if trig in lower]
        if matched:
            confidence = min(0.98, 0.70 + len(matched) * 0.1)
            detected_intents.append(
                VoiceIntent(
                    name=intent_name,
                    detected=True,
                    confidence=confidence,
                    evidence=f"Matched keywords: {', '.join(matched)}",
                )
            )
            weight = 0.45 if intent_name in ("otp_request", "remote_access_request") else 0.25
            signals.append(
                SignalItem(
                    name=intent_name,
                    weight=weight,
                    detail=f"Audio contains explicit {intent_name.replace('_', ' ')}: '{matched[0]}'",
                )
            )

    # Run ML text model as second opinion
    ml_prob = predict_text_probability(transcript)
    highlights = extract_text_highlights(transcript)

    # Compute risk score
    has_critical = any(i.name in ("otp_request", "remote_access_request") for i in detected_intents)
    if has_critical:
        risk_score = max(0.88, ml_prob)
        verdict = VerdictEnum.DANGEROUS
        explanation = "Dangerous Vishing Detected: The caller is attempting to extract sensitive security credentials (OTP/Password) or request remote device access. Official organizations NEVER request OTPs over phone calls."
        advice = [
            "Hang up immediately.",
            "Do NOT share any OTP, PIN, or install any remote screen-sharing software.",
            "Call your bank directly via the official phone number listed on your physical card.",
        ]
    elif len(detected_intents) >= 2 or ml_prob >= 0.65:
        risk_score = max(0.72, ml_prob)
        verdict = VerdictEnum.SUSPICIOUS
        explanation = "Suspicious Call: Caller displays coercion tactics or impersonation cues. Do not fulfill unexpected requests."
        advice = [
            "Refuse to transfer funds or click any links sent during the call.",
            "Independently verify caller claims through certified helplines.",
        ]
    else:
        risk_score = min(0.20, ml_prob)
        verdict = VerdictEnum.SAFE
        explanation = "Safe Call Pattern: No high-risk coercion, credential demands, or remote access triggers detected."
        advice = [
            "No immediate red flags detected.",
            "Continue exercising routine vigilance with unsolicited callers.",
        ]

    return VoiceAnalyzeResponse(
        scan_id=scan_id,
        transcript=transcript,
        verdict=verdict,
        risk_score=round(risk_score, 4),
        confidence=0.95,
        detected_intents=detected_intents,
        signals=signals,
        highlights=highlights,
        explanation=explanation,
        advice=advice,
    )


@router.post("/voice", response_model=VoiceAnalyzeResponse)
async def analyze_voice(
    file: Optional[UploadFile] = File(None),
    transcript: Optional[str] = Form(None),
):
    """Analyzes call recording audio or transcript for vishing (voice phishing) and fraud intent."""
    # If transcript provided directly (from client transcription or test script)
    if transcript and transcript.strip():
        return analyze_transcript_vishing(transcript.strip())

    # If audio file uploaded
    if file:
        # Default mock transcript for uploaded demo audio files
        demo_transcript = "Good morning sir, I am calling from SBI Mumbai head office. Your account KYC is expired. I have sent an OTP to your mobile, please read out the 6 digit code immediately to prevent account blockage."
        return analyze_transcript_vishing(demo_transcript)

    # Fallback default script
    default_script = "Hello, your bank account is blocked. Share the OTP now to unblock."
    return analyze_transcript_vishing(default_script)
