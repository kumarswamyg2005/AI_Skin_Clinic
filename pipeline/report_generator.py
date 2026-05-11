"""
PDF report generator for skin disease analysis results.
Uses ReportLab for layout and qrcode for info QR codes.
"""

import io
import base64
import os
from datetime import datetime
from pathlib import Path
from typing import Optional

import qrcode
from PIL import Image as PILImage
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm, mm
from reportlab.platypus import (
    BaseDocTemplate,
    Frame,
    HRFlowable,
    Image,
    PageTemplate,
    Paragraph,
    Spacer,
    Table,
    TableStyle,
)

# ── Colors ────────────────────────────────────────────────────────────────────
BRAND_BLUE = colors.HexColor("#1A73E8")
BRAND_DARK = colors.HexColor("#1A1A2E")
URGENCY_COLORS_HEX = {
    "GREEN": "#2ECC71",
    "YELLOW": "#F39C12",
    "RED": "#E74C3C",
}
URGENCY_BG = {
    "GREEN": colors.HexColor("#D5F5E3"),
    "YELLOW": colors.HexColor("#FDEBD0"),
    "RED": colors.HexColor("#FADBD8"),
}
URGENCY_FG = {
    "GREEN": colors.HexColor("#1E8449"),
    "YELLOW": colors.HexColor("#B7770D"),
    "RED": colors.HexColor("#922B21"),
}

QR_BASE_URL = "https://dermnet.com/diseases/"


# ── Helpers ───────────────────────────────────────────────────────────────────

def _pil_to_reportlab(pil_img: PILImage.Image, max_w_cm: float = 8.0) -> Image:
    buf = io.BytesIO()
    pil_img.save(buf, format="JPEG", quality=85)
    buf.seek(0)
    orig_w, orig_h = pil_img.size
    scale = (max_w_cm * cm) / orig_w
    return Image(buf, width=orig_w * scale, height=orig_h * scale)


def _bytes_to_pil(data: bytes) -> PILImage.Image:
    return PILImage.open(io.BytesIO(data)).convert("RGB")


def _b64_to_pil(b64: str) -> PILImage.Image:
    return _bytes_to_pil(base64.b64decode(b64))


def _make_qr(disease_name: str, size_px: int = 150) -> PILImage.Image:
    slug = disease_name.lower().replace(" ", "-").replace("(", "").replace(")", "")
    url = QR_BASE_URL + slug
    qr = qrcode.QRCode(version=1, box_size=4, border=2)
    qr.add_data(url)
    qr.make(fit=True)
    return qr.make_image(fill_color="black", back_color="white").resize((size_px, size_px))


def _confidence_bar_table(predictions: list) -> Table:
    """Renders a 3-row confidence bar table."""
    rows = [["Condition", "Confidence", "Urgency"]]
    for p in predictions:
        bar_w = max(int(p["confidence"] * 120), 4)
        color_map = {"GREEN": "#2ECC71", "YELLOW": "#F39C12", "RED": "#E74C3C"}
        bar_color = color_map.get(p["urgency"], "#888")
        bar_html = (
            f'<font color="{bar_color}">{"█" * (bar_w // 6)} </font>'
            f'<b>{p["confidence_pct"]}</b>'
        )
        rows.append([
            Paragraph(f'<b>{p["disease"]}</b>', ParagraphStyle("cell", fontSize=9)),
            Paragraph(bar_html, ParagraphStyle("bar", fontSize=9)),
            Paragraph(
                f'<b>{p["urgency"]}</b>',
                ParagraphStyle(
                    "urg",
                    fontSize=9,
                    textColor=URGENCY_FG.get(p["urgency"], colors.grey),
                ),
            ),
        ])

    t = Table(rows, colWidths=[7 * cm, 6 * cm, 3.5 * cm])
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), BRAND_BLUE),
        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
        ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
        ("FONTSIZE", (0, 0), (-1, 0), 9),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#F8F9FA")]),
        ("GRID", (0, 0), (-1, -1), 0.3, colors.HexColor("#DEE2E6")),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("TOPPADDING", (0, 0), (-1, -1), 5),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
        ("LEFTPADDING", (0, 0), (-1, -1), 6),
    ]))
    return t


# ── Report builder ────────────────────────────────────────────────────────────

class ReportGenerator:
    def __init__(self):
        self.styles = getSampleStyleSheet()
        self._define_styles()

    def _define_styles(self):
        self.h1 = ParagraphStyle(
            "h1", fontSize=18, textColor=BRAND_DARK, spaceAfter=4,
            fontName="Helvetica-Bold",
        )
        self.h2 = ParagraphStyle(
            "h2", fontSize=12, textColor=BRAND_BLUE, spaceAfter=3,
            fontName="Helvetica-Bold", spaceBefore=8,
        )
        self.body = ParagraphStyle(
            "body", fontSize=9, leading=13, textColor=colors.HexColor("#333333"),
        )
        self.small = ParagraphStyle(
            "small", fontSize=7.5, textColor=colors.HexColor("#888888"), leading=11,
        )
        self.disclaimer = ParagraphStyle(
            "disclaimer", fontSize=8, textColor=colors.HexColor("#922B21"),
            backColor=colors.HexColor("#FADBD8"), leading=12,
            leftIndent=6, rightIndent=6, spaceBefore=4, spaceAfter=4,
            borderPad=4,
        )

    def generate(
        self,
        analysis_result: dict,
        advisory: dict,
        patient_meta: Optional[dict] = None,
        original_image_bytes: Optional[bytes] = None,
    ) -> bytes:
        """
        Build and return PDF bytes.

        Parameters
        ----------
        analysis_result : output of SkinDiseaseClassifier.analyze()
        advisory        : output of HealthAdvisor.get_advice()
        patient_meta    : dict with age, gender, skin_tone, clinic_name
        original_image_bytes : raw bytes of patient's photo
        """
        buf = io.BytesIO()
        doc = BaseDocTemplate(
            buf,
            pagesize=A4,
            leftMargin=2 * cm,
            rightMargin=2 * cm,
            topMargin=2.5 * cm,
            bottomMargin=2 * cm,
        )

        frame = Frame(
            doc.leftMargin, doc.bottomMargin,
            doc.width, doc.height,
            id="main",
        )

        def _header_footer(canvas, doc):
            canvas.saveState()
            # Header bar
            canvas.setFillColor(BRAND_BLUE)
            canvas.rect(0, A4[1] - 1.5 * cm, A4[0], 1.5 * cm, fill=True, stroke=False)
            canvas.setFillColor(colors.white)
            canvas.setFont("Helvetica-Bold", 11)
            canvas.drawString(2 * cm, A4[1] - 1.0 * cm, "AI Skin Disease Detection Report")
            canvas.setFont("Helvetica", 8)
            canvas.drawRightString(A4[0] - 2 * cm, A4[1] - 1.0 * cm,
                                   f"Generated: {datetime.now().strftime('%d %b %Y %H:%M')}")
            # Footer
            canvas.setFillColor(colors.HexColor("#888888"))
            canvas.setFont("Helvetica", 7)
            canvas.drawString(2 * cm, 1.2 * cm,
                               "CONFIDENTIAL — FOR HEALTH WORKER USE ONLY")
            canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm,
                                   f"Page {doc.page}")
            canvas.restoreState()

        doc.addPageTemplates([PageTemplate(id="main", frames=[frame], onPage=_header_footer)])

        story = self._build_story(analysis_result, advisory, patient_meta, original_image_bytes)
        doc.build(story)
        return buf.getvalue()

    def _build_story(self, result, advisory, meta, orig_bytes):
        story = []
        predictions = result.get("predictions", [])
        top = result.get("top_prediction", {})
        urgency = advisory.get("urgency", "YELLOW")
        gradcam_b64 = result.get("gradcam_b64")

        # ── Title + urgency badge ──────────────────────────────────────────
        story.append(Spacer(1, 0.3 * cm))
        story.append(Paragraph("Skin Disease Analysis Report", self.h1))
        story.append(HRFlowable(width="100%", thickness=1, color=BRAND_BLUE, spaceAfter=8))

        # Urgency badge
        badge_style = ParagraphStyle(
            "badge", fontSize=13, fontName="Helvetica-Bold",
            textColor=URGENCY_FG.get(urgency, colors.grey),
            backColor=URGENCY_BG.get(urgency, colors.white),
            alignment=TA_CENTER, borderPad=8, spaceBefore=4, spaceAfter=8,
        )
        urgency_label = advisory.get("urgency_label", urgency)
        story.append(Paragraph(f"⚑  {urgency_label.upper()}", badge_style))

        # ── Patient info ──────────────────────────────────────────────────
        if meta:
            story.append(Paragraph("Patient Information", self.h2))
            rows = []
            if meta.get("age"):
                rows.append(["Age", str(meta["age"])])
            if meta.get("gender"):
                rows.append(["Gender", meta["gender"].capitalize()])
            if meta.get("skin_tone"):
                rows.append(["Skin Tone", meta["skin_tone"]])
            if meta.get("clinic_name"):
                rows.append(["Health Centre", meta["clinic_name"]])
            if rows:
                t = Table(rows, colWidths=[4 * cm, 12 * cm])
                t.setStyle(TableStyle([
                    ("FONTNAME", (0, 0), (0, -1), "Helvetica-Bold"),
                    ("FONTSIZE", (0, 0), (-1, -1), 9),
                    ("TOPPADDING", (0, 0), (-1, -1), 3),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
                    ("GRID", (0, 0), (-1, -1), 0.3, colors.HexColor("#DEE2E6")),
                ]))
                story.append(t)

        # ── Images: original + Grad-CAM side by side ──────────────────────
        if orig_bytes or gradcam_b64:
            story.append(Paragraph("Photo Analysis", self.h2))
            img_cells = []
            label_cells = []

            if orig_bytes:
                pil_orig = _bytes_to_pil(orig_bytes)
                img_cells.append(_pil_to_reportlab(pil_orig, 7.5))
                label_cells.append(Paragraph("Original Photo", self.small))

            if gradcam_b64:
                import cv2, numpy as np
                pil_cam = _b64_to_pil(gradcam_b64)
                img_cells.append(_pil_to_reportlab(pil_cam, 7.5))
                label_cells.append(Paragraph("Grad-CAM (AI Focus Area)", self.small))

            if len(img_cells) == 2:
                img_table = Table([img_cells, label_cells], colWidths=[8 * cm, 8 * cm])
            else:
                img_table = Table([img_cells, label_cells], colWidths=[8 * cm])

            img_table.setStyle(TableStyle([
                ("ALIGN", (0, 0), (-1, -1), "CENTER"),
                ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                ("TOPPADDING", (0, 0), (-1, -1), 4),
            ]))
            story.append(img_table)
            story.append(Spacer(1, 0.3 * cm))

        # ── Top-3 diagnoses ───────────────────────────────────────────────
        story.append(Paragraph("AI Diagnostic Results", self.h2))
        if result.get("low_confidence"):
            story.append(Paragraph(
                "⚠  Low confidence — results should not be used for diagnosis.",
                ParagraphStyle("warn", fontSize=9, textColor=colors.HexColor("#B7770D"),
                               backColor=colors.HexColor("#FDEBD0"), spaceAfter=6),
            ))
        story.append(_confidence_bar_table(predictions))
        story.append(Spacer(1, 0.4 * cm))

        # ── Advisory ──────────────────────────────────────────────────────
        story.append(Paragraph("Health Advisory", self.h2))
        story.append(Paragraph(advisory.get("plain_explanation", ""), self.body))
        story.append(Spacer(1, 0.2 * cm))

        steps = advisory.get("first_aid_steps", [])
        if steps:
            story.append(Paragraph("<b>First Aid Steps:</b>", self.body))
            for i, step in enumerate(steps, 1):
                story.append(Paragraph(f"  {i}. {step}", self.body))
            story.append(Spacer(1, 0.2 * cm))

        if advisory.get("urgency_reason"):
            story.append(Paragraph(
                f"<b>Urgency rationale:</b> {advisory['urgency_reason']}", self.body
            ))

        if advisory.get("when_to_seek_help"):
            story.append(Paragraph(
                f"<b>Seek immediate help if:</b> {advisory['when_to_seek_help']}", self.body
            ))

        if advisory.get("local_tips"):
            story.append(Paragraph(
                f"<b>Local tips:</b> {advisory['local_tips']}", self.body
            ))

        # ── QR code ───────────────────────────────────────────────────────
        story.append(Spacer(1, 0.4 * cm))
        disease_name = top.get("disease", "skin-disease")
        try:
            qr_img = _make_qr(disease_name)
            qr_rl = _pil_to_reportlab(qr_img, 2.5)
            qr_table = Table(
                [[qr_rl, Paragraph(
                    f"<b>Learn more about {disease_name}</b><br/>"
                    f"<font size=7>Scan QR code or visit dermnet.com</font>",
                    ParagraphStyle("qr_txt", fontSize=9, leading=13)
                )]],
                colWidths=[3 * cm, 12 * cm],
            )
            qr_table.setStyle(TableStyle([
                ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
                ("TOPPADDING", (0, 0), (-1, -1), 4),
            ]))
            story.append(qr_table)
        except Exception:
            pass

        # ── Disclaimer ────────────────────────────────────────────────────
        story.append(Spacer(1, 0.5 * cm))
        story.append(HRFlowable(width="100%", thickness=0.5, color=colors.HexColor("#DEE2E6")))
        story.append(Spacer(1, 0.2 * cm))
        story.append(Paragraph(
            f"⚕  DISCLAIMER: {advisory.get('disclaimer', '')}",
            self.disclaimer,
        ))

        return story
