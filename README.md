# AI Chatbot for macOS

Open `AI CHATBOT Ask AI BOT.xcodeproj` in Xcode and run the `AI CHATBOT: Ask AI BOT` scheme on macOS 26 or later.

## Structure

- `DavAIChatBot/MVVM/App`: app entry point, global state, configuration, and app-level errors.
- `DavAIChatBot/MVVM/Models`: plain domain and persistence models.
- `DavAIChatBot/MVVM/ViewModels`: feature presentation state and user-intent handling.
- `DavAIChatBot/MVVM/Services`: API, Firebase, PDF, OCR, scanner, and notification integrations.
- `DavAIChatBot/MVVM/Views/Screens`: feature screens.
- `DavAIChatBot/MVVM/Views/Onboarding`: onboarding flow screens.
- `DavAIChatBot/MVVM/Views/Navigation`: app shell and sidebar navigation.
- `DavAIChatBot/MVVM/Views/Components`: reusable SwiftUI components and platform bridges.
- `DavAIChatBot/MVVM/Views/Theme`: shared colors, gradients, and background styling.
- `DavAIChatBot/Resources`: asset catalogs and bundled configuration files.
- `DavAIChatBot/Documentation`: MVVM architecture and product notes.

- `AppState` owns navigation, onboarding choices, preferences, and on-device usage totals.
- Views render state and call their ViewModels. Shared buttons, cards, and the robot mark keep the design consistent.
- `ChatViewModel`, `CoinScannerViewModel`, `PDFScannerViewModel`, `ToolsViewModel`, `HistoryViewModel`, `SettingsViewModel`, and `VoiceChatViewModel` own feature state.
- Services handle OpenAI requests, Firebase Realtime Database sync, PDFKit, Vision OCR, camera capture, and notifications.

## Firebase setup

For a fresh clone, download your macOS app's `GoogleService-Info.plist` from the Firebase Console and place it in `DavAIChatBot/Resources/`. This file contains an API key and is excluded from Git. The existing database URL is reused. History uses Firebase Anonymous Authentication and the private Realtime Database path `users/$uid/history`. Anonymous sign-in is enabled in the Firebase Console. Refresh tokens are stored in the macOS Keychain. History is also saved locally so it remains available without a connection. Firebase REST events update it while the app is open.

The included `firebase.database.rules.json` allows each authenticated user to access only their own history. Legacy API key paths are closed to client reads and writes.

## AI backend setup

The app authenticates with Firebase and sends AI requests to the Cloudflare Worker at the public address in `AppConfiguration.swift`. The Worker verifies Firebase ID tokens, enforces D1 request quotas, and calls OpenAI with `MyOPenAiAPi` from a Cloudflare Secret. Firebase Cloud Functions and Blaze are not needed for AI requests. OpenAI usage is billed to the configured OpenAI account.

For the Firebase project `ai-chatbot-ask-ai-bot` and the `ai-chatbot-proxy` Cloudflare Worker:

1. Enable Anonymous sign-in in Firebase Authentication.
2. Put a fresh OpenAI key in the Worker's **Production Secret** named `MyOPenAiAPi`. Do not add it to source code, the bundled plist, or Firebase Realtime Database.
3. Keep the database rules consistent with `firebase.database.rules.json` and close any legacy client-readable key path in the deployed rules.
4. Bind the D1 database `ai-chatbot-quotas` as `QUOTAS` and create `usage (key TEXT PRIMARY KEY, count INTEGER NOT NULL DEFAULT 0)` if setting up a new Cloudflare account. The current Worker already has this binding and table.
5. In Settings, check the AI tools status, then test the tools you plan to release.

Settings checks access to the chat, coin, image, transcription and speech models, plus D1 quota storage. This read-only check does not generate an answer or prove that every operation succeeds; test each tool's actual response before release. Cloudflare Secret rotation does not require a new app build. Existing `functions/` files are unused by this client flow.

## Data and feature notes

- Chat, coin identification, translation, summaries, grammar fixes, and PDF questions call the real AI API. Errors appear in the relevant screen; no sample answers are used.
- Coin photos and extracted PDF text are sent to the AI API for the requested feature. PDF OCR and image-to-text recognition run on the Mac.
- PDF Converter makes a multipage PDF from images and extracts selectable text from a PDF. PDF Scanner also applies OCR to image-only pages.
- Saved activity syncs through Firebase when authentication and rules are configured. Anonymous accounts are tied to one installation; account-based cross-device sync would require an account sign-in flow.
- Plans uses StoreKit products and verified Pro entitlements. Real App Store prices become available after the configured products exist and are available to the account/storefront.

## Pro subscriptions

`DavAIChatBot/MVVM/App/AppConfiguration.swift` is the only product ID configuration point. Add or replace IDs in `proProductIDs`. Create each one as an **auto-renewable subscription in the same subscription group** in App Store Connect:

- `com.Sajjad.project.AIChatBot.pro.monthly`
- `com.Sajjad.project.AIChatBot.pro.yearly`

The app loads localized names, prices and billing periods from StoreKit. No price is hardcoded. Purchase, pending approval, restore, renewal, refund/revocation, grace-period entitlements and expiry refresh use StoreKit 2. Access is granted only for verified subscriptions matching an ID in `proProductIDs`.

Pro includes Coin Scanner, PDF Scanner/AI questions, Summarizer, Translator, Grammar Fixer and Voice Chat. Basic chat, history, Image-to-Text, Export PDF and PDF Converter remain free. `ToolKind.requiresPro` is the feature mapping. Gates cover navigation and AI tool service entry points. The Worker verifies sign-in and enforces request caps, but Pro entitlement is currently checked only in the app. Before public release, add server-side App Store entitlement verification so modified clients cannot use Pro models and tools without a subscription.

Before release, complete App Store Connect product metadata, subscription pricing/availability, the Paid Applications agreement and signing setup. The supplied hosted Privacy Policy and Terms of Use URLs are configured in `AppConfiguration`; use the same privacy URL in App Store Connect. Test the real IDs with a Sandbox Apple Account once the products exist; product ID strings alone do not create Apple products.

Add a new product ID to `proProductIDs` when you create a plan. StoreKit fetches its current storefront price and subscription period automatically. Product IDs must also exist and be available in App Store Connect; adding an ID in code alone does not create an App Store product.
