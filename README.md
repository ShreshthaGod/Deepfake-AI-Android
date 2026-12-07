# Deepfake AI — Android + FastAPI starter

This source project follows the uploaded report: Flutter/Dart Android client, FastAPI API, TensorFlow/Keras EfficientNetB0 model, Pillow/NumPy preprocessing, and Render deployment.

## Important: what is and is not included
- The Flutter Android app source and FastAPI backend are included.
- **The trained EfficientNetB0 model weights are not present in the DOCX**, so no genuine model file is included and the API will report `model_missing` until you add it.
- The report specifies RGB conversion and resize to 224×224, but the exact training-time input scaling/preprocessing must be confirmed from the original training code before relying on predictions.
- This package is source code, not a compiled APK. Flutter/Android build tools are not installed in this workspace, so an APK could not be compiled here.

## 1. Add the trained model
Place your actual trained Keras model at:
`backend/model/deepfake_efficientnetb0.keras`

It must accept a batch of 224×224 RGB images and return one sigmoid output interpreted as the Real-class score, as described in the report. If your saved model uses a different output convention or preprocessing, update `backend/main.py` accordingly.

## 2. Run the API locally
From the `backend` directory:
```bash
python -m venv .venv
# Windows: .venv\Scripts\activate
# macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```
Check `http://127.0.0.1:8000/health`. It should return `model_loaded: true` after the model is added.

## 3. Configure and build Android APK
Install Flutter SDK and Android Studio, then:
```bash
cd flutter_app
flutter create . --platforms=android
flutter pub get
flutter run --dart-define=API_BASE_URL=https://YOUR-RENDER-SERVICE.onrender.com
flutter build apk --release --dart-define=API_BASE_URL=https://YOUR-RENDER-SERVICE.onrender.com
```
APK output: `build/app/outputs/flutter-apk/app-release.apk`

The Android manifest includes INTERNET permission. If `flutter create .` regenerates Android files, verify the app label and INTERNET permission remain present.

## 4. Deploy backend to Render
Create a Render Web Service using the `backend` folder as the root directory, Python runtime, and the included `requirements.txt` and `Procfile`. Add the model file to the deployed service or use a secure model artifact download during deployment. Set `MODEL_PATH` if stored elsewhere. Deploy, then check `/health`.

## API contract
`POST /predict` with multipart form field `file` returns:
```json
{
  "prediction": "Real",
  "model_score": 0.6111,
  "real_score": 0.6111,
  "fake_score": 0.3889,
  "threshold": 0.5,
  "notice": "Experimental model estimate, not proof of authenticity."
}
```

## Limitations
The report records 91.15% test accuracy and 91.09% macro F1 on its evaluated split, but also a false-real prediction for an AI-edited image. Those figures are not guarantees for unseen generators or editing workflows. Treat the app as experimental screening only.

## Build APK automatically with GitHub Actions
1. Extract this ZIP and push the project contents to a GitHub repository.
2. Open the repository's **Actions** tab and select **Build Deepfake AI APK**.
3. Choose **Run workflow** and enter your deployed FastAPI base URL. If the backend is not deployed yet, you can enter a placeholder for a UI-only test build; analysis will not work until a valid API is configured.
4. Download the `deepfake-ai-release-apk` artifact from the completed workflow run. It contains `app-release.apk`.

This workflow compiles the Flutter app in GitHub's hosted Android build environment. It does not supply trained model weights or deploy the backend.
