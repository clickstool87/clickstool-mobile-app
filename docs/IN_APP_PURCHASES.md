# In-app purchases (Apple and Google, via RevenueCat)

Customers pay for a service package with the App Store (iPhone) or Google
Play (Android). RevenueCat sits between the app and the stores: one Flutter
SDK (`purchases_flutter`) for both, plus receipt checks, refunds and reports.

## How a purchase works

1. The customer picks a package and taps **Pay** on the order sheet. The
   price shown comes from the store, in the customer's currency.
2. The Apple or Google payment sheet opens. Closing it does nothing; a failed
   payment shows a red message and no order is made.
3. After payment the app saves the order in Firestore with
   `paymentStatus: verifying` and the store transaction id.
4. RevenueCat confirms the purchase and calls our backend
   (`POST /api/v1/payments/revenuecat`). The backend finds the order by
   transaction id, checks the user and product, and sets
   `paymentStatus: paid` (or `refunded` after a refund). Only the backend can
   do this: the Firestore rules let the app write `verifying` only.

Without a RevenueCat key in the build, payments are off and orders are placed
without payment, as before (useful until the stores are ready).

## Who does what

| Who | What |
|---|---|
| Zubaria (Android) | Google Play Console: merchant account, the 39 in-app products below, license testers, upload a test build, service account for RevenueCat |
| Zainab (iOS) | App Store Connect (when the Apple account is ready): Paid Apps agreement, bank and tax, the same 39 products, sandbox tester, In-App Purchase capability in Xcode |
| Zainab or Umar | RevenueCat account and project, connect both stores, webhook |
| Code (done) | Payment service, Pay button, order with receipt, backend webhook, Firestore rules, tests |

## Products (create the same IDs in both stores)

Type: **Consumable** on Apple, **One-time product** on Google. Prices below
are the app's listed USD prices; set each store's price to match (or the
nearest price point). The app shows whatever price the store returns.

| Product ID | Service | Package | Price |
|---|---|---|---|
| `branding_identity_starter` | Branding & Brand Identity | Starter | $80 |
| `branding_identity_business` | Branding & Brand Identity | Business | $180 |
| `branding_identity_enterprise` | Branding & Brand Identity | Enterprise | $350 |
| `ui_ux_design_basic` | UI/UX Design | Basic | $120 |
| `ui_ux_design_standard` | UI/UX Design | Standard | $280 |
| `ui_ux_design_premium` | UI/UX Design | Premium | $600 |
| `website_design_landing` | Website & Web Design | Landing | $150 |
| `website_design_business` | Website & Web Design | Business | $400 |
| `website_design_full` | Website & Web Design | Full | $800 |
| `presentation_design_basic` | Presentation Design | Basic | $30 |
| `presentation_design_standard` | Presentation Design | Standard | $70 |
| `presentation_design_premium` | Presentation Design | Premium | $150 |
| `print_publication_brochure` | Print & Publication | Brochure | $45 |
| `print_publication_catalog` | Print & Publication | Catalog | $120 |
| `print_publication_magazine` | Print & Publication | Magazine | $280 |
| `motion_graphics_basic` | Motion Graphics | Basic | $60 |
| `motion_graphics_standard` | Motion Graphics | Standard | $150 |
| `motion_graphics_premium` | Motion Graphics | Premium | $300 |
| `video_multimedia_basic` | Video & Multimedia | Basic | $40 |
| `video_multimedia_standard` | Video & Multimedia | Standard | $100 |
| `video_multimedia_premium` | Video & Multimedia | Premium | $220 |
| `graphic_design_basic` | Graphic Design | Basic | $25 |
| `graphic_design_standard` | Graphic Design | Standard | $55 |
| `graphic_design_premium` | Graphic Design | Premium | $120 |
| `illustration_art_sketch` | Illustration & Art | Sketch | $35 |
| `illustration_art_detail` | Illustration & Art | Detail | $90 |
| `illustration_art_series` | Illustration & Art | Series | $200 |
| `social_media_design_starter` | Social Media Design | Starter | $20 |
| `social_media_design_growth` | Social Media Design | Growth | $60 |
| `social_media_design_pro` | Social Media Design | Pro | $120 |
| `advertising_marketing_basic` | Advertising & Marketing | Basic | $30 |
| `advertising_marketing_campaign` | Advertising & Marketing | Campaign | $80 |
| `advertising_marketing_full` | Advertising & Marketing | Full | $180 |
| `ecommerce_design_product` | Ecommerce Design | Product | $50 |
| `ecommerce_design_store` | Ecommerce Design | Store | $150 |
| `ecommerce_design_brand` | Ecommerce Design | Brand | $300 |
| `email_newsletter_single` | Email & Newsletter | Single | $25 |
| `email_newsletter_series` | Email & Newsletter | Series | $70 |
| `email_newsletter_campaign` | Email & Newsletter | Campaign | $150 |

New package in the app = new product with ID `<service id>_<package id>`
(see `frontend/lib/features/payments/product_ids.dart`).

## 1. Google Play Console (Zubaria, now)

1. **Setup > Payments profile**: create or link the merchant account.
2. Upload an Android build that contains this code to **Testing > Internal
   testing** (Play needs a build with the billing library before products
   can be created).
3. **Monetize > Products > In-app products**: create each product above
   (Product ID exactly as listed, name, description, price), then Activate.
4. **Setup > License testing**: add the Google accounts that will test.
   Testers are not charged.
5. **Service account for RevenueCat**: follow RevenueCat's guide
   "Creating Play Service Credentials" (Google Cloud service account with
   Play Console access to financial data and orders). Download its JSON key
   and give it to whoever sets up RevenueCat. Do not put it in git or Slack.

## 2. RevenueCat (Zainab or Umar)

1. Create an account and a project "Clicksone" at app.revenuecat.com.
2. **Add app > Google Play**: package name `clicksone.app`
   (the applicationId in `frontend/android/app/build.gradle.kts`), upload the service account JSON from step 1.5.
3. **Products**: import or add the 39 product IDs.
4. **API keys**: copy the **public** Google Play SDK key (starts with
   `goog_`). Not a secret, but keep it out of git; it goes into the build
   command below.
5. **Integrations > Webhooks**: URL
   `https://<our API host>/api/v1/payments/revenuecat`, Authorization header
   value = a long random secret. Put the same secret in `backend/.env` as
   `REVENUECAT_WEBHOOK_SECRET`.
6. Later, for iPhone: **Add app > App Store** with the App Store Connect
   details and In-App Purchase key, then copy the Apple SDK key (`appl_`).

## 3. App Store Connect (Zainab, when the Apple account is ready)

1. **Agreements, Tax, and Banking**: accept the Paid Apps agreement, add bank
   and tax details.
2. **App > Monetization > In-App Purchases**: create the 39 products as
   **Consumable**, same IDs, price, display name, review screenshot.
3. **Users and Access > Sandbox**: add a sandbox tester.
4. **Keys > In-App Purchase**: create a key for RevenueCat (step 2.6).
5. In Xcode, Runner target > Signing & Capabilities: add **In-App Purchase**.

## Build with payments on

```
flutter run --dart-define=REVENUECAT_ANDROID_KEY=goog_xxx \
            --dart-define=REVENUECAT_IOS_KEY=appl_xxx \
            --dart-define=API_BASE_URL=https://<api host>
```

Leave a key out and payments stay off on that platform.

## Also needed

- Deploy `frontend/firestore.rules` (new order payment fields).
- The webhook needs the backend on a public HTTPS address with
  `FIREBASE_PROJECT_ID` and `FIREBASE_CREDENTIALS_FILE` set.

## Changing prices later

Change the price in Play Console and App Store Connect. The app reads the
price from the store, so no app update is needed. Apple uses fixed price
points, so some amounts round to the nearest one.

## Known limits

- **Pending payments (Google):** when Google holds a payment as pending, no
  order is made; the customer is asked to contact support through Get Help.
- **Paid then cancelled:** a customer can still cancel a paid order while it
  is Pending; the team then refunds it in the store.
- **Paid but not saved:** if saving the order fails after payment, the app
  shows the transaction code so support can find it; RevenueCat keeps
  retrying the webhook.
