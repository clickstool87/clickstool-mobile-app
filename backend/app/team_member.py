"""Turn CSR dashboard access on or off for an email, from the terminal.

    .venv/bin/python -m app.team_member add csr@example.com --name "Demo CSR"
    .venv/bin/python -m app.team_member add boss@example.com --role admin
    .venv/bin/python -m app.team_member off csr@example.com
    .venv/bin/python -m app.team_member remove csr@example.com
    .venv/bin/python -m app.team_member invite new@example.com --role admin

`invite` adds an email without creating an account: the person sets up
their own password on the dashboard ("New CSR? Set up your account").

`add` creates the Firebase account if the email has none yet; it then asks
for the password in the terminal (it is never shown or saved anywhere else).
Access is the `team/{uid}` document that the Firestore rules check. The same
can be done by hand in the Firebase console: Firestore > team > add a
document whose id is the account's UID, with role "csr" and active true.
"""

import argparse
import getpass
import sys

from .services import firebase, firestore_admin
from .services.firebase import FirebaseError


def _ask_password() -> str:
    while True:
        password = getpass.getpass("New password for this CSR (8+ characters): ")
        if len(password) < 8:
            print("Too short, try again.")
            continue
        if getpass.getpass("Type it again: ") != password:
            print("They did not match, try again.")
            continue
        return password


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("action", choices=["add", "invite", "off", "remove"])
    parser.add_argument("email")
    parser.add_argument("--name", default="")
    parser.add_argument("--role", choices=["csr", "admin"], default="csr")
    args = parser.parse_args(argv)
    email = args.email.strip().lower()
    name = args.name.strip() or email.split("@")[0]

    try:
        uid = firebase.uid_for_email(email)
        if args.action == "invite" and uid is None:
            firestore_admin.invite_team_member(
                email, name=name, role=args.role, invited_by="terminal"
            )
            print(f"Invited {email} as {args.role}. They set up their account on the dashboard.")
            return 0
        if args.action == "invite":
            args.action = "add"
        if args.action == "add":
            if uid is None:
                print(f"{email} has no account yet, creating it.")
                uid = firebase.create_verified_account(email, _ask_password(), name)
            firestore_admin.set_team_member(
                uid, email=email, name=name, role=args.role, active=True
            )
            print(f"CSR access is ON for {email} ({args.role}).")
            return 0
        if uid is None:
            print(f"{email} has no Firebase account.")
            return 1
        if args.action == "off":
            firestore_admin.set_team_active(uid, False)
            print(f"CSR access is OFF for {email}.")
        else:
            firestore_admin.remove_team_member(uid)
            print(f"CSR access removed for {email}.")
        return 0
    except FirebaseError as error:
        print(f"Could not change access: {error}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
