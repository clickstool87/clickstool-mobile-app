# Clicksone CSR dashboard

A small web app for the customer support team. It works on the **same
Firebase data as the mobile app**, so whatever a CSR does shows in the
client's app straight away:

| CSR does in the dashboard | Client sees in the app |
| --- | --- |
| Replies in a chat | The reply in the chat ("Clicks Team"), "Typing..." while the CSR types, and a bell notification |
| Changes an order's status | The order's timeline moves on, and a bell notification |
| Opens a chat | The chat is marked read for the team |

Pages: **Overview** (new orders, orders in progress, chats to answer, order
value), **Inbox** (every client chat, reply as Clicks Team), **Orders** (filter,
search, change status) and **Clients** (each client's projects and chats).
Prices and packages are not editable here yet.

The code is in `frontend/lib/csr/` and starts from `frontend/lib/main_csr.dart`.

## Signing in: one Clicksone account for the whole team

There is one login, the Clicksone admin Gmail `clickstool87@gmail.com`. Every
CSR uses it; replies go to clients as "Clicks Team", so any CSR who is free
can answer any chat.

On the sign-in page:

* **Continue with Google**: pick the Clicksone Gmail.
* **Email me a sign-in link**: a link goes to the Clicksone Gmail; open it in
  the same browser and the dashboard opens.

The browser stays signed in, so after the first time the dashboard opens
straight away until someone taps Sign out. Any other account is signed
straight out ("Only the Clicksone Gmail can open the dashboard").

Behind it: the account's `team/{uid}` document in Firestore has
`role: "admin"` and `active: true`; the security rules check it (`isTeam()` in
`frontend/firestore.rules`). Older CSR accounts are kept with `active: false`
and can be switched back on there if the team ever needs separate logins.

## One-time Firebase setup

1. Firebase console > Project settings > General > Your apps > **Add app > Web**,
   name it "Clicksone CSR Dashboard" (no Hosting needed yet).
2. Done already: the web app "Clicksone CSR Dashboard" is registered and its
   settings are in `frontend/csr_web.json` (in git, like `firebase_options.dart`;
   these Firebase web settings are not secret, the Firestore rules protect the
   data). For another Firebase project, copy `csr_web.example.json` instead.
3. Authentication > Settings > Authorized domains: add the domain the
   dashboard will live on (localhost is there already).

Run without `--dart-define-from-file=csr_web.json` and the dashboard opens in
**DEMO MODE** with labelled sample data.

## Run and build

```
cd frontend
flutter run -d chrome -t lib/main_csr.dart --dart-define-from-file=csr_web.json
flutter build web -t lib/main_csr.dart --dart-define-from-file=csr_web.json --output build/csr_web
```

Vercel builds and publishes the dashboard by itself from the `main` branch on
GitHub (settings in `vercel.json` at the repository root): every push to `main`
updates https://clicksone-csr.vercel.app.

`build/csr_web` is a static site: put it on Firebase Hosting (free on Spark)
or any web host, e.g. at `team.clicksone.com`, and link it from the website
footer ("Team login").

## What the app adds for the dashboard

When a client signs in to the app, it saves their name and email in
`users/{uid}` (once), so the dashboard can show who each client is. Older
clients without that appear as "Client" plus the start of their ID until they
next open the app.
