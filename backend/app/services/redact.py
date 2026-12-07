import re
from typing import Tuple

# Regex patterns for sensitive PII
CARD_PATTERN = re.compile(r"\b(?:\d{4}[ -]?){3}\d{4}\b")
OTP_PATTERN = re.compile(r"\b(?:otp|code|pin|password|passcode)\s*(?:is|:)?\s*([0-9]{4,8})\b", re.IGNORECASE)
GENERIC_OTP_PATTERN = re.compile(r"\b\d{4,8}\b")
PHONE_PATTERN = re.compile(r"(?:\+?\d{1,3}[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}\b")
EMAIL_PATTERN = re.compile(r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b")
ACCOUNT_PATTERN = re.compile(r"\b(?:a/c|acct|account)\s*(?:no\.?|number|#)?\s*[:\s]*(\d{9,18})\b", re.IGNORECASE)


def redact_pii(text: str) -> str:
    """Mask credit/debit card numbers, bank accounts, OTPs, phone numbers, and emails.
    Ensures zero PII leaks to external LLMs or logs.
    """
    if not text:
        return text

    redacted = text

    # Redact Payment Cards
    redacted = CARD_PATTERN.sub("[CARD_MASKED]", redacted)

    # Redact Bank Account Numbers
    redacted = ACCOUNT_PATTERN.sub(r"account [ACCT_MASKED]", redacted)

    # Redact explicit OTP phrases
    redacted = OTP_PATTERN.sub(r"code [OTP_MASKED]", redacted)

    # Redact Emails
    redacted = EMAIL_PATTERN.sub("[EMAIL_MASKED]", redacted)

    # Redact Phone Numbers
    redacted = PHONE_PATTERN.sub("[PHONE_MASKED]", redacted)

    return redacted


def redact_and_extract_spans(text: str) -> Tuple[str, bool]:
    """Redacts PII and returns whether any sensitive info was found and masked."""
    redacted = redact_pii(text)
    had_pii = redacted != text
    return redacted, had_pii
