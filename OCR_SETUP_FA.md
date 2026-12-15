# راه‌اندازی OCR فارسی و انگلیسی

۱. پروژه را کامل از ZIP استخراج کنید.
۲. PowerShell را در پوشه‌ای باز کنید که فایل `pubspec.yaml` در آن قرار دارد.
۳. این دستور را اجرا کنید تا مدل‌های فارسی و انگلیسی در `assets/tessdata` قرار بگیرند:

```powershell
powershell -ExecutionPolicy Bypass -File .\prepare_ocr_models.ps1
```

۴. سپس اجرا کنید:

```powershell
$env:PUB_HOSTED_URL="https://pub.flutter-io.cn"
flutter clean
flutter pub get
flutter run -d chrome
```

برای ساخت APK، همین مدل‌ها باید در پروژه باقی بمانند تا داخل خروجی قرار بگیرند. نسخه وب برای بارگذاری موتور Tesseract.js در اولین استفاده به اینترنت و دسترسی به jsDelivr نیاز دارد.
