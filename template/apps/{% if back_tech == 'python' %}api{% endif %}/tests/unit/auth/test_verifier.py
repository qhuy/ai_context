"""Verification of access tokens and the cache of public keys (AUT-1, stack-auth.md)."""

import asyncio
import base64
import hashlib
import hmac
import json
import logging
import time
import warnings

import jwt
import pytest
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

from app.auth.keys import KeySet, NoUsableKeyError
from app.auth.provider import Provider
from app.auth.verifier import InvalidTokenError, Verifier
from app.platform.errors import UnavailableError
from tests.conftest import AUDIENCE, ISSUER, Clock, FakeProvider, _ec_key, _rsa_key


def _b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).decode().rstrip("=")


def _hs256(claims: dict[str, object], secret: bytes) -> str:
    """A token signed with HMAC and the public key as secret: the confusion attack (PyJWT refuses to build it)."""
    head = _b64(json.dumps({"alg": "HS256", "typ": "JWT", "kid": "k1"}).encode())
    body = _b64(json.dumps(claims).encode())
    signature = hmac.new(secret, f"{head}.{body}".encode(), hashlib.sha256).digest()
    return f"{head}.{body}.{_b64(signature)}"


def _verifier(fake: FakeProvider, clock: Clock | None = None) -> tuple[Verifier, Provider]:
    client = fake.client()
    provider = Provider(ISSUER, None, client, logging.getLogger("api"), (clock or Clock()).monotonic)
    keys = KeySet(provider.jwks_url, client, (clock or Clock()).monotonic)
    return Verifier(ISSUER, keys), provider


async def test_verifier_checks_every_token(provider: FakeProvider) -> None:
    verifier, _ = _verifier(provider)
    good = await verifier.verify(provider.token(subject="alice", roles=["user", "admin"]), AUDIENCE)
    assert good.identity.subject == "alice" and good.identity.roles == ("user", "admin")
    assert good.identity.issuer == ISSUER
    stranger = _ec_key("k1")  # same kid, another key: a bad signature
    with warnings.catch_warnings():  # PyJWT warns on a short key: the key under test
        warnings.simplefilter("ignore")
        rsa_small = _rsa_key("small", 1024)
        small_token = provider.token(key=rsa_small)
    provider.keys.append(rsa_small)
    public_pem = provider.keys[0].private.public_key().public_bytes(Encoding.PEM, PublicFormat.SubjectPublicKeyInfo)
    now = int(time.time())
    refused = {
        "missing": "",
        "malformed": "not.a.token",
        "expired": provider.token(expires_in=-120),
        "not yet valid": provider.token(nbf=now + 600),
        "issued in the future": provider.token(iat=now + 600),
        "bad signature": provider.token(key=stranger),
        "unknown key": provider.token(headers={"kid": "nobody"}),
        "wrong issuer": provider.token(issuer="https://other.test"),
        "wrong audience": provider.token(audience="other-api"),
        "no subject": provider.token(subject=None),
        "no iat": provider.token(iat=None),
        "no exp": jwt.encode(
            {"iss": ISSUER, "aud": AUDIENCE, "sub": "a", "iat": now},
            provider.keys[0].private,
            algorithm="ES256",
            headers={"kid": "k1"},
        ),
        "alg none": jwt.encode(
            {"iss": ISSUER, "aud": AUDIENCE, "sub": "a", "iat": now, "exp": now + 60},
            "",
            algorithm="none",
            headers={"kid": "k1"},
        ),
        "hs256 with the public key": _hs256(
            {"iss": ISSUER, "aud": AUDIENCE, "sub": "a", "iat": now, "exp": now + 60}, public_pem
        ),
        "no kid": jwt.encode(
            {"iss": ISSUER, "aud": AUDIENCE, "sub": "a", "iat": now, "exp": now + 60},
            provider.keys[0].private,
            algorithm="ES256",
        ),
        "rsa key under 2048 bits": small_token,
        "date out of range": provider.token(exp=10**20),
        "expiry as a numeric string": provider.token(exp=str(now + 600)),
        "too long": "a" * 20000,
    }
    for case, token in refused.items():
        with pytest.raises(InvalidTokenError):  # noqa: PT012 — the case is named when the token is accepted
            await verifier.verify(token, AUDIENCE)
            pytest.fail(f"accepted: {case}")


async def test_an_algorithm_outside_the_list_is_refused_even_with_a_published_key(provider: FakeProvider) -> None:
    rsa = _rsa_key("r1")
    rsa.jwk.pop("alg")
    provider.keys.append(rsa)
    verifier, _ = _verifier(provider)
    assert (await verifier.verify(provider.token(key=rsa), AUDIENCE)).identity.subject == "user-1"
    rs384 = jwt.encode(
        {"iss": ISSUER, "aud": AUDIENCE, "sub": "a", "iat": int(time.time()), "exp": int(time.time()) + 60},
        rsa.private,
        algorithm="RS384",
        headers={"kid": "r1"},
    )
    with pytest.raises(InvalidTokenError):
        await verifier.verify(rs384, AUDIENCE)
    declared = _ec_key("e2")
    provider.keys.append(declared)
    wrong_family = jwt.encode(
        {"iss": ISSUER, "aud": AUDIENCE, "sub": "a", "iat": int(time.time()), "exp": int(time.time()) + 60},
        rsa.private,
        algorithm="RS256",
        headers={"kid": "e2"},
    )
    with pytest.raises(InvalidTokenError):
        await verifier.verify(wrong_family, AUDIENCE)


async def test_rights_changed_by_the_holder_are_refused(provider: FakeProvider) -> None:
    """V4.1.2: roles changed in a token after its signature make it invalid; the signed ones stand."""
    verifier, _ = _verifier(provider)
    token = provider.token(roles=["user"])
    head, body, signature = token.split(".")
    claims = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
    assert (await verifier.verify(token, AUDIENCE)).identity.roles == ("user",)
    claims["roles"] = ["user", "admin"]
    forged = f"{head}.{_b64(json.dumps(claims).encode())}.{signature}"
    with pytest.raises(InvalidTokenError):
        await verifier.verify(forged, AUDIENCE)


async def test_verifier_reads_only_string_roles(provider: FakeProvider) -> None:
    verifier, _ = _verifier(provider)
    mixed = await verifier.verify(provider.token(roles=["user", 3, "", None, {"x": 1}]), AUDIENCE)  # type: ignore[list-item]  # hostile claims
    assert mixed.identity.roles == ("user",)
    other = await verifier.verify(provider.token(roles=None, realm_access={"roles": ["admin"]}), AUDIENCE)
    assert other.identity.roles == ("user",)  # the default roles of the fake, never realm_access
    not_list = await verifier.verify(provider.token(roles="admin"), AUDIENCE)  # type: ignore[arg-type]  # a string, not a list
    assert not_list.identity.roles == ()


async def test_key_cache_rotation(provider: FakeProvider) -> None:
    verifier, _ = _verifier(provider)
    await verifier.verify(provider.token(), AUDIENCE)
    downloads = provider.calls.count("GET /realms/app/protocol/openid-connect/certs")
    for _ in range(5):
        await verifier.verify(provider.token(), AUDIENCE)
    assert (
        provider.calls.count("GET /realms/app/protocol/openid-connect/certs") == downloads
    )  # a known key: no download
    provider.rotate_key()
    await verifier.verify(provider.token(), AUDIENCE)  # a new kid: downloaded once
    assert provider.calls.count("GET /realms/app/protocol/openid-connect/certs") == downloads + 1
    assert provider.calls.count("GET /realms/app/.well-known/openid-configuration") == 1


async def test_key_downloads_are_budgeted(provider: FakeProvider) -> None:
    clock = Clock()
    verifier, _ = _verifier(provider, clock)
    forged = [provider.token(headers={"kid": f"forged-{i}"}) for i in range(20)]
    for token in forged:
        with pytest.raises(InvalidTokenError):
            await verifier.verify(token, AUDIENCE)
    assert provider.calls.count("GET /realms/app/protocol/openid-connect/certs") <= 3
    clock.advance(seconds=2)
    provider.rotate_key()
    assert (await verifier.verify(provider.token(), AUDIENCE)).identity.subject == "user-1"  # the budget refills


async def test_concurrent_downloads_are_shared(provider: FakeProvider) -> None:
    verifier, _ = _verifier(provider)
    await asyncio.gather(*(verifier.verify(provider.token(), AUDIENCE) for _ in range(10)))
    assert provider.calls.count("GET /realms/app/protocol/openid-connect/certs") == 1


async def test_a_known_key_stays_usable_while_the_provider_is_down(provider: FakeProvider) -> None:
    clock = Clock()
    verifier, _ = _verifier(provider, clock)
    await verifier.verify(provider.token(), AUDIENCE)
    clock.advance(hours=2)  # the cache is old: it is read again, and the provider is down
    provider.jwks_status = 503
    assert (await verifier.verify(provider.token(), AUDIENCE)).identity.subject == "user-1"
    with pytest.raises(InvalidTokenError):
        await verifier.verify(provider.token(headers={"kid": "new"}), AUDIENCE)


async def test_discovery_failures_are_shared_and_retried_later(provider: FakeProvider) -> None:
    clock = Clock()
    _, discovery = _verifier(provider, clock)
    provider.discovery_status = 500
    with pytest.raises(UnavailableError):
        await discovery.metadata()
    with pytest.raises(UnavailableError, match="retry later"):
        await discovery.metadata()  # within the delay: no call
    assert provider.calls.count("GET /realms/app/.well-known/openid-configuration") == 1
    provider.discovery_status = 200
    clock.advance(seconds=2)
    assert (await discovery.metadata()).issuer == ISSUER
    other = Provider(
        "https://elsewhere.test",
        provider.issuer + "/.well-known/openid-configuration",
        provider.client(),
        logging.getLogger("api"),
    )
    with pytest.raises(UnavailableError):
        await other.metadata()  # a document of another issuer is refused


async def test_key_set_refuses_unusable_keys(provider: FakeProvider) -> None:
    provider.keys.append(_ec_key("enc"))
    provider.keys[-1].jwk["use"] = "enc"
    verifier, _ = _verifier(provider)
    with pytest.raises(InvalidTokenError):
        await verifier.verify(provider.token(key=provider.keys[-1]), AUDIENCE)
    keys = KeySet(lambda: asyncio.sleep(0, "https://idp.test/certs"), provider.client())
    with pytest.raises(NoUsableKeyError):
        await keys.key("absent", "ES256")
