"""The CSR access script: creates the account when needed, then turns the
team/{uid} document on or off."""

from app import team_member


def test_add_creates_account_and_turns_access_on(monkeypatch, capsys):
    calls = []
    monkeypatch.setattr(team_member.firebase, "uid_for_email", lambda email: None)
    monkeypatch.setattr(
        team_member.firebase,
        "create_verified_account",
        lambda email, password, name: calls.append(("create", email, name)) or "uid-1",
    )
    monkeypatch.setattr(team_member, "_ask_password", lambda: "a-test-password")
    monkeypatch.setattr(
        team_member.firestore_admin,
        "set_team_member",
        lambda uid, **fields: calls.append(("team", uid, fields)),
    )

    assert team_member.main(["add", "CSR@Example.com", "--name", "Demo CSR"]) == 0

    assert calls[0] == ("create", "csr@example.com", "Demo CSR")
    assert calls[1] == (
        "team",
        "uid-1",
        {"email": "csr@example.com", "name": "Demo CSR", "role": "csr", "active": True},
    )
    assert "ON" in capsys.readouterr().out


def test_add_keeps_an_existing_account(monkeypatch):
    monkeypatch.setattr(team_member.firebase, "uid_for_email", lambda email: "uid-2")

    def no_create(*args):
        raise AssertionError("must not create a second account")

    monkeypatch.setattr(team_member.firebase, "create_verified_account", no_create)
    seen = {}
    monkeypatch.setattr(
        team_member.firestore_admin,
        "set_team_member",
        lambda uid, **fields: seen.update(uid=uid, **fields),
    )

    assert team_member.main(["add", "boss@example.com", "--role", "admin"]) == 0
    assert seen["uid"] == "uid-2" and seen["role"] == "admin"


def test_off_and_remove(monkeypatch):
    monkeypatch.setattr(team_member.firebase, "uid_for_email", lambda email: "uid-3")
    done = []
    monkeypatch.setattr(
        team_member.firestore_admin, "set_team_active", lambda uid, active: done.append((uid, active))
    )
    monkeypatch.setattr(
        team_member.firestore_admin, "remove_team_member", lambda uid: done.append((uid, "removed"))
    )

    assert team_member.main(["off", "csr@example.com"]) == 0
    assert team_member.main(["remove", "csr@example.com"]) == 0
    assert done == [("uid-3", False), ("uid-3", "removed")]


def test_unknown_email_cannot_be_switched_off(monkeypatch):
    monkeypatch.setattr(team_member.firebase, "uid_for_email", lambda email: None)
    assert team_member.main(["off", "nobody@example.com"]) == 1


def test_invite_without_an_account(monkeypatch, capsys):
    monkeypatch.setattr(team_member.firebase, "uid_for_email", lambda email: None)
    seen = {}
    monkeypatch.setattr(
        team_member.firestore_admin,
        "invite_team_member",
        lambda email, **fields: seen.update(email=email, **fields),
    )
    assert team_member.main(["invite", "New@Example.com", "--role", "admin"]) == 0
    assert seen == {"email": "new@example.com", "name": "new", "role": "admin", "invited_by": "terminal"}
    assert "Invited" in capsys.readouterr().out


def test_invite_for_an_existing_account_gives_access_at_once(monkeypatch):
    monkeypatch.setattr(team_member.firebase, "uid_for_email", lambda email: "uid-9")
    seen = {}
    monkeypatch.setattr(
        team_member.firestore_admin,
        "set_team_member",
        lambda uid, **fields: seen.update(uid=uid, **fields),
    )
    assert team_member.main(["invite", "old@example.com"]) == 0
    assert seen["uid"] == "uid-9" and seen["active"] is True
