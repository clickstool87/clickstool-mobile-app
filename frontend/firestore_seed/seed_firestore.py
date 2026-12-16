"""Upload services and plans from seed.json to Firestore.

The Admin SDK skips the security rules, so this needs a service-account key
for the `clicksone` project (Firebase console > Project settings > Service
accounts > Generate new private key). Keep the key out of git.

    python3 -m venv .venv && .venv/bin/pip install firebase-admin
    .venv/bin/python seed_firestore.py --dry-run
    GOOGLE_APPLICATION_CREDENTIALS=/path/to/key.json .venv/bin/python seed_firestore.py

Running it again overwrites the same documents; nothing else is touched.
"""

import argparse
import json
from pathlib import Path

SEED = Path(__file__).with_name("seed.json")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="only list what would be written")
    parser.add_argument("--project", default="clicksone")
    args = parser.parse_args()

    data = json.loads(SEED.read_text(encoding="utf-8"))
    writes = [
        (collection, doc_id, fields)
        for collection in ("services", "plans")
        for doc_id, fields in data[collection].items()
    ]
    if args.dry_run:
        for collection, doc_id, fields in writes:
            print(f"{collection}/{doc_id}: {len(fields.get('packages', {}))} packages")
        print(f"{len(writes)} documents")
        return

    import firebase_admin
    from firebase_admin import firestore

    firebase_admin.initialize_app(options={"projectId": args.project})
    db = firestore.client()
    batch = db.batch()
    for collection, doc_id, fields in writes:
        batch.set(
            db.collection(collection).document(doc_id),
            {**fields, "updatedAt": firestore.SERVER_TIMESTAMP},
        )
    batch.commit()
    print(f"Wrote {len(writes)} documents to {args.project}")


if __name__ == "__main__":
    main()
