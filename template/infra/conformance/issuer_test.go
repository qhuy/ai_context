package main

import (
	"crypto"
	"crypto/ecdsa"
	"crypto/hmac"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/sha512"
	"encoding/base64"
	"encoding/json"
	"math/big"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"time"
)

// verifyWithIssuer checks a token signature against the keys the issuer
// publishes; it returns false when the kid is unknown or the signature wrong.
func verifyWithIssuer(t *testing.T, iss *testIssuer, token string) bool {
	t.Helper()
	header, _, err := decodeJWT(token)
	if err != nil {
		t.Fatalf("decode: %v", err)
	}
	parts := strings.Split(token, ".")
	sig, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil {
		t.Fatalf("signature: %v", err)
	}
	sum := sha256.Sum256([]byte(parts[0] + "." + parts[1]))
	iss.mu.Lock()
	defer iss.mu.Unlock()
	for _, k := range iss.keys {
		if k.kid != header["kid"] || k.alg != header["alg"] {
			continue
		}
		switch pub := k.priv.Public().(type) {
		case *ecdsa.PublicKey:
			if len(sig) != 64 {
				return false
			}
			return ecdsa.Verify(pub, sum[:], new(big.Int).SetBytes(sig[:32]), new(big.Int).SetBytes(sig[32:]))
		case *rsa.PublicKey:
			return rsa.VerifyPKCS1v15(pub, crypto.SHA256, sum[:], sig) == nil
		}
	}
	return false
}

func mustMint(t *testing.T, iss *testIssuer, req mintRequest) (string, map[string]any, map[string]any) {
	t.Helper()
	token, err := iss.mint(req)
	if err != nil {
		t.Fatalf("mint %s: %v", req.Kind, err)
	}
	header, claims, err := decodeJWT(token)
	if err != nil {
		t.Fatalf("decode %s: %v", req.Kind, err)
	}
	return token, header, claims
}

func TestMint(t *testing.T) {
	for _, alg := range []string{"ES256", "RS256"} {
		iss, err := newTestIssuer("http://issuer.test/a", "app-api", alg)
		if err != nil {
			t.Fatal(err)
		}
		now := time.Now().Unix()
		unix := func(v any) int64 { return int64(v.(float64)) }
		checks := map[string]func(t *testing.T, token string, header, claims map[string]any){
			"valid": func(t *testing.T, token string, header, claims map[string]any) {
				if !verifyWithIssuer(t, iss, token) {
					t.Fatal("signature not verified by the published key")
				}
				if claims["iss"] != iss.url || claims["aud"] != "app-api" || claims["sub"] != "alice" {
					t.Fatalf("unexpected claims %v", claims)
				}
				if unix(claims["exp"]) <= now || unix(claims["nbf"]) > now+1 || unix(claims["exp"])-unix(claims["iat"]) > 900 {
					t.Fatalf("validity window wrong or longer than 15 minutes: %v", claims)
				}
				if roles, _ := claims["roles"].([]any); len(roles) != 1 || roles[0] != "user" {
					t.Fatalf("default roles = %v, want [user]", claims["roles"])
				}
				if _, present := claims["realm_access"]; present {
					t.Fatal("roles must come from the contract claim roles only: no realm_access by default")
				}
			},
			"expired": func(t *testing.T, token string, _, claims map[string]any) {
				if !verifyWithIssuer(t, iss, token) || unix(claims["exp"]) >= now-60 {
					t.Fatalf("expired token must be well signed and expired for more than a minute: %v", claims)
				}
			},
			"not-yet-valid": func(t *testing.T, token string, _, claims map[string]any) {
				if !verifyWithIssuer(t, iss, token) || unix(claims["nbf"]) <= now+60 {
					t.Fatalf("not-yet-valid token must be well signed with nbf in the future: %v", claims)
				}
			},
			"bad-signature": func(t *testing.T, token string, header, _ map[string]any) {
				if header["kid"] != iss.current().kid || verifyWithIssuer(t, iss, token) {
					t.Fatal("bad-signature must carry a published kid and fail verification")
				}
			},
			"unknown-kid": func(t *testing.T, token string, header, _ map[string]any) {
				for _, k := range iss.jwks()["keys"].([]map[string]string) {
					if k["kid"] == header["kid"] {
						t.Fatal("unknown-kid uses a published kid")
					}
				}
				if verifyWithIssuer(t, iss, token) {
					t.Fatal("unknown-kid verified")
				}
			},
			"wrong-issuer": func(t *testing.T, token string, _, claims map[string]any) {
				if !verifyWithIssuer(t, iss, token) || claims["iss"] == iss.url {
					t.Fatalf("wrong-issuer must be well signed with another iss: %v", claims["iss"])
				}
			},
			"wrong-audience": func(t *testing.T, token string, _, claims map[string]any) {
				if !verifyWithIssuer(t, iss, token) || claims["aud"] == "app-api" {
					t.Fatalf("wrong-audience must be well signed with another aud: %v", claims["aud"])
				}
			},
			"alg-none": func(t *testing.T, token string, header, _ map[string]any) {
				if header["alg"] != "none" || !strings.HasSuffix(token, ".") {
					t.Fatalf("alg-none must have alg none and no signature: %v", header)
				}
			},
			"no-iss": missingClaim(iss, "iss"), "no-aud": missingClaim(iss, "aud"), "no-sub": missingClaim(iss, "sub"),
			"no-exp": missingClaim(iss, "exp"), "no-iat": missingClaim(iss, "iat"),
			"rs384": func(t *testing.T, token string, header, _ map[string]any) {
				parts := strings.Split(token, ".")
				sig, _ := base64.RawURLEncoding.DecodeString(parts[2])
				sum := sha512.Sum384([]byte(parts[0] + "." + parts[1]))
				published := false
				for _, k := range iss.jwks()["keys"].([]map[string]string) {
					published = published || (k["kid"] == iss.unlisted.kid && k["alg"] == "RS384")
				}
				pub := iss.unlisted.priv.Public().(*rsa.PublicKey)
				if header["alg"] != "RS384" || header["kid"] != iss.unlisted.kid || !published || rsa.VerifyPKCS1v15(pub, crypto.SHA384, sum[:], sig) != nil {
					t.Fatal("rs384 must be well signed with RS384 by a published key")
				}
			},
			"hs256-public-key": func(t *testing.T, token string, header, _ map[string]any) {
				parts := strings.Split(token, ".")
				m := hmac.New(sha256.New, iss.current().publicPEM())
				m.Write([]byte(parts[0] + "." + parts[1]))
				if header["alg"] != "HS256" || b64(m.Sum(nil)) != parts[2] {
					t.Fatal("hs256-public-key must be an HMAC keyed by the public key PEM")
				}
			},
		}
		for _, kind := range tokenKinds {
			check, found := checks[kind]
			if !found {
				t.Fatalf("no unit test for token kind %s", kind)
			}
			t.Run(kind+"/"+alg, func(t *testing.T) {
				token, header, claims := mustMint(t, iss, mintRequest{Kind: kind, Subject: "alice"})
				check(t, token, header, claims)
			})
		}
	}
}

// missingClaim: a well-signed token without one mandatory claim.
func missingClaim(iss *testIssuer, claim string) func(t *testing.T, token string, header, claims map[string]any) {
	return func(t *testing.T, token string, _, claims map[string]any) {
		if _, present := claims[claim]; present || !verifyWithIssuer(t, iss, token) {
			t.Fatalf("token without %s must be well signed and lack the claim: %v", claim, claims)
		}
		for _, other := range []string{"iss", "aud", "sub", "exp", "iat"} {
			if _, present := claims[other]; other != claim && !present {
				t.Fatalf("token without %s also lacks %s", claim, other)
			}
		}
	}
}

func TestMintRolesAndPersonalData(t *testing.T) {
	iss, _ := newTestIssuer("http://issuer.test/a", "app-api", "ES256")
	_, _, claims := mustMint(t, iss, mintRequest{Kind: "valid", Roles: &[]string{}, Email: "e@example.test", Name: "N"})
	if roles, _ := claims["roles"].([]any); len(roles) != 0 {
		t.Fatalf("explicit empty roles not kept: %v", claims["roles"])
	}
	if claims["email"] != "e@example.test" || claims["name"] != "N" {
		t.Fatalf("email or name missing: %v", claims)
	}
	_, _, split := mustMint(t, iss, mintRequest{Kind: "valid", Roles: &[]string{}, RealmRoles: &[]string{"user"}})
	if roles, _ := split["roles"].([]any); len(roles) != 0 || split["realm_access"].(map[string]any)["roles"].([]any)[0] != "user" {
		t.Fatalf("contradictory roles and realm_access.roles not produced: %v", split)
	}
	if _, err := iss.mint(mintRequest{Kind: "bogus"}); err == nil {
		t.Fatal("unknown kind accepted")
	}
}

func TestRotation(t *testing.T) {
	iss, _ := newTestIssuer("http://issuer.test/a", "app-api", "RS256")
	before := iss.current().kid
	kid, err := iss.rotate()
	if err != nil || kid == before {
		t.Fatalf("rotate: %v %s", err, kid)
	}
	token, header, _ := mustMint(t, iss, mintRequest{Kind: "valid"})
	if header["kid"] != kid || !verifyWithIssuer(t, iss, token) {
		t.Fatal("token after rotation not signed by the new key")
	}
	if n := len(iss.jwks()["keys"].([]map[string]string)); n != 3 {
		t.Fatalf("jwks has %d keys after rotation, want 3 (two signing keys and the RS384 key outside the list)", n)
	}
}

func TestAuthorizationCodePKCE(t *testing.T) {
	srv := httptest.NewServer(nil)
	defer srv.Close()
	set, mux, err := newIssuerSet(srv.URL)
	if err != nil {
		t.Fatal(err)
	}
	srv.Config.Handler = mux
	iss := set.issuers["a"]
	client := &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	verifier := "verifier-0123456789-0123456789-0123456789"
	sum := sha256.Sum256([]byte(verifier))
	q := url.Values{"response_type": {"code"}, "client_id": {"app"}, "redirect_uri": {"http://back.test/auth/callback"},
		"state": {"s1"}, "nonce": {"n1"}, "code_challenge": {b64(sum[:])}, "code_challenge_method": {"S256"}, "scope": {"openid"}, "login_hint": {"carol"}}
	resp, err := client.Get(iss.url + "/authorize?" + q.Encode())
	if err != nil || resp.StatusCode != http.StatusFound {
		t.Fatalf("authorize: %v %v", err, resp)
	}
	loc, _ := url.Parse(resp.Header.Get("Location"))
	if loc.Query().Get("state") != "s1" || loc.Query().Get("code") == "" || loc.Query().Get("iss") != iss.url || loc.Query().Get("session_state") == "" {
		t.Fatalf("redirect %s", loc)
	}
	exchange := func(code, verifier string) *http.Response {
		r, err := http.PostForm(iss.url+"/token", url.Values{"grant_type": {"authorization_code"}, "code": {code},
			"client_id": {"app"}, "redirect_uri": {"http://back.test/auth/callback"}, "code_verifier": {verifier}})
		if err != nil {
			t.Fatal(err)
		}
		return r
	}
	if r := exchange(loc.Query().Get("code"), "wrong-verifier"); r.StatusCode != http.StatusBadRequest {
		t.Fatalf("wrong PKCE verifier accepted: %d", r.StatusCode)
	}
	// The failed attempt consumed the code: a new sign-in is needed.
	resp, _ = client.Get(iss.url + "/authorize?" + q.Encode())
	loc, _ = url.Parse(resp.Header.Get("Location"))
	r := exchange(loc.Query().Get("code"), verifier)
	var body map[string]any
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil || r.StatusCode != http.StatusOK {
		t.Fatalf("token: %d %v", r.StatusCode, err)
	}
	access := body["access_token"].(string)
	_, claims, _ := decodeJWT(access)
	email, name := webIdentity("carol")
	if !verifyWithIssuer(t, iss, access) || claims["sub"] != "carol" || claims["email"] != email || claims["name"] != name {
		t.Fatalf("access token: %v", claims)
	}
	_, idClaims, _ := decodeJWT(body["id_token"].(string))
	if idClaims["nonce"] != "n1" || idClaims["aud"] != "app" {
		t.Fatalf("id token: %v", idClaims)
	}
	if r := exchange(loc.Query().Get("code"), verifier); r.StatusCode != http.StatusBadRequest {
		t.Fatal("authorization code reused")
	}
	// A long code on demand stays exchangeable; /test/code tells whether a
	// code is still unused.
	pending := func(code string) bool {
		r, err := http.PostForm(iss.url+"/test/code", url.Values{"code": {code}})
		if err != nil {
			t.Fatal(err)
		}
		var out map[string]bool
		if err := json.NewDecoder(r.Body).Decode(&out); err != nil {
			t.Fatal(err)
		}
		return out["pending"]
	}
	long := url.Values{}
	for k, v := range q {
		long[k] = v
	}
	long.Set("test_code_length", "2049")
	resp, _ = client.Get(iss.url + "/authorize?" + long.Encode())
	loc, _ = url.Parse(resp.Header.Get("Location"))
	if code := loc.Query().Get("code"); len(code) != 2049 || !pending(code) {
		t.Fatalf("long code: length %d, pending %v", len(code), pending(code))
	}
	if r := exchange(loc.Query().Get("code"), verifier); r.StatusCode != http.StatusOK || pending(loc.Query().Get("code")) {
		t.Fatalf("long code not exchangeable once: %d", r.StatusCode)
	}
	q.Set("code_challenge_method", "plain")
	if resp, _ := client.Get(iss.url + "/authorize?" + q.Encode()); resp.StatusCode != http.StatusBadRequest {
		t.Fatal("plain PKCE accepted")
	}
	q.Set("code_challenge_method", "S256")
	q.Set("scope", "profile")
	if resp, _ := client.Get(iss.url + "/authorize?" + q.Encode()); resp.StatusCode != http.StatusBadRequest {
		t.Fatal("authorization request without the scope openid accepted")
	}
	q.Set("scope", "openid")
	q.Set("client_id", "another-client")
	if resp, _ := client.Get(iss.url + "/authorize?" + q.Encode()); resp.StatusCode != http.StatusBadRequest {
		t.Fatal("unknown client_id accepted")
	}
}

func TestRefreshRotationReuseAndRevocation(t *testing.T) {
	srv := httptest.NewServer(nil)
	defer srv.Close()
	set, mux, err := newIssuerSet(srv.URL)
	if err != nil {
		t.Fatal(err)
	}
	srv.Config.Handler = mux
	iss := set.issuers["a"]
	client := &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	verifier := "verifier-abcdefghijklmnopqrstuvwxyz-0123456789"
	sum := sha256.Sum256([]byte(verifier))
	login := func(extra url.Values) map[string]any {
		q := url.Values{"response_type": {"code"}, "client_id": {"app"}, "redirect_uri": {"http://back.test/cb"},
			"state": {"s"}, "nonce": {"n-1"}, "code_challenge": {b64(sum[:])}, "code_challenge_method": {"S256"}, "scope": {"openid"}, "login_hint": {"dave"}}
		for k, v := range extra {
			q[k] = v
		}
		resp, err := client.Get(iss.url + "/authorize?" + q.Encode())
		if err != nil {
			t.Fatal(err)
		}
		loc, _ := url.Parse(resp.Header.Get("Location"))
		r, err := http.PostForm(iss.url+"/token", url.Values{"grant_type": {"authorization_code"}, "code": {loc.Query().Get("code")},
			"client_id": {"app"}, "redirect_uri": {"http://back.test/cb"}, "code_verifier": {verifier}})
		if err != nil {
			t.Fatal(err)
		}
		var body map[string]any
		_ = json.NewDecoder(r.Body).Decode(&body)
		return body
	}
	refresh := func(token string) (int, map[string]any) {
		r, err := http.PostForm(iss.url+"/token", url.Values{"grant_type": {"refresh_token"}, "refresh_token": {token}, "client_id": {"app"}})
		if err != nil {
			t.Fatal(err)
		}
		var body map[string]any
		_ = json.NewDecoder(r.Body).Decode(&body)
		return r.StatusCode, body
	}
	sessions := func() []any {
		r, _ := http.Get(iss.url + "/test/sessions?sub=dave")
		var body map[string]any
		_ = json.NewDecoder(r.Body).Decode(&body)
		return body["families"].([]any)
	}
	first := login(url.Values{"test_access_ttl": {"2"}})
	if first["expires_in"] != float64(2) || first["refresh_token"] == nil {
		t.Fatalf("short-lived sign-in: %v", first)
	}
	_, claims, _ := decodeJWT(first["access_token"].(string))
	if int64(claims["exp"].(float64))-int64(claims["iat"].(float64)) != 2 {
		t.Fatalf("test_access_ttl not applied: %v", claims)
	}
	status, second := refresh(first["refresh_token"].(string))
	if status != http.StatusOK || second["refresh_token"] == first["refresh_token"] || second["id_token"] != nil {
		t.Fatalf("refresh must rotate: %d %v", status, second)
	}
	if status, _ := refresh(first["refresh_token"].(string)); status != http.StatusBadRequest {
		t.Fatal("reuse of a consumed refresh token accepted")
	}
	if status, _ := refresh(second["refresh_token"].(string)); status != http.StatusBadRequest {
		t.Fatal("reuse did not revoke the whole family")
	}
	fam := sessions()[0].(map[string]any)
	if fam["reused"] != true || fam["revoked"] != true || fam["refreshes"] != float64(1) {
		t.Fatalf("family state after reuse: %v", fam)
	}
	other := login(nil)
	if r, _ := http.PostForm(iss.url+"/revoke", url.Values{"token": {other["refresh_token"].(string)}}); r.StatusCode != http.StatusOK {
		t.Fatal("revocation endpoint refused")
	}
	if status, _ := refresh(other["refresh_token"].(string)); status != http.StatusBadRequest {
		t.Fatal("revoked refresh token still accepted")
	}
	good := login(nil)
	_, goodID, _ := decodeJWT(good["id_token"].(string))
	if goodID["nonce"] != "n-1" || goodID["aud"] != "app" || !verifyWithIssuer(t, iss, good["id_token"].(string)) {
		t.Fatalf("valid ID token: %v", goodID)
	}
	for _, mode := range idTokenModes {
		body := login(url.Values{"test_id_token": {mode}})
		raw := body["id_token"].(string)
		header, id, _ := decodeJWT(raw)
		bad := map[string]bool{
			"nonce-missing":  id["nonce"] == nil,
			"nonce-wrong":    id["nonce"] != nil && id["nonce"] != "n-1",
			"bad-signature":  header["kid"] == iss.current().kid && !verifyWithIssuer(t, iss, raw),
			"expired":        int64(id["exp"].(float64)) < time.Now().Unix()-60,
			"wrong-issuer":   id["iss"] != iss.url,
			"wrong-audience": id["aud"] != "app",
			"alg-none":       header["alg"] == "none",
		}[mode]
		if !bad {
			t.Fatalf("ID token mode %s not applied: %v %v", mode, header, id)
		}
	}
	noRole := login(url.Values{"test_roles": {""}})
	_, noRoleClaims, _ := decodeJWT(noRole["access_token"].(string))
	if roles, _ := noRoleClaims["roles"].([]any); len(roles) != 0 {
		t.Fatalf("test_roles= must give an access token without roles: %v", noRoleClaims["roles"])
	}
	before := iss.fetches
	if r, _ := http.Get(iss.url + "/jwks"); r.StatusCode != http.StatusOK || iss.fetches != before+1 {
		t.Fatal("downloads of the published keys are not counted")
	}
	r, _ := http.Get(iss.url + "/test/issued")
	var issued map[string][]string
	_ = json.NewDecoder(r.Body).Decode(&issued)
	text := strings.Join(issued["issued"], " ")
	for _, v := range []string{first["access_token"].(string), first["id_token"].(string), first["refresh_token"].(string)} {
		if !strings.Contains(text, v) {
			t.Fatal("a token given at sign-in is missing from /test/issued")
		}
	}
}

// The two issuers differ by audience and client too (AUT-8): issuer b refuses
// the client of issuer a, and mints for its own audience.
func TestIssuerProfilesDiffer(t *testing.T) {
	srv := httptest.NewServer(nil)
	defer srv.Close()
	set, mux, err := newIssuerSet(srv.URL)
	if err != nil {
		t.Fatal(err)
	}
	srv.Config.Handler = mux
	a, b := set.issuers["a"], set.issuers["b"]
	if a.audience == b.audience || a.clientID == b.clientID || a.alg == b.alg {
		t.Fatalf("issuers a and b must differ by audience, client and algorithm: %+v %+v", issuerProfiles["a"], issuerProfiles["b"])
	}
	_, _, claims := mustMint(t, b, mintRequest{Kind: "valid"})
	if claims["aud"] != b.audience {
		t.Fatalf("issuer b mints for audience %v, want %s", claims["aud"], b.audience)
	}
	client := &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	q := url.Values{"response_type": {"code"}, "client_id": {a.clientID}, "redirect_uri": {"http://back.test/cb"}, "scope": {"openid"},
		"state": {"s"}, "code_challenge": {"c"}, "code_challenge_method": {"S256"}}
	if resp, _ := client.Get(b.url + "/authorize?" + q.Encode()); resp.StatusCode != http.StatusBadRequest {
		t.Fatal("issuer b accepted the client of issuer a")
	}
	r, _ := http.Get(b.url + "/test/config")
	var conf map[string]string
	_ = json.NewDecoder(r.Body).Decode(&conf)
	if conf["audience"] != b.audience || conf["client_id"] != b.clientID {
		t.Fatalf("/test/config = %v", conf)
	}
}

// A refresh token used after its lifetime is refused (test_refresh_ttl).
func TestRefreshTokenExpires(t *testing.T) {
	iss, _ := newTestIssuer("http://issuer.test/a", "app-api", "ES256")
	fam := &family{ID: "f", Subject: "s", ClientID: testClientID, RefreshTTL: 1}
	clock := time.Now()
	iss.now = func() time.Time { return clock }
	rec := httptest.NewRecorder()
	iss.respondTokens(rec, fam, "n", "refresh")
	var body map[string]any
	_ = json.NewDecoder(rec.Body).Decode(&body)
	refresh := body["refresh_token"].(string)
	clock = clock.Add(2 * time.Second)
	req := httptest.NewRequest("POST", "/token", strings.NewReader(url.Values{"grant_type": {"refresh_token"}, "refresh_token": {refresh}, "client_id": {testClientID}}.Encode()))
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	rec = httptest.NewRecorder()
	iss.token(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expired refresh token accepted: %d", rec.Code)
	}
}
