# Clicksone app: Firebase backend plan

- Firebase project: `clicksone` (plan: **Spark, free**)
- App ID (iOS and Android): `com.clicksone.app`
- Last updated: 16 Dec 2026

## 1. Who does what

| Area | Screens | Owner |
|---|---|---|
| Sign in and accounts | Sign In, Sign Up, Verify Email, Forgot Password, Reset Password | Zubaria |
| Services | Services list, Service detail (packages) | Zainab |
| Orders (new UI) | Order Now sheet, My Orders, Order detail | Zainab |
| Messages | Inbox, Chat (one chat per order) | Zainab |
| Notifications | Notifications screen, bell badge | Zainab |
| Home and Profile data | Home greeting and services, Profile name and orders | Zainab |
| Apex home screen | Island, Ask Apex, specialists grid | Zubaria (done, Zainab checks iOS) |

To avoid merge conflicts, nobody edits the other person's screens or files. Shared files
(`pubspec.yaml`, `main.dart`, `clicksone_app.dart`, `firebase_auth_repository.dart`) are changed only after
telling the other person.

## 2. What the Spark (free) plan allows

| Firebase product | On Spark | What it means for us |
|---|---|---|
| Authentication | Yes | Email/Password, Google and Apple sign-in work. |
| Cloud Firestore | Yes, with daily limits | All app data lives here. Free limits: 1 GiB stored, 50,000 reads, 20,000 writes and 20,000 deletes per day. Enough for development and a small launch. |
| Cloud Functions | **No** (Blaze only) | No server code. Rules protect the data, and the team does its side (order status, chat replies) from the Firebase console or a later admin app. |
| Cloud Storage (files, photos) | **No** for new projects (Blaze only) | No profile photos or file attachments in orders/chat for now. |
| Cloud Messaging (push) | Free, but sending needs a server | Push notifications need Functions or our own server. For now notifications are shown inside the app. |

Moving to Blaze later (pay as you go, still free up to the same limits) would add Functions,
Storage and real push notifications without changing this structure.

## 3. Login and Firestore

Firestore checks who the user is through Firebase Authentication, so **the user must stay signed in
to Firebase** while using the app.

Change needed in `firebase_auth_repository.dart` (Zubaria's file, to agree first):

- Stop calling `identity.signOut()` right after sign-in and Google sign-in.
- Sign out of Firebase only when the user taps Sign Out.
- The demo account `demo@clicksone.dev` must also exist in Firebase Authentication.

## 4. Data structure (collections)

```
services/{serviceId}                      public catalog (14 services)
plans/{planId}                            public subscription plans (3)
team/{uid}                                Clicksone team members (added in console)
users/{uid}                               customer profile
users/{uid}/notifications/{id}            in-app notifications
orders/{orderId}                          orders placed from Order Now
conversations/{conversationId}            one chat per order
conversations/{conversationId}/messages/{messageId}
```

### services/{serviceId}

Data comes from clicksone.com ("14 Specialists, One Team"). Package prices come from the
Figma design, because the website shows only monthly plans.

| Field | Type | Example |
|---|---|---|
| title | string | "Branding & Brand Identity" |
| specialistName | string | "Icon" |
| description | string | "Build a powerful, memorable brand..." |
| tags | array of string | ["Logo", "Colors", "Typography", "Guidelines"] |
| deliveryTime | string | "5-7 days" |
| rating | number | 5.0 |
| reviewCount | number | 87 |
| accentColor | string (hex) | "#F0714F" |
| characterColor | string (hex) | "#FF5A36" |
| sortOrder | number | 1 |
| active | bool | true (Fashion & Apparel: false until it has packages) |
| packages | map of packageId → package | see below |
| packageOrder | array of string | ["starter", "business", "enterprise"] |

Package (inside `packages`): `name` (string), `details` (string), `price` (number, USD),
`popular` (bool).

Document IDs and specialists:

| serviceId | Specialist | Delivery |
|---|---|---|
| branding-identity | Icon | 5-7 days |
| ui-ux-design | Nexa | 7-10 days |
| website-design | Aksel | 7-14 days |
| presentation-design | Lyra | 2-3 days |
| print-publication | Victor | 5-8 days |
| motion-graphics | Ziva | 5-7 days |
| video-multimedia | Jinpark | 3-5 days |
| graphic-design | Nero | 2-3 days |
| illustration-art | Blaze | 4-6 days |
| social-media-design | Knox | 1-2 days |
| advertising-marketing | Nova | 2-3 days |
| ecommerce-design | Zora | 4-7 days |
| email-newsletter | Jacks | 1-2 days |
| fashion-apparel | Goldie | To be confirmed |

### plans/{planId}

From the website "Pricing" section.

| planId | name | priceMonthly (USD) | activeRequests | popular |
|---|---|---|---|---|
| launch | Launch | 1500 | 1 | false |
| growth | Growth | 2750 | 2 | true |
| partner | Partner | 4500 | 3 | false |

Other fields: `description` (string), `includesLead` (string, e.g. "Everything in Launch, plus:"),
`includes` (array of string, from the website), `sortOrder` (number).

### users/{uid}

| Field | Type | Notes |
|---|---|---|
| name | string | max 80 characters |
| email | string | must match the signed-in email |
| phone | string | optional |
| location | string | optional |
| createdAt, updatedAt | timestamp | server time |

### orders/{orderId}

| Field | Type | Notes |
|---|---|---|
| userId | string | the customer's uid |
| serviceId, serviceTitle, specialistName | string | copied from the service |
| packageId, packageName, packageDetails | string | copied from the package |
| price | number | must equal the package price (checked by the rules) |
| currency | string | "USD" |
| deliveryTime | string | copied from the service |
| requirements | string | what the customer wrote, max 2000 characters |
| status | string | `pending` → `in_progress` → `delivered` → `completed`, or `cancelled` |
| conversationId | string | the order's chat |
| createdAt, updatedAt | timestamp | server time |

The customer can create an order (status `pending`) and cancel it while it is still pending.
Only the team changes the status after that.

### conversations/{conversationId} and messages

| Field | Type | Notes |
|---|---|---|
| userId | string | the customer's uid |
| title | string | e.g. "Branding & Brand Identity: Business" |
| serviceId, orderId | string | links back to the order |
| lastMessage, lastMessageAt, lastSenderRole | string, timestamp, string | for the inbox list |
| unreadForUser, unreadForTeam | number | unread counts |
| teamTypingAt | timestamp | set by the team while it types; the app shows "Typing..." for 6 s after it |
| customerTypingAt | timestamp | set by the app (server time) every 3 s while the customer types |
| createdAt | timestamp | server time |

Message: `senderId` (uid), `senderRole` (`customer` or `team`), `text` (1-2000 characters),
`createdAt` (server time). Messages cannot be edited or deleted.

### users/{uid}/notifications/{id}

| Field | Type | Notes |
|---|---|---|
| type | string | `order`, `message` or `system` |
| title, body | string | max 120 and 500 characters |
| orderId, conversationId | string | optional, opens the right screen |
| read | bool | the user can only mark it as read |
| createdAt | timestamp | server time |

## 5. Main flows

**Order Now**

1. Customer opens a service, picks a package, taps Order Now.
2. Confirm sheet: service, package, price, delivery time, and a box for requirements.
3. Place order: the app writes `orders/{id}` (status `pending`), creates the order's
   conversation with a first message, and adds an "Order placed" notification.
4. The customer sees the order in My Orders and the chat in Messages.

**Team side (for now, from the Firebase console)**

- Change an order's `status`.
- Reply in a chat: add a message with `senderRole: "team"`.
- Add a notification for the customer.
A small admin screen or app can replace this later.

## 6. Security

Rules are in `frontend/firestore.rules`, indexes in `frontend/firestore.indexes.json`.

- Anyone can read services and plans; only the team can change them.
- Users read and write only their own profile, orders, chats and notifications.
- Order prices are checked against the service document, so a changed app cannot order at a
  lower price.

- Timestamps must be server time.

Deploy (after Firestore is created):

```bash
cd frontend
firebase deploy --only firestore:rules,firestore:indexes --project clicksone
```

## 7. Setup steps

1. Firebase console > clicksone > Build > Firestore Database > Create database.
   Location: chosen once and cannot be changed later. Start in production mode.
2. Deploy the rules and indexes (command above).
3. Upload the services and plans data: `frontend/firestore_seed/seed.json` holds the
   14 services and 3 plans, made from the app's `services_data.dart` (a test keeps them
   the same). Upload with a service-account key (kept out of git):

   ```bash
   cd frontend/firestore_seed
   python3 -m venv .venv && .venv/bin/pip install firebase-admin
   GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json .venv/bin/python seed_firestore.py
   ```
4. Agree the login change in section 3 with Zubaria.
5. Add team members in `team/{uid}`.

## 8. Not decided yet

- Payment for orders (not in this release).
- Firestore location.
- When to move to the Blaze plan for push notifications, file uploads and automatic replies.

## 9. What the app does now (Zainab's screens)

| Screen | Signed in to Firebase | Not signed in to Firebase (today) |
|---|---|---|
| Services | Texts and prices from `services`, merged over the app's own data | The app's own data |
| Order Now, My Orders, Order detail | `orders`, plus the order's chat and an "Order placed" notification | Demo orders kept on the phone, labelled demo |
| Messages and chat | `conversations` and `messages` | The FastAPI chat (as before) |
| Notifications | `users/{uid}/notifications`, read state saved | Labelled sample notifications |

"Signed in to Firebase" means `FirebaseAuth.instance.currentUser` is set after login
(section 3). Code: `lib/features/orders/`, `lib/features/messages/data/`,
`lib/features/services/data/services_repository.dart`, `lib/core/firebase/cloud_user.dart`.

