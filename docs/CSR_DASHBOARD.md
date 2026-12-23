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

## Team page: admins add CSRs (easiest way)

An **admin** opens **Team**, types an email, picks CSR or Admin and taps
**Add**:

* The email already has a Clicksone account: access is on at once; they sign
  in with their Clicksone password.
* No account yet: an **invite** is saved (`teamInvites/{email}`) and, when
  "Email link" sign-in is on in Firebase Authentication, an invite email is
  sent. Opening its link signs them in, turns the invite into access and asks
  them to choose a password. Without the email: they open the dashboard and
  tap **New CSR? Set up your account**, verify their email, then sign in.

Each person has an on/off switch (admins cannot switch themselves off).
CSRs who are not admins see Team as a read-only list of active members.

The first admin is `clickstool87@gmail.com` (invited as admin).

## Who can sign in

Only people with CSR access. Access is a document in Firestore,
`team/{uid}`, that the security rules already check (`isTeam()` in
`frontend/firestore.rules`). A client account without it is signed straight
out with "This account does not have CSR access".

Turn access on or off from the backend folder (needs `FIREBASE_PROJECT_ID`
and `FIREBASE_CREDENTIALS_FILE` in `backend/.env`):

```
.venv/bin/python -m app.team_member add csr@example.com --name "Demo CSR"
.venv/bin/python -m app.team_member add boss@example.com --role admin
.venv/bin/python -m app.team_member off csr@example.com
.venv/bin/python -m app.team_member remove csr@example.com
```

`add` creates the Firebase account when the email has none and asks for its
password in the terminal. By hand instead: Firebase console > Authentication >
add the user; then Firestore > `team` > add a document whose ID is that
user's UID, with `name`, `email`, `role` ("csr" or "admin") and `active` (true).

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
