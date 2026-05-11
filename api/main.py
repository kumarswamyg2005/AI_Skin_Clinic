"""
FastAPI backend for AI Skin Disease Detection.
Endpoints: POST /analyze, POST /report, GET /diseases
"""

import io
import json
import os
from typing import Annotated, Optional

from fastapi import FastAPI, File, Form, HTTPException, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response, StreamingResponse
from pydantic import BaseModel, Field

# Resolve project root so imports work regardless of cwd
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent.parent))

from pipeline.classifier import SkinDiseaseClassifier, DISEASE_CLASSES
from pipeline.advisor import HealthAdvisor
from pipeline.report_generator import ReportGenerator

# ── App setup ─────────────────────────────────────────────────────────────────

app = FastAPI(
    title="AI Skin Disease Detection API",
    description=(
        "Dermatology AI assistant for rural health workers. "
        "Powered by EfficientNet-B4 (ONNX) + GPT-4 advisory."
    ),
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Lazy-loaded singletons ────────────────────────────────────────────────────

_classifier: Optional[SkinDiseaseClassifier] = None
_advisor: Optional[HealthAdvisor] = None
_report_gen: Optional[ReportGenerator] = None

MODEL_PATH = os.environ.get(
    "SKIN_MODEL_PATH",
    str(Path(__file__).parent.parent / "assets" / "models" / "skin_classifier.onnx"),
)


def get_classifier() -> SkinDiseaseClassifier:
    global _classifier
    if _classifier is None:
        _classifier = SkinDiseaseClassifier(MODEL_PATH)
    return _classifier


def get_advisor() -> HealthAdvisor:
    global _advisor
    if _advisor is None:
        _advisor = HealthAdvisor()
    return _advisor


def get_report_gen() -> ReportGenerator:
    global _report_gen
    if _report_gen is None:
        _report_gen = ReportGenerator()
    return _report_gen


# ── Schemas ────────────────────────────────────────────────────────────────────

class AnalysisRequest(BaseModel):
    age: Optional[int] = Field(None, ge=0, le=120, description="Patient age in years")
    gender: Optional[str] = Field(None, pattern="^(male|female|other)$")
    skin_tone: Optional[str] = Field(None, description="Fitzpatrick scale I-VI or descriptive")
    additional_symptoms: Optional[str] = Field(None, max_length=500)
    clinic_name: Optional[str] = Field(None, max_length=100)


class ReportRequest(BaseModel):
    analysis_result: dict
    advisory: dict
    patient_meta: Optional[dict] = None


# ── Endpoints ─────────────────────────────────────────────────────────────────

@app.get("/", tags=["Health"])
async def root():
    return {
        "service": "AI Skin Disease Detection API",
        "version": "1.0.0",
        "disclaimer": "This tool assists health workers — it does not replace a doctor.",
    }


@app.get("/health", tags=["Health"])
async def health_check():
    return {"status": "ok"}


@app.get("/diseases", tags=["Information"])
async def get_diseases():
    """Return info cards for all covered skin conditions."""
    diseases = []
    for class_id, info in DISEASE_CLASSES.items():
        diseases.append({
            "class_id": class_id,
            "name": info["name"],
            "code": info["code"],
            "urgency_default": info["urgency"],
            "urgency_color": {"GREEN": "#2ECC71", "YELLOW": "#F39C12", "RED": "#E74C3C"}[info["urgency"]],
            "info_url": f"https://dermnet.com/diseases/{info['name'].lower().replace(' ', '-')}",
        })
    return {"total": len(diseases), "diseases": diseases}


@app.post("/analyze", tags=["Analysis"])
async def analyze_image(
    image: UploadFile = File(..., description="Skin photo (JPEG or PNG, max 20MB)"),
    age: Optional[int] = Form(None),
    gender: Optional[str] = Form(None),
    skin_tone: Optional[str] = Form(None),
    additional_symptoms: Optional[str] = Form(None),
    clinic_name: Optional[str] = Form(None),
):
    """
    Analyze a skin image.
    Returns top-3 predictions, Grad-CAM heatmap (base64), and GPT-4 advisory.
    Rejects blurry or low-quality images with actionable instructions.
    """
    # Read & validate
    image_bytes = await image.read()
    clf = get_classifier()
    validation = clf.validate_image(image_bytes)
    if not validation["valid"]:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail={"error": "invalid_image", "message": validation["reason"]},
        )

    # Classify
    result = clf.analyze(image_bytes, return_gradcam=True)
    if "error" in result:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=result,
        )

    # Advisory
    top = result["top_prediction"]
    advisor = get_advisor()
    advisory = advisor.get_advice(
        disease_name=top["disease"],
        confidence=top["confidence"],
        patient_age=age,
        skin_tone=skin_tone,
        gender=gender,
        additional_symptoms=additional_symptoms,
    )

    return {
        "status": "success",
        "disclaimer": "This AI tool assists health workers — it does not replace a doctor.",
        "analysis": result,
        "advisory": advisory,
        "patient_meta": {
            "age": age,
            "gender": gender,
            "skin_tone": skin_tone,
            "clinic_name": clinic_name,
        },
    }


@app.post("/report", tags=["Report"])
async def generate_report(
    image: Optional[UploadFile] = File(None, description="Original patient photo (optional)"),
    analysis_json: str = Form(..., description="JSON string of analysis_result"),
    advisory_json: str = Form(..., description="JSON string of advisory"),
    patient_meta_json: Optional[str] = Form(None),
):
    """
    Generate a downloadable PDF report.
    Returns application/pdf binary.
    """
    try:
        analysis_result = json.loads(analysis_json)
        advisory = json.loads(advisory_json)
        patient_meta = json.loads(patient_meta_json) if patient_meta_json else None
    except json.JSONDecodeError as e:
        raise HTTPException(status_code=400, detail=f"Invalid JSON input: {e}")

    orig_bytes = None
    if image:
        orig_bytes = await image.read()

    gen = get_report_gen()
    pdf_bytes = gen.generate(
        analysis_result=analysis_result,
        advisory=advisory,
        patient_meta=patient_meta,
        original_image_bytes=orig_bytes,
    )

    disease_name = (
        analysis_result.get("top_prediction", {}).get("disease", "skin-report")
        .lower().replace(" ", "_")
    )
    filename = f"skin_report_{disease_name}_{__import__('datetime').datetime.now().strftime('%Y%m%d_%H%M%S')}.pdf"

    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


# ── Run (dev) ─────────────────────────────────────────────────────────────────

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "api.main:app",
        host="0.0.0.0",
        port=8000,
        reload=True,
        log_level="info",
    )
