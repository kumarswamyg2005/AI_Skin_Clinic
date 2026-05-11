# AI Skin Disease Detection — Rural Health Clinic

> AI-powered dermatology assistant for rural health workers and clinics in India.
> EfficientNet-B4 · HAM10000 + ISIC 2019 · 23 skin conditions · Grad-CAM · GPT-4 Advisory · Offline ONNX

---

## Demo Flow

```text
📸 Health worker photographs skin lesion
        ↓
🔍 EfficientNet-B4 (ONNX) classifies in < 1 second
        ↓
🌡  Grad-CAM heatmap highlights AI focus region
        ↓
🤖 GPT-4 generates plain-language advisory + first-aid steps
        ↓
🚦 Urgency triage: GREEN / YELLOW / RED
        ↓
📄 One-tap PDF report with QR code → share via WhatsApp
```

---

## Project Structure

```text
AI_Skin_Clinic/
├── notebooks/
│   └── train.ipynb          # Full EfficientNet-B4 training pipeline
├── pipeline/
│   ├── classifier.py        # ONNX inference + Grad-CAM
│   ├── advisor.py           # GPT-4 rural health advisory
│   └── report_generator.py  # ReportLab PDF builder
├── api/
│   └── main.py              # FastAPI backend (3 endpoints)
├── web/                     # React + Vite + Tailwind web app
│   ├── src/
│   │   ├── App.jsx
│   │   ├── components/      # Header, ImageUploader, ResultsPanel, etc.
│   │   ├── services/        # api.js
│   │   └── hooks/           # useAnalysis.js
│   └── package.json
├── flutter_app/             # Flutter mobile app (Android / iOS)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── screens/         # home, capture, results, report
│   │   ├── services/        # classifier_service.dart, api_service.dart
│   │   └── models/          # analysis_result.dart
│   └── pubspec.yaml
├── assets/models/           # ONNX model + model card go here
├── requirements.txt
├── .env.example
└── README.md
```

---

## Quick Start

### 1 — Install Python dependencies

```bash
pip install -r requirements.txt
```

### 2 — Download the trained model

The pre-trained ONNX model is hosted on Google Drive (too large for GitHub):

**[Download skin_classifier.onnx (67 MB)](https://drive.google.com/file/d/1p47OWp2EmvsZr9uhudkDFUhDPC6NTxYR/view?usp=sharing)**

Place it at:

```text
assets/models/skin_classifier.onnx
flutter_app/assets/models/skin_classifier.onnx   ← for mobile app
```

Or train from scratch — download HAM10000 from Kaggle and run:

```bash
jupyter notebook notebooks/train.ipynb
```

### 3 — Configure environment

```bash
cp .env.example .env
# Edit .env: add your OPENAI_API_KEY
```

### 4 — Run the FastAPI backend

```bash
uvicorn api.main:app --host 0.0.0.0 --port 8000 --reload
```

Swagger docs: [http://localhost:8000/docs](http://localhost:8000/docs)

### 5 — Run the React web app

```bash
cd web
npm install
npm run dev
# Opens at http://localhost:5173
```

### 6 — Build Flutter APK

```bash
cd flutter_app
flutter pub get
flutter build apk --release
```

APK output: `flutter_app/build/app/outputs/flutter-apk/app-release.apk`

---

## API Reference

### `POST /analyze`

Accepts a skin image + optional patient metadata. Returns predictions + Grad-CAM + advisory.

**Form fields:**

| Field | Type | Required |
| ----- | ---- | -------- |
| image | File (JPEG/PNG) | ✅ |
| age | int | ❌ |
| gender | male/female/other | ❌ |
| skin_tone | string | ❌ |
| additional_symptoms | string | ❌ |
| clinic_name | string | ❌ |

**Response:**

```json
{
  "status": "success",
  "analysis": {
    "predictions": [
      { "rank": 1, "disease": "Melanoma", "confidence": 0.89,
        "confidence_pct": "89.0%", "urgency": "RED" }
    ],
    "top_prediction": {},
    "low_confidence": false,
    "gradcam_b64": "<base64 JPEG>"
  },
  "advisory": {
    "plain_explanation": "...",
    "first_aid_steps": ["...", "...", "..."],
    "urgency": "RED",
    "urgency_label": "Go to Hospital Today",
    "urgency_reason": "...",
    "when_to_seek_help": "...",
    "local_tips": "...",
    "disclaimer": "..."
  }
}
```

### `POST /report`

Generates a downloadable PDF report. Returns `application/pdf`.

### `GET /diseases`

Returns info cards for all 23 covered skin conditions.

---

## Safety Features

| Feature | Implementation |
| ------- | -------------- |
| Confidence threshold | If top prediction < 60% → "Unclear — consult dermatologist" |
| Blur detection | Laplacian variance check; rejects blurry images with re-take instructions |
| Image validation | Format check (JPEG/PNG), size limit (20 MB), minimum resolution (100×100 px) |
| Offline fallback advisory | If GPT-4 unavailable, returns pre-written basic guidance |
| Prominent disclaimer | On every screen, every response, every PDF |

---

## Model Card

| Attribute | Value |
| --------- | ----- |
| Architecture | EfficientNet-B4 (fine-tuned) |
| Pre-training | ImageNet |
| Dataset | HAM10000 (10,015 images) + ISIC 2019 |
| Classes | 7 (HAM) / 23 (ISIC extension) |
| Input size | 224 × 224 px |
| Optimizer | AdamW + Cosine LR |
| Class balancing | WeightedRandomSampler + weighted CrossEntropy |
| Explainability | Grad-CAM |
| Export format | ONNX opset 17 |

### Accuracy per Class (HAM10000, example targets)

| Class | F1 Target | AUC-ROC Target |
| ----- | --------- | -------------- |
| Melanocytic Nevus (NV) | ≥ 0.90 | ≥ 0.97 |
| Melanoma (MEL) | ≥ 0.70 | ≥ 0.90 |
| Basal Cell Carcinoma (BCC) | ≥ 0.75 | ≥ 0.93 |
| Actinic Keratosis (AKIEC) | ≥ 0.60 | ≥ 0.88 |
| Benign Keratosis (BKL) | ≥ 0.65 | ≥ 0.88 |
| Dermatofibroma (DF) | ≥ 0.50 | ≥ 0.88 |
| Vascular Lesion (VASC) | ≥ 0.60 | ≥ 0.92 |

*Actual metrics generated in `notebooks/train.ipynb` after training.*

### Known Limitations

- Best accuracy on **dermatoscopy images**; smartphone photographs may reduce performance
- Training data skewed toward **Fitzpatrick skin types I–IV** — darker skin tones may have lower accuracy
- Does not use patient history, body location, or symptom duration
- Not validated on paediatric patients (< 12 years)
- Performance degrades on **blurry or poorly lit** photos

---

## Grad-CAM Examples

The `assets/models/gradcam_samples.png` image (generated during training) shows which skin regions
the model focused on for each disease class. Red/yellow areas = high model attention; blue = low attention.

---

## Ethical Use

1. **Decision support only.** This tool is an assistant for trained health workers — not a standalone diagnostic device.
2. **No patient data stored.** Images and metadata are processed in memory and discarded. No database is written.
3. **Informed use.** Every screen and report carries a mandatory disclaimer.
4. **Regular re-evaluation.** The model should be retrained and validated as new data becomes available.
5. **Equity awareness.** Acknowledge the Fitzpatrick bias when deploying with darker skin tone populations; consider collecting local data for fine-tuning.

---

## Deployment Guide — Android APK

```bash
# 1. Copy trained ONNX model to flutter assets
cp assets/models/skin_classifier.onnx flutter_app/assets/models/

# 2. Set API URL in flutter_app/.env
echo "API_BASE_URL=https://your-server.com" > flutter_app/.env

# 3. Build release APK
cd flutter_app
flutter build apk --release --split-per-abi

# Output APKs (smaller, architecture-specific):
# build/app/outputs/flutter-apk/app-arm64-v8a-release.apk   (~best for modern Android)
# build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk (~older devices)
```

### Deploy FastAPI to a server

```bash
# Using Docker
docker build -t skin-clinic-api .
docker run -p 8000:8000 -e OPENAI_API_KEY=sk-... skin-clinic-api
```

---

## License

MIT License — free for non-commercial healthcare and research use.
For commercial deployment, consult a medical device regulatory expert in your jurisdiction.
# AI_Skin_Clinic
