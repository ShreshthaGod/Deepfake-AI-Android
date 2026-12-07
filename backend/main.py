import io
import os
from pathlib import Path

import numpy as np
import tensorflow as tf
from fastapi import FastAPI, File, HTTPException, UploadFile
from PIL import Image, UnidentifiedImageError

APP_DIR = Path(__file__).resolve().parent
MODEL_PATH = Path(os.getenv("MODEL_PATH", APP_DIR / "model" / "deepfake_efficientnetb0.keras"))
MAX_UPLOAD_BYTES = 10 * 1024 * 1024
IMAGE_SIZE = (224, 224)

app = FastAPI(title="Deepfake AI API", version="1.0.0")
model = None

@app.on_event("startup")
def load_model():
    global model
    if MODEL_PATH.exists():
        model = tf.keras.models.load_model(MODEL_PATH)
    else:
        print(f"MODEL NOT FOUND: {MODEL_PATH}. /health will report not ready.")

@app.get("/")
def root():
    return {"service": "Deepfake AI API", "status": "running"}

@app.get("/health")
def health():
    return {"status": "ready" if model is not None else "model_missing", "model_loaded": model is not None}

@app.post("/predict")
async def predict(file: UploadFile = File(...)):
    if model is None:
        raise HTTPException(status_code=503, detail="Model is not loaded. Add the trained .keras model file.")
    data = await file.read()
    if not data:
        raise HTTPException(status_code=400, detail="Empty upload.")
    if len(data) > MAX_UPLOAD_BYTES:
        raise HTTPException(status_code=413, detail="Image exceeds 10 MB limit.")
    try:
        image = Image.open(io.BytesIO(data)).convert("RGB").resize(IMAGE_SIZE)
    except (UnidentifiedImageError, OSError):
        raise HTTPException(status_code=400, detail="Unsupported or corrupted image.")
    array = np.asarray(image, dtype=np.float32)
    # Match the preprocessing used when training the supplied EfficientNetB0 model.
    # The report specifies RGB + 224x224; verify scaling/preprocessing against training code.
    batch = np.expand_dims(array, axis=0)
    try:
        output = np.asarray(model.predict(batch, verbose=0)).reshape(-1)
        score_real = float(output[0])
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Inference failed: {exc}")
    score_real = min(1.0, max(0.0, score_real))
    score_fake = 1.0 - score_real
    prediction = "Real" if score_real >= 0.5 else "Fake"
    return {
        "prediction": prediction,
        "model_score": score_real,
        "real_score": score_real,
        "fake_score": score_fake,
        "threshold": 0.5,
        "notice": "Experimental model estimate, not proof of authenticity."
    }
