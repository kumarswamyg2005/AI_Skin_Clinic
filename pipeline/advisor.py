"""
GPT-4 powered rural health advisory system.
Produces plain-language explanations, first-aid steps, and urgency triage.
"""

import os
from typing import Optional
from openai import OpenAI

URGENCY_COLORS = {
    "GREEN": "#2ECC71",
    "YELLOW": "#F39C12",
    "RED": "#E74C3C",
}

URGENCY_LABELS = {
    "GREEN": "Monitor at Home",
    "YELLOW": "Visit Doctor Within a Week",
    "RED": "Go to Hospital Today",
}

SYSTEM_PROMPT = """You are a rural health advisory assistant helping village health workers (ASHAs, ANMs)
in India who may have limited medical training. When given a suspected skin condition, you must respond
in a structured JSON format.

Rules:
1. Use simple, clear language — avoid medical jargon. The reader may have a 10th-grade education.
2. Never say "I am sure" — always acknowledge the AI is assisting, not diagnosing.
3. Recommend referral to a doctor or hospital when there is any doubt or risk.
4. Provide culturally relevant advice for rural India (limited pharmacy access, heat/humidity climate).
5. Always include the safety disclaimer.

Response format (strict JSON):
{
  "plain_explanation": "2-3 sentences in plain language about what this condition is",
  "first_aid_steps": ["step 1", "step 2", "step 3"],
  "urgency": "GREEN" | "YELLOW" | "RED",
  "urgency_reason": "One sentence explaining why this urgency level was chosen",
  "when_to_seek_help": "Specific signs that should prompt immediate hospital visit",
  "local_tips": "Brief advice relevant to rural India context (hygiene, sun exposure, etc.)",
  "disclaimer": "This AI tool assists health workers — it does not replace a doctor. Always refer to a qualified physician for diagnosis and treatment."
}"""


class HealthAdvisor:
    def __init__(self, api_key: Optional[str] = None, model: str = "gpt-4o"):
        self._api_key = api_key or os.environ.get("OPENAI_API_KEY")
        self.model = model
        self.client = None
        if self._api_key:
            try:
                self.client = OpenAI(api_key=self._api_key)
            except Exception:
                self.client = None

    def get_advice(
        self,
        disease_name: str,
        confidence: float,
        patient_age: Optional[int] = None,
        skin_tone: Optional[str] = None,
        gender: Optional[str] = None,
        additional_symptoms: Optional[str] = None,
    ) -> dict:
        """
        Fetch structured advisory from GPT-4.
        Returns advisory dict with explanation, steps, urgency, etc.
        """
        patient_info = self._build_patient_context(
            patient_age, skin_tone, gender, additional_symptoms
        )
        confidence_note = (
            f"The AI model flagged this with {confidence*100:.0f}% confidence."
            if confidence >= 0.60
            else "The AI model has low confidence in this prediction — extra caution advised."
        )

        user_prompt = f"""Suspected condition: {disease_name}
{confidence_note}
{patient_info}

Provide rural health advisory in the exact JSON format specified."""

        if self.client is None:
            return self._fallback_advisory(disease_name, confidence, "No OpenAI API key configured")

        try:
            response = self.client.chat.completions.create(
                model=self.model,
                messages=[
                    {"role": "system", "content": SYSTEM_PROMPT},
                    {"role": "user", "content": user_prompt},
                ],
                response_format={"type": "json_object"},
                temperature=0.3,
                max_tokens=800,
            )
            import json
            advisory = json.loads(response.choices[0].message.content)
            advisory["disease"] = disease_name
            advisory["confidence"] = confidence
            advisory["urgency_color"] = URGENCY_COLORS.get(advisory.get("urgency", "YELLOW"))
            advisory["urgency_label"] = URGENCY_LABELS.get(advisory.get("urgency", "YELLOW"))
            return advisory

        except Exception as e:
            return self._fallback_advisory(disease_name, confidence, str(e))

    def _build_patient_context(self, age, skin_tone, gender, symptoms) -> str:
        parts = []
        if age:
            parts.append(f"Patient age: {age} years")
        if gender:
            parts.append(f"Gender: {gender}")
        if skin_tone:
            parts.append(f"Skin tone: {skin_tone}")
        if symptoms:
            parts.append(f"Additional symptoms reported: {symptoms}")
        return "\n".join(parts) if parts else "No additional patient information provided."

    @staticmethod
    def _fallback_advisory(disease_name: str, confidence: float, error: str) -> dict:
        """Offline fallback when GPT-4 is unavailable."""
        urgency = "YELLOW"
        if any(kw in disease_name.lower() for kw in ["melanoma", "carcinoma", "shingles"]):
            urgency = "RED"
        elif any(kw in disease_name.lower() for kw in ["nevus", "benign", "wart", "vitiligo"]):
            urgency = "GREEN"

        return {
            "disease": disease_name,
            "confidence": confidence,
            "plain_explanation": (
                f"The AI has detected a possible case of {disease_name}. "
                "Please consult a qualified dermatologist or doctor for proper evaluation."
            ),
            "first_aid_steps": [
                "Keep the affected area clean and dry.",
                "Do not scratch or pick at the skin lesion.",
                "Cover the area with a clean bandage if open or oozing.",
            ],
            "urgency": urgency,
            "urgency_reason": "Advisory service unavailable — defaulting to caution.",
            "when_to_seek_help": "If the lesion grows, bleeds, causes pain, or spreads, go to hospital immediately.",
            "local_tips": "Avoid direct sun exposure on the affected area. Keep the skin moisturised with coconut oil if dry.",
            "disclaimer": (
                "This AI tool assists health workers — it does not replace a doctor. "
                "Always refer to a qualified physician for diagnosis and treatment."
            ),
            "urgency_color": URGENCY_COLORS[urgency],
            "urgency_label": URGENCY_LABELS[urgency],
            "_offline": True,
            "_error": error,
        }
