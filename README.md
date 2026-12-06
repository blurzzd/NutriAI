# NutriAI

**NutriAI** is an independent, local-first, AI-powered iOS calorie and nutrition tracking application built with Swift, SwiftUI, SwiftData, AVFoundation, Charts, and a **Bring Your Own Key (BYOK)** Google Gemini integration.

Snap a photograph of a meal, beverage, snack, or packaged food—NutriAI sends the image directly from your iPhone to Google's Gemini API using **your own personal API key**, returns a structured breakdown of individual food items and estimated nutrition, lets you review and adjust portions, and logs the meal to your local daily food diary.

> **Disclaimer:** AI nutritional values and calculated calorie targets are **estimates**, not medical advice or laboratory nutritional measurements. Always review and adjust detected foods and portions before saving.

---

## Features

- **AI Meal Scanning (Google Gemini BYOK)**
  - Native `AVFoundation` camera capture with framing guidance, flash control, retake, photo confirmation, and optional `PhotosUI` library import.
  - Identifies multiple foods in a single photo, serving sizes, estimated weights, visible ingredients, cooking methods, calories, protein, carbs, fat, fiber, sugar, sodium, and saturated fat.
  - Structured JSON output (`responseMimeType: "application/json"` + `responseSchema`) with automatic total reconciliation and confidence scores.
  - Explicit user review and editing screen before adding any meal to the diary (never auto-saves unverified AI output).
  - Configurable Gemini model selection with dynamic model discovery from Google AI Studio plus custom model ID entry.
- **Complete Food Tracking**
  - **AI Camera Scanning** with optional user context notes (e.g., *"cooked in olive oil"*).
  - **Searchable Food Database**: Bundled 84-item curated USDA reference database (searchable offline by name, brand, ingredient, and category) + optional live search via Open Food Facts public database + Custom Foods + Recent Foods reuse.
  - **Clear Data Source Labeling**: Visually distinguishes `AI Estimate`, `USDA Reference`, `Open Food Facts`, `Custom Food`, and `Manual Entry`.
  - **Manual Food Entry** with option to save reusable Custom Foods.
  - **Meal Categories**: Breakfast, Lunch, Dinner, Snacks, Drinks, and Custom.
  - **Meal Management & History**: Edit meals, proportionally rescale item quantities, duplicate meals, star Frequent Meals for quick reuse, and search complete local history.
- **Daily Nutrition Dashboard**
  - Daily calorie progress ring showing goal, consumed, remaining (`goal - consumed`), completion %, and clear over-goal alerts.
  - Macronutrient rings for Protein, Carbohydrates, and Fat (target, consumed, remaining, %).
  - Configurable Additional Nutrients (Fiber, Sugar, Sodium, Saturated Fat).
  - Dashboard hydration widget with metric/imperial quick-add buttons.
  - Immediate updates whenever meals or water entries are added, edited, or deleted.
- **Personalized Nutrition Goals**
  - Mifflin-St Jeor BMR & TDEE calculation accounting for age, height, weight, optional biological sex, and activity level.
  - Weight loss, maintenance, gain, and custom calorie targets with manual override.
  - Percentage-based and gram-based macronutrient configuration with consistent Atwater calorie verification.
  - Full Metric (`kg`, `cm`, `g`, `ml`) and Imperial (`lb`, `ft/in`, `oz`, `fl oz`) unit support.
- **Water Tracking**
  - Customizable daily water goal, quick-add serving buttons, custom volume entry, removable logs, 7-day Swift Charts history, and automatic calendar-day reset.
- **Weight Tracking & Analytics**
  - Log, edit, and delete weight measurements; view Starting, Current, Target, Total Change, and Weekly Trend calculated strictly from recorded entries (never fabricates or infers missing dates).
  - Swift Charts visualizations for weight progression (with target reference line), 7-day & 30-day calorie intake vs. goal, and average macronutrient distribution.
- **Local-First Architecture & Privacy Controls**
  - No account registration, no developer backend, no analytics or tracking.
  - API key stored exclusively in Apple Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`).
  - Meal photos are discarded immediately after AI analysis unless you explicitly enable **Save Meal Photos in History**.
  - One-tap controls to delete stored meal photos, clear food history, remove the Gemini API key, or reset all application data.
- **Optional Apple Health (HealthKit) Integration**
  - Read-only active energy and latest body weight integration with explicit user permission and graceful degradation when unavailable.

---

## Screenshots

| Onboarding & BYOK Setup | Daily Dashboard | AI Food Scanner & Review | Progress & Charts |
| :---: | :---: | :---: | :---: |
| *Add screenshots after running on device/simulator* | *Add screenshots after running on device/simulator* | *Add screenshots after running on device/simulator* | *Add screenshots after running on device/simulator* |

---

## Architecture

```text
NutriAI/
├── App/
│   ├── NutriAIApp.swift           # SwiftData ModelContainer & app entry point
│   └── AppState.swift             # Observable app coordinator & BYOK state
├── Models/
│   ├── DomainEnums.swift          # Units, categories, goal types, data sources
│   ├── NutritionProfile.swift     # Persisted user profile, goals & preferences
│   ├── MealModels.swift           # MealEntry & FoodItemEntry (cascade SwiftData models)
│   ├── CustomFood.swift           # User-created reusable foods
│   ├── TrackingModels.swift       # WaterEntry & WeightEntry models
│   └── GeminiModels.swift         # Structured JSON DTOs & typed service errors
├── Services/
│   ├── KeychainService.swift      # Apple Keychain storage (KeychainStoring protocol)
│   ├── GeminiService.swift        # Direct Google Gemini REST API client & image preprocessor
│   ├── NutritionCalculator.swift  # Mifflin-St Jeor, macros, daily summary, weight stats, units
│   ├── FoodDatabaseService.swift  # Bundled USDA reference DB + optional Open Food Facts search
│   ├── ImageStorageService.swift  # Opt-in sandboxed local meal photo storage
│   ├── CameraManager.swift        # Native AVFoundation camera session & preview
│   └── HealthKitService.swift     # Optional read-only Apple Health integration
├── DesignSystem/
│   ├── Theme.swift                # Adaptive Light/Dark Botanical Emerald & Slate palette
│   └── Components.swift           # Cards, rings, source/confidence badges, banners
├── Views/
│   ├── Onboarding/                # 4-step guided onboarding + live API key validation
│   ├── Dashboard/                 # Daily calories, macros, micronutrients, hydration, meals
│   ├── Scanner/                   # Camera preview, analysis status, editable review screen
│   ├── Diary/                     # Daily diary, history, detail, editor, manual entry, search
│   ├── Tracking/                  # Water tracking, weight tracking, Swift Charts analytics
│   └── Settings/                  # Gemini BYOK management, goals, privacy & data controls
└── Resources/
    ├── Info.plist                 # Camera, Photo Library, and HealthKit usage descriptions
    ├── foods_database.json        # 84 curated USDA reference food records
    └── Assets.xcassets/           # Original AppIcon & adaptive AccentColor
```

---

## Technology Stack

- **Language & UI**: Swift, SwiftUI (iOS 17.0+, Light & Dark mode)
- **Persistence**: SwiftData (local on-device database)
- **Credential Security**: Apple Keychain (`Security` framework)
- **Camera & Media**: `AVFoundation`, `PhotosUI`
- **Charts**: Apple Swift `Charts`
- **Health (Optional)**: `HealthKit`
- **AI Vision & Structured Output**: Google Gemini REST API (`v1beta`, BYOK)
- **Project Generation & CI**: XcodeGen (`project.yml`), GitHub Actions (`macos-15`)
- **Third-Party Dependencies**: None (100% native Apple frameworks, MIT licensed)

---

## Gemini API Key Setup (BYOK)

NutriAI uses a **Bring Your Own Key (BYOK)** architecture. No developer API key is embedded in the app, and you do not need a NutriAI account.

### How to get your Gemini API key

1. Visit **[Google AI Studio](https://aistudio.google.com/app/apikey)** and sign in with your Google account.
2. Click **Get API key** → **Create API key**.
3. Copy the generated key (starts with `AIza...`).
4. Paste it during NutriAI onboarding—or anytime later in **Settings → Gemini AI Configuration**.
5. Tap **Validate & Save API Key**. NutriAI tests the key directly against Google's API and saves it securely in the iOS Keychain.

### API Usage & Potential Costs

- Requests are sent directly from your iPhone to `https://generativelanguage.googleapis.com/v1beta`.
- Usage counts against **your own Google AI Studio quota**. Depending on your Google AI Studio tier (free tier vs. pay-as-you-go billing), image analysis requests may incur API usage charges from Google.
- You are responsible for monitoring your own Google AI Studio usage, rate limits, and billing settings.
- You can switch models (e.g., `gemini-2.5-flash-lite` for lower cost, `gemini-2.5-flash` for balanced accuracy, `gemini-2.5-pro` for complex dishes) or remove your API key at any time in **Settings → Gemini AI Configuration**.

---

## Food Recognition & Nutritional Estimation Limitations

- A single photograph cannot reliably determine exact food weight, hidden cooking oils, butter, dressings, marinades, sugar content in beverages, or internal fillings.
- Lighting, camera angle, overlapping plates, and mixed dishes reduce visual accuracy.
- NutriAI always labels AI outputs as **`AI Estimate`** and requires your explicit review and confirmation before logging. You can edit food names, quantities, serving units, calories, and every macronutrient before and after saving.
- For packaged items or exact recipes, use **Food Search** (USDA Reference / Open Food Facts) or **Manual Entry**.

---

## Privacy

- **Zero accounts & zero developer servers**: NutriAI operates entirely locally on your iPhone.
- **No analytics or tracking**: No telemetry SDKs, ad frameworks, or usage trackers are included.
- **Direct Gemini transmission**: Only meal photographs you explicitly choose to analyze are transmitted directly from your device to Google's Gemini API using your own API key.
- **Keychain-only secret storage**: Your Gemini API key is never written to `UserDefaults`, plain-text files, logs, or source control, and is transmitted using the `x-goog-api-key` HTTP header rather than URL query parameters.
- **Photo retention off by default**: Scanned photos are discarded immediately after analysis unless you enable **Settings → Privacy & Data Controls → Save Meal Photos in History**.
- **Full deletion controls**: Delete individual meals, delete all stored meal photos, clear all food history, remove your Gemini API key, or reset all local app data anytime from Privacy Settings.

---

## Local Development Instructions (macOS)

### Prerequisites

- macOS with **Xcode 16+** (iOS 17.0+ SDK)
- **XcodeGen** (`brew install xcodegen`)

### Build & Run Locally

```bash
git clone https://github.com/blurzzd/NutriAI.git
cd NutriAI
xcodegen generate
open NutriAI.xcodeproj
```

1. Select the **`NutriAI`** scheme and an iOS Simulator or connected iPhone.
2. Press **Cmd + R** to build and run, or **Cmd + U** to run the `NutriAITests` suite.

---

## GitHub Actions & Unsigned IPA Builds

Every push to `main` and every pull request targeting `main` runs the automated workflow in [`.github/workflows/ios-build.yml`](.github/workflows/ios-build.yml):

1. Generates `NutriAI.xcodeproj` via XcodeGen.
2. Runs the full `NutriAITests` automated test suite on an iOS Simulator.
3. Compiles a Release build for `generic/platform=iOS` with `CODE_SIGNING_ALLOWED=NO` (no Apple Developer certificates, provisioning profiles, or signing secrets required).
4. Packages `Payload/NutriAI.app` into `NutriAI-Unsigned.ipa`, verifies the `.ipa` bundle structure and confirms it is unsigned.
5. Uploads the artifact named **`NutriAI-Unsigned-IPA`**.

### How to Download, Sign, and Sideload the Unsigned IPA

> **Important:** An **unsigned IPA cannot be installed directly** onto a standard, non-jailbroken iPhone. You must sign it using your own Apple ID or Apple Developer certificate with a sideloading tool.

1. Open the repository on GitHub and click the **Actions** tab.
2. Open the latest successful **iOS Build, Test & Unsigned IPA** workflow run.
3. Scroll down to **Artifacts** and download **`NutriAI-Unsigned-IPA`**.
4. Extract the downloaded `.zip` archive to obtain `NutriAI-Unsigned.ipa`.
5. Sign and install `NutriAI-Unsigned.ipa` onto your iPhone using your preferred iOS signing/sideloading tool (such as **AltStore**, **SideStore**, **Sideloadly**, or **Xcode** with your own signing credentials).

---

## Known iOS Limitations

- **Unsigned IPA Sideloading**: Free Apple ID sideloading requires re-signing every 7 days (standard Apple platform restriction) and does not include paid entitlements like HealthKit.
- **Apple Health (HealthKit)**: HealthKit requires the HealthKit capability/entitlement signed with a paid Apple Developer account. In unsigned or free-Apple-ID sideloaded builds, NutriAI gracefully detects unavailability and disables the Apple Health toggle without crashing.
- **iOS Simulator Camera**: Live `AVFoundation` rear-camera capture is unavailable in the iOS Simulator; use the built-in **Photo Library** button in the scanner screen to test Gemini analysis on Simulator.

---

## Troubleshooting

- **"Invalid Gemini API Key"**: Verify you copied the full key from [Google AI Studio](https://aistudio.google.com/app/apikey) with no extra spaces and that the Generative Language API is enabled for that key.
- **"Gemini Rate Limit Reached" (HTTP 429)**: Google AI Studio free tiers enforce per-minute and daily request limits. Wait for the suggested retry window or switch to `gemini-2.5-flash-lite` in **Settings → Gemini AI Configuration**.
- **"Could Not Identify Food Clearly"**: Retake the photo in brighter lighting from slightly above the plate, or add a brief context hint (e.g., *"chicken curry with basmati rice"*) on the photo confirmation screen.
- **Camera permission denied**: Go to **iOS Settings → NutriAI → Camera** and enable camera access, or use **Library** to pick an existing photo.

---

## License

Licensed under the [MIT License](LICENSE). All code uses 100% native Apple frameworks with zero third-party license conflicts.
