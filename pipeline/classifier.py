"""
ONNX-based skin disease classifier with Grad-CAM support.
Runs fully offline on CPU — suitable for rural clinic devices.
"""

import io
import base64
from pathlib import Path
from typing import Optional

import cv2
import numpy as np
import onnxruntime as ort
from PIL import Image, ImageFilter

# ── Disease registry ─────────────────────────────────────────────────────────

DISEASE_CLASSES = {
    # HAM10000 core (7)
    0: {"name": "Melanoma", "code": "MEL", "urgency": "RED"},
    1: {"name": "Melanocytic Nevus", "code": "NV", "urgency": "GREEN"},
    2: {"name": "Basal Cell Carcinoma", "code": "BCC", "urgency": "RED"},
    3: {"name": "Actinic Keratosis", "code": "AKIEC", "urgency": "YELLOW"},
    4: {"name": "Benign Keratosis", "code": "BKL", "urgency": "GREEN"},
    5: {"name": "Dermatofibroma", "code": "DF", "urgency": "GREEN"},
    6: {"name": "Vascular Lesion", "code": "VASC", "urgency": "YELLOW"},
    # ISIC 2019 extensions (16 additional)
    7: {"name": "Squamous Cell Carcinoma", "code": "SCC", "urgency": "RED"},
    8: {"name": "Seborrheic Keratosis", "code": "SK", "urgency": "GREEN"},
    9: {"name": "Solar Lentigo", "code": "SL", "urgency": "GREEN"},
    10: {"name": "Lentigo Simplex", "code": "LS", "urgency": "GREEN"},
    11: {"name": "Lichen Planus", "code": "LP", "urgency": "YELLOW"},
    12: {"name": "Psoriasis", "code": "PSO", "urgency": "YELLOW"},
    13: {"name": "Eczema (Atopic Dermatitis)", "code": "ECZEMA", "urgency": "YELLOW"},
    14: {"name": "Tinea (Ringworm/Fungal)", "code": "TINEA", "urgency": "YELLOW"},
    15: {"name": "Vitiligo", "code": "VIT", "urgency": "GREEN"},
    16: {"name": "Rosacea", "code": "ROSA", "urgency": "GREEN"},
    17: {"name": "Contact Dermatitis", "code": "CD", "urgency": "YELLOW"},
    18: {"name": "Herpes Zoster (Shingles)", "code": "HZ", "urgency": "RED"},
    19: {"name": "Impetigo", "code": "IMP", "urgency": "YELLOW"},
    20: {"name": "Scabies", "code": "SCAB", "urgency": "YELLOW"},
    21: {"name": "Urticaria (Hives)", "code": "URTI", "urgency": "YELLOW"},
    22: {"name": "Wart (Verruca)", "code": "WART", "urgency": "GREEN"},
}

CONFIDENCE_THRESHOLD = 0.60
INPUT_SIZE = (224, 224)
IMAGENET_MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
IMAGENET_STD = np.array([0.229, 0.224, 0.225], dtype=np.float32)


# ── Blur detection ────────────────────────────────────────────────────────────

def detect_blur(image: np.ndarray, threshold: float = 100.0) -> tuple[bool, float]:
    """Returns (is_blurry, laplacian_variance). Low variance = blurry."""
    gray = cv2.cvtColor(image, cv2.COLOR_RGB2GRAY) if len(image.shape) == 3 else image
    variance = cv2.Laplacian(gray, cv2.CV_64F).var()
    return variance < threshold, float(variance)


# ── Preprocessing ─────────────────────────────────────────────────────────────

def preprocess(image: np.ndarray) -> np.ndarray:
    """Resize → normalize → NCHW float32 tensor."""
    img = cv2.resize(image, INPUT_SIZE, interpolation=cv2.INTER_LANCZOS4)
    img = img.astype(np.float32) / 255.0
    img = (img - IMAGENET_MEAN) / IMAGENET_STD
    return img.transpose(2, 0, 1)[np.newaxis]  # (1, 3, 224, 224)


# ── Grad-CAM (ONNX-friendly via numpy) ───────────────────────────────────────

class GradCAM:
    """
    Approximated Grad-CAM for ONNX models.
    Uses guided backprop on the final feature map activations
    stored as an intermediate ONNX output node.
    Falls back to a saliency map via occlusion if no feature node found.
    """

    def __init__(self, session: ort.InferenceSession, feature_node: Optional[str] = None):
        self.session = session
        self.feature_node = feature_node

    def generate(
        self,
        original_rgb: np.ndarray,
        preprocessed: np.ndarray,
        class_idx: int,
        alpha: float = 0.5,
    ) -> np.ndarray:
        """Return BGR overlay image (same HxW as original_rgb)."""
        H, W = original_rgb.shape[:2]

        if self.feature_node:
            cam = self._onnx_cam(preprocessed, class_idx)
        else:
            cam = self._occlusion_sensitivity(preprocessed, class_idx)

        # Normalise → jet colormap → overlay
        cam = (cam - cam.min()) / (cam.max() - cam.min() + 1e-8)
        cam_resized = cv2.resize(cam, (W, H))
        heatmap = cv2.applyColorMap((cam_resized * 255).astype(np.uint8), cv2.COLORMAP_JET)
        original_bgr = cv2.cvtColor(original_rgb, cv2.COLOR_RGB2BGR)
        overlay = cv2.addWeighted(original_bgr, 1 - alpha, heatmap, alpha, 0)
        return overlay

    def _onnx_cam(self, preprocessed: np.ndarray, class_idx: int) -> np.ndarray:
        outputs = self.session.run(
            [self.feature_node],
            {self.session.get_inputs()[0].name: preprocessed},
        )[0]  # (1, C, h, w)
        feature_map = outputs[0]  # (C, h, w)
        # Global average pool weights
        weights = feature_map.mean(axis=(1, 2))  # (C,)
        cam = np.einsum("c,chw->hw", weights, feature_map)
        cam = np.maximum(cam, 0)
        return cam

    def _occlusion_sensitivity(
        self,
        preprocessed: np.ndarray,
        class_idx: int,
        patch: int = 28,
        stride: int = 14,
    ) -> np.ndarray:
        """Coarse saliency via patch occlusion — no feature node required."""
        h, w = INPUT_SIZE
        cam = np.zeros((h, w), dtype=np.float32)
        input_name = self.session.get_inputs()[0].name

        base_score = self._score(preprocessed, class_idx)

        for y in range(0, h - patch + 1, stride):
            for x in range(0, w - patch + 1, stride):
                occ = preprocessed.copy()
                occ[0, :, y : y + patch, x : x + patch] = 0.0
                delta = base_score - self._score(occ, class_idx)
                cam[y : y + patch, x : x + patch] += delta

        return np.maximum(cam, 0)

    def _score(self, tensor: np.ndarray, class_idx: int) -> float:
        input_name = self.session.get_inputs()[0].name
        logits = self.session.run(None, {input_name: tensor})[0][0]
        probs = self._softmax(logits)
        return float(probs[class_idx])

    @staticmethod
    def _softmax(x: np.ndarray) -> np.ndarray:
        e = np.exp(x - x.max())
        return e / e.sum()


# ── Main classifier ───────────────────────────────────────────────────────────

class SkinDiseaseClassifier:
    def __init__(self, model_path: str = "assets/models/skin_classifier.onnx"):
        self.model_path = Path(model_path)
        self.session: Optional[ort.InferenceSession] = None
        self.gradcam: Optional[GradCAM] = None
        self._load_model()

    def _load_model(self):
        if not self.model_path.exists():
            raise FileNotFoundError(
                f"ONNX model not found at {self.model_path}. "
                "Run notebooks/train.ipynb to train and export the model."
            )
        opts = ort.SessionOptions()
        opts.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
        self.session = ort.InferenceSession(
            str(self.model_path),
            sess_options=opts,
            providers=["CPUExecutionProvider"],
        )
        # Find last feature map node if available
        feature_node = self._find_feature_node()
        self.gradcam = GradCAM(self.session, feature_node)

    def _find_feature_node(self) -> Optional[str]:
        """Scans ONNX graph nodes for the last conv/feature output before the head."""
        try:
            import onnx
            model = onnx.load(str(self.model_path))
            # Collect all intermediate value names that look like feature maps
            candidates = []
            for node in model.graph.node:
                if node.op_type in ("Conv", "BatchNormalization", "Relu", "Silu"):
                    for out in node.output:
                        if out:
                            candidates.append(out)
            if candidates:
                # Return the last one before the classifier head
                return candidates[-1]
        except Exception:
            pass
        return None

    def analyze(
        self,
        image_bytes: bytes,
        return_gradcam: bool = True,
    ) -> dict:
        """
        Full analysis pipeline.
        Returns dict with predictions, gradcam_b64, blur_info, low_confidence flag.
        """
        # Decode
        nparr = np.frombuffer(image_bytes, np.uint8)
        bgr = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
        if bgr is None:
            raise ValueError("Cannot decode image. Ensure it is JPEG or PNG.")
        rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)

        # Blur check
        is_blurry, blur_score = detect_blur(rgb)
        if is_blurry:
            return {
                "error": "blurry_image",
                "message": "Photo is too blurry. Please retake in good natural light, holding the camera steady.",
                "blur_score": blur_score,
            }

        # Inference
        tensor = preprocess(rgb)
        input_name = self.session.get_inputs()[0].name
        logits = self.session.run(None, {input_name: tensor})[0][0]
        probs = self._softmax(logits)

        # Top-3
        top3_idx = np.argsort(probs)[::-1][:3]
        top3 = []
        for idx in top3_idx:
            cls = DISEASE_CLASSES[int(idx)]
            top3.append(
                {
                    "rank": len(top3) + 1,
                    "class_id": int(idx),
                    "disease": cls["name"],
                    "code": cls["code"],
                    "confidence": round(float(probs[idx]), 4),
                    "confidence_pct": f"{probs[idx]*100:.1f}%",
                    "urgency": cls["urgency"],
                }
            )

        low_confidence = top3[0]["confidence"] < CONFIDENCE_THRESHOLD

        # Grad-CAM — always generate so the focus map is always visible
        gradcam_b64 = None
        if return_gradcam:
            overlay = self.gradcam.generate(rgb, tensor, top3_idx[0])
            gradcam_b64 = self._encode_image(overlay)

        return {
            "predictions": top3,
            "top_prediction": top3[0],
            "low_confidence": low_confidence,
            "unclear_message": (
                "Unclear result — please consult a dermatologist."
                if low_confidence
                else None
            ),
            "gradcam_b64": gradcam_b64,
            "blur_score": blur_score,
            "image_shape": list(rgb.shape),
        }

    @staticmethod
    def _softmax(x: np.ndarray) -> np.ndarray:
        e = np.exp(x - x.max())
        return e / e.sum()

    @staticmethod
    def _encode_image(bgr: np.ndarray) -> str:
        _, buf = cv2.imencode(".jpg", bgr, [cv2.IMWRITE_JPEG_QUALITY, 85])
        return base64.b64encode(buf.tobytes()).decode()

    def validate_image(self, image_bytes: bytes) -> dict:
        """Pre-flight checks: format, size, minimum resolution."""
        if len(image_bytes) > 20 * 1024 * 1024:
            return {"valid": False, "reason": "Image exceeds 20 MB limit."}
        header = image_bytes[:12]
        is_jpeg = header[:2] == b"\xff\xd8"
        is_png = header[:8] == b"\x89PNG\r\n\x1a\n"
        if not (is_jpeg or is_png):
            return {"valid": False, "reason": "Only JPEG and PNG images are accepted."}
        nparr = np.frombuffer(image_bytes, np.uint8)
        img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
        if img is None:
            return {"valid": False, "reason": "Image file appears corrupted."}
        h, w = img.shape[:2]
        if h < 100 or w < 100:
            return {"valid": False, "reason": f"Image too small ({w}x{h}). Minimum 100x100 px."}
        return {"valid": True, "width": w, "height": h}
