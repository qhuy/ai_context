package main

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const sessionCookie = "__Host-session"

func webCases() []testCase {
	return []testCase{
		{id: "AUT-6", name: "session-cookie-not-readable", run: caseWebLogin},
		{id: "AUT-6", name: "csrf-required", run: caseWebCSRF},
		{id: "AUT-6", name: "state-checked", run: caseWebState},
		{id: "AUT-6", name: "id-token-checked", run: caseWebIDToken},
		{id: "AUT-6", name: "web-access-token-checked", run: caseWebAccessToken},
		{id: "AUT-3", name: "web-session-rights", run: caseWebRights},
		{id: "AUT-6", name: "refresh-rotated", run: caseWebRefresh},
		{id: "AUT-6", name: "session-ends-with-refresh", run: caseWebSessionEnds},
		{id: "AUT-6", name: "logout-revokes", run: caseWebLogout},
		{id: "OBS-1", name: "structured-logs", run: caseStructuredLogs},
		{id: "OBS-1", name: "metrics", run: caseMetrics},
		{id: "AUT-7", name: "security-events-logged", run: caseSecurityEvents},
		{id: "SEC-1", name: "auth-input-checked", run: caseAuthInput},
		{id: "AUT-7", name: "rate-limited-callback", run: caseRateLimit("/auth/callback?code=conformance&state=conformance")},
		{id: "AUT-7", name: "rate-limited-login", run: caseRateLimit("/auth/login")},
		{id: "CTR-1", name: "responses-match-contract", run: caseResponsesMatchContract},
	}
}

// webSession is a session opened by the web sign-in.
type webSession struct {
	subject      string
	cookies      []*http.Cookie // set by the callback
	loginCookies []*http.Cookie // set by /auth/login
	session      *http.Cookie
	csrf         string
}

// startLogin calls /auth/login and follows the identity provider until the
// callback address; extra test parameters of the issuer (test_access_ttl,
// test_id_token) are added to the authorization request.
func (s *suite) startLogin(subject string, extra url.Values) (*url.URL, []*http.Cookie, error) {
	r, err := s.do("GET", "/auth/login", nil)
	if err != nil {
		return nil, nil, err
	}
	if err := expectStatus(r, http.StatusFound, http.StatusSeeOther); err != nil {
		return nil, nil, err
	}
	authz, err := url.Parse(r.header.Get("Location"))
	if err != nil {
		return nil, nil, fmt.Errorf("/auth/login: invalid Location: %v", err)
	}
	q := authz.Query()
	wantClient, err := s.issuerSetting("client_id")
	if err != nil {
		return nil, nil, err
	}
	if q.Get("client_id") != wantClient || q.Get("redirect_uri") != strings.TrimRight(s.cfg.baseURL, "/")+"/auth/callback" {
		return nil, nil, fmt.Errorf("/auth/login does not use the configured client (OIDC_CLIENT_ID=%s) and callback (PUBLIC_BASE_URL/auth/callback): client_id=%q redirect_uri=%q",
			wantClient, q.Get("client_id"), q.Get("redirect_uri"))
	}
	if !contains(strings.Fields(q.Get("scope")), "openid") {
		return nil, nil, fmt.Errorf("/auth/login does not ask for an OpenID Connect sign-in (scope without openid): %q", q.Get("scope"))
	}
	if !strings.HasPrefix(authz.String(), s.cfg.issuerURL+"/") || q.Get("response_type") != "code" ||
		q.Get("code_challenge_method") != "S256" || q.Get("code_challenge") == "" || q.Get("state") == "" || q.Get("nonce") == "" {
		return nil, nil, fmt.Errorf("/auth/login does not start Authorization Code + PKCE S256 with state and nonce at the issuer: %s", authz)
	}
	q.Set("login_hint", subject)
	for k, v := range extra {
		q[k] = v
	}
	authz.RawQuery = q.Encode()
	idp, err := s.do("GET", authz.String(), nil)
	if err != nil {
		return nil, nil, err
	}
	if err := expectStatus(idp, http.StatusFound); err != nil {
		return nil, nil, fmt.Errorf("issuer refused the sign-in: %w", err)
	}
	callback, err := url.Parse(idp.header.Get("Location"))
	if err != nil {
		return nil, nil, err
	}
	s.remember(callback.Query().Get("code"))
	email, name := webIdentity(subject)
	s.rememberPersonal(email, name)
	return callback, (&http.Response{Header: r.header}).Cookies(), nil
}

func (s *suite) login(label string, extra url.Values) (*webSession, error) {
	subject := s.runID + "-web-" + label
	callback, loginCookies, err := s.startLogin(subject, extra)
	if err != nil {
		return nil, err
	}
	rid := s.runID + "-login-" + label
	r, err := s.do("GET", callback.String(), nil, cookies(loginCookies), header("X-Request-Id", rid))
	if err != nil {
		return nil, err
	}
	if err := expectStatus(r, http.StatusFound, http.StatusSeeOther); err != nil {
		return nil, fmt.Errorf("/auth/callback: %w", err)
	}
	s.expectEvent("auth.login.succeeded", rid)
	if loc := r.header.Get("Location"); strings.Contains(loc, "code=") || strings.Contains(loc, "token") || strings.Contains(loc, "eyJ") {
		return nil, fmt.Errorf("/auth/callback redirects with a code or a token in the URL: %s", loc)
	}
	ws := &webSession{subject: subject, loginCookies: loginCookies}
	for _, c := range (&http.Response{Header: r.header}).Cookies() {
		s.remember(c.Value)
		ws.cookies = append(ws.cookies, c)
		if c.Name == sessionCookie {
			ws.session = c
		}
	}
	if ws.session == nil {
		return nil, fmt.Errorf("/auth/callback sets no %s cookie: %v", sessionCookie, r.header.Values("Set-Cookie"))
	}
	sr, err := s.do("GET", "/auth/session", nil, cookies([]*http.Cookie{ws.session}))
	if err != nil {
		return nil, err
	}
	body, err := sr.json()
	if err != nil {
		return nil, err
	}
	ws.csrf, _ = body["csrfToken"].(string)
	if body["authenticated"] != true || ws.csrf == "" {
		return nil, fmt.Errorf("/auth/session does not report the open session with its CSRF token: %s", sr)
	}
	if err := s.notExposed(sr, ws); err != nil {
		return nil, err
	}
	s.syncIssued() // the tokens of this very sign-in are known before any exemption
	if s.knownSecret(ws.csrf) {
		return nil, fmt.Errorf("/auth/session gives as CSRF token a value already known as a session, a token or a code: the page can read it")
	}
	s.rememberCSRF(ws.csrf)
	return ws, nil
}

// notExposed: an answer readable by the page (JSON) never carries the value of
// the session cookie nor a token of the identity provider; the CSRF token is
// not the session itself (AUT-6: no session data readable by JavaScript).
func (s *suite) notExposed(r *response, ws *webSession) error {
	readable := string(pageReadable(r)) + string(decodedStrings(r.body)) // escaped values too
	if ws.csrf == ws.session.Value || strings.Contains(readable, ws.session.Value) {
		return fmt.Errorf("%s %s exposes the value of the session cookie to the page", r.method, r.path)
	}
	issued, err := s.issuedValues()
	if err != nil {
		return err
	}
	for _, v := range issued {
		if len(v) >= 16 && strings.Contains(readable, v) {
			return fmt.Errorf("%s %s exposes a token of the identity provider to the page", r.method, r.path)
		}
	}
	return nil
}

// issuedValues lists every token and code the issuer gave out.
func (s *suite) issuedValues() ([]string, error) {
	resp, err := s.client.Get(s.cfg.issuerURL + "/test/issued")
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	return decodeIssued(resp)
}

// caseWebLogin: the session cookie is HttpOnly (not readable by JavaScript),
// Secure, SameSite Lax or Strict, host-only; the session authenticates /v1.
func caseWebLogin(s *suite) error {
	ws, err := s.login("cookie", nil)
	if err != nil {
		return err
	}
	c := ws.session
	switch {
	case !c.HttpOnly:
		return fmt.Errorf("session cookie readable by JavaScript (HttpOnly missing)")
	case !c.Secure:
		return fmt.Errorf("session cookie without Secure")
	case c.SameSite != http.SameSiteLaxMode && c.SameSite != http.SameSiteStrictMode:
		return fmt.Errorf("session cookie without SameSite=Lax or Strict")
	case c.Path != "/" || c.Domain != "":
		return fmt.Errorf("session cookie must be host-only with Path=/ (prefix __Host-)")
	case strings.Count(c.Value, ".") == 2 && strings.HasPrefix(c.Value, "eyJ"):
		return fmt.Errorf("the session cookie carries the access token itself")
	}
	// No cookie readable by the page carries the session or a token of the
	// provider, whatever its form.
	issued, err := s.issuedValues()
	if err != nil {
		return err
	}
	for _, other := range append(append([]*http.Cookie{}, ws.cookies...), ws.loginCookies...) {
		if other.HttpOnly || other.Value == "" {
			continue
		}
		if strings.Contains(other.Value, ws.session.Value) {
			return fmt.Errorf("cookie %s, readable by JavaScript, carries the session", other.Name)
		}
		for _, v := range issued {
			if len(v) >= 16 && strings.Contains(other.Value, v) {
				return fmt.Errorf("cookie %s, readable by JavaScript, carries a token of the identity provider", other.Name)
			}
		}
	}
	me, err := s.do("GET", "/v1/me", nil, cookies([]*http.Cookie{ws.session}))
	if err != nil {
		return err
	}
	if err := expectStatus(me, http.StatusOK); err != nil {
		return fmt.Errorf("the session cookie does not authenticate /v1/me: %w", err)
	}
	if body, _ := me.json(); body["subject"] != ws.subject {
		return fmt.Errorf("the session is not the signed-in user: %s", me)
	}
	if err := s.notExposed(me, ws); err != nil {
		return err
	}
	anon, err := s.do("GET", "/auth/session", nil)
	if err != nil {
		return err
	}
	if body, err := anon.json(); err != nil || body["authenticated"] != false {
		return fmt.Errorf("/auth/session without cookie must answer authenticated=false: %s", anon)
	}
	return nil
}

// caseWebCSRF: with the session cookie, every state change without the CSRF
// token, or with a wrong one, is refused with 403 and has no effect.
func caseWebCSRF(s *suite) error {
	ws, err := s.login("csrf", nil)
	if err != nil {
		return err
	}
	jar := cookies([]*http.Cookie{ws.session})
	csrf := header("X-CSRF-Token", ws.csrf)
	snapshot := func() (string, error) {
		me, err := s.do("GET", "/v1/me", nil, jar)
		if err != nil {
			return "", err
		}
		out := string(me.body)
		if s.profile == "full" {
			list, err := s.do("GET", "/v1/notes?limit=100", nil, jar)
			if err != nil {
				return "", err
			}
			out += string(list.body)
		}
		return out, nil
	}
	type attempt struct {
		method, path string
		body         any
	}
	attempts := []attempt{{"DELETE", "/v1/me", nil}, {"POST", "/auth/logout", nil}}
	if s.profile == "full" {
		r, err := s.do("POST", "/v1/notes", map[string]string{"title": "with csrf"}, jar, csrf)
		if err != nil {
			return err
		}
		if err := expectStatus(r, http.StatusCreated); err != nil {
			return fmt.Errorf("state change with the right CSRF token refused: %w", err)
		}
		note, _ := r.json()
		id := fmt.Sprint(note["id"])
		attempts = append(attempts, attempt{"POST", "/v1/notes", map[string]string{"title": "forged"}},
			attempt{"PATCH", "/v1/notes/" + id, map[string]string{"title": "forged"}}, attempt{"DELETE", "/v1/notes/" + id, nil})
	}
	before, err := snapshot()
	if err != nil {
		return err
	}
	for _, a := range attempts {
		for _, token := range []string{"", "wrong-" + s.runID} {
			opts := []reqOpt{jar}
			if token != "" {
				opts = append(opts, header("X-CSRF-Token", token))
			}
			r, err := s.do(a.method, a.path, a.body, opts...)
			if err != nil {
				return err
			}
			if err := s.expectProblem(r, http.StatusForbidden, "csrf_failed"); err != nil {
				return fmt.Errorf("%s %s with the session cookie and CSRF token %q: %w", a.method, a.path, token, err)
			}
		}
	}
	after, err := snapshot()
	if err != nil {
		return err
	}
	if after != before {
		return fmt.Errorf("a state change refused for CSRF had an effect")
	}
	// The same changes with the right CSRF token succeed, and their effect is read back.
	if s.profile == "full" {
		path := attempts[len(attempts)-1].path
		r, err := s.do("PATCH", path, map[string]string{"title": "changed with csrf"}, jar, csrf)
		if err != nil {
			return err
		}
		got, err := s.do("GET", path, nil, jar)
		if err != nil {
			return err
		}
		if body, _ := got.json(); r.status != http.StatusOK || body["title"] != "changed with csrf" {
			return fmt.Errorf("PATCH with the session cookie and the right CSRF token is not applied: %s then %s", r, got)
		}
		if r, err = s.do("DELETE", path, nil, jar, csrf); err != nil {
			return err
		}
		if got, err = s.do("GET", path, nil, jar); err != nil {
			return err
		}
		if r.status != http.StatusNoContent || got.status != http.StatusNotFound {
			return fmt.Errorf("DELETE with the session cookie and the right CSRF token is not applied: %s then %s", r, got)
		}
	}
	kept := "" // a note still owned when the account is deleted
	if s.profile == "full" {
		created, err := s.do("POST", "/v1/notes", map[string]string{"title": "kept", "body": "kept"}, jar, csrf)
		if err != nil {
			return err
		}
		body, _ := created.json()
		if kept, _ = body["id"].(string); kept == "" {
			return fmt.Errorf("a note could not be created with the session cookie: %s", created)
		}
	}
	me, err := s.do("GET", "/v1/me", nil, jar)
	if err != nil {
		return err
	}
	old, _ := me.json()
	r, err := s.do("DELETE", "/v1/me", nil, jar, csrf)
	if err != nil {
		return err
	}
	again, err := s.do("GET", "/v1/me", nil, jar)
	if err != nil {
		return err
	}
	if body, _ := again.json(); r.status != http.StatusNoContent || again.status != http.StatusOK || body["id"] == old["id"] {
		return fmt.Errorf("DELETE /v1/me with the session cookie and the right CSRF token is not applied: %s then %s", r, again)
	}
	if kept != "" {
		if err := s.notesGone(cookies([]*http.Cookie{ws.session}), kept); err != nil {
			return fmt.Errorf("account deleted with the session cookie: %w", err)
		}
	}
	return nil
}

// caseWebState: a callback whose state differs from the one of the login is
// refused and opens no session.
func caseWebState(s *suite) error {
	callback, loginCookies, err := s.startLogin(s.runID+"-web-state", nil)
	if err != nil {
		return err
	}
	q := callback.Query()
	q.Set("state", "forged-"+s.runID)
	callback.RawQuery = q.Encode()
	rid := s.runID + "-login-failed"
	r, err := s.do("GET", callback.String(), nil, cookies(loginCookies), header("X-Request-Id", rid))
	if err != nil {
		return err
	}
	s.expectEvent("auth.login.failed", rid)
	if err := s.expectProblem(r, http.StatusBadRequest, "bad_request"); err != nil {
		return fmt.Errorf("callback with a forged state: %w", err)
	}
	if err := noSession(r, "a forged state"); err != nil {
		return err
	}
	// The state is bound to the browser that started the sign-in: a valid
	// callback presented without its cookies, or with those of another
	// sign-in, is refused.
	other, otherCookies, err := s.startLogin(s.runID+"-web-state-other", nil)
	if err != nil {
		return err
	}
	_ = other
	for _, try := range []struct {
		name string
		jar  []*http.Cookie
	}{{"without the cookies of its sign-in", nil}, {"with the cookies of another sign-in", otherCookies}} {
		callback, _, err := s.startLogin(s.runID+"-web-state-bound", nil)
		if err != nil {
			return err
		}
		r, err := s.do("GET", callback.String(), nil, cookies(try.jar))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusBadRequest, "bad_request"); err != nil {
			return fmt.Errorf("valid callback %s: %w", try.name, err)
		}
		if err := noSession(r, "a callback "+try.name); err != nil {
			return err
		}
	}
	return nil
}

func noSession(r *response, cause string) error {
	for _, c := range (&http.Response{Header: r.header}).Cookies() {
		if c.Name == sessionCookie && c.Value != "" && c.MaxAge >= 0 {
			return fmt.Errorf("%s opened a session", cause)
		}
	}
	return nil
}

// caseWebAccessToken: a faulty access token received from the identity
// provider in the web flow, at the sign-in or at a refresh, never grants an
// authenticated access: the callback refuses it, or the session it opens
// answers 401. Every faulty kind of AUT-1 is tried at both steps.
func caseWebAccessToken(s *suite) error {
	var faulty []string
	for _, kind := range tokenKinds {
		if kind != "valid" {
			faulty = append(faulty, kind)
		}
	}
	for _, kind := range faulty {
		callback, loginCookies, err := s.startLogin(fmt.Sprintf("%s-web-access-%s", s.runID, kind), url.Values{"test_access_kind": {kind}})
		if err != nil {
			return err
		}
		r, err := s.do("GET", callback.String(), nil, cookies(loginCookies))
		if err != nil {
			return err
		}
		var session *http.Cookie
		for _, c := range (&http.Response{Header: r.header}).Cookies() {
			if c.Name == sessionCookie && c.Value != "" && c.MaxAge >= 0 {
				session = c
			}
		}
		if session == nil {
			continue // refused at the callback
		}
		me, err := s.do("GET", "/v1/me", nil, cookies([]*http.Cookie{session}))
		if err != nil {
			return err
		}
		if me.status != http.StatusUnauthorized {
			return fmt.Errorf("a sign-in whose access token is %s opened a session that answers %d on /v1/me (want no session or 401)", kind, me.status)
		}
	}
	// At the refresh: every session starts valid, with access tokens of two
	// seconds; after one shared wait, each refresh brings a faulty token.
	sessions := map[string]*webSession{}
	for _, kind := range faulty {
		ws, err := s.loginBeforeExpiry("refresh-"+kind, url.Values{"test_access_ttl": {"2"}, "test_refresh_access_kind": {kind}})
		if err != nil {
			return err
		}
		sessions[kind] = ws
	}
	time.Sleep(2500 * time.Millisecond)
	for _, kind := range faulty {
		me, err := s.do("GET", "/v1/me", nil, cookies([]*http.Cookie{sessions[kind].session}))
		if err != nil {
			return err
		}
		if me.status != http.StatusUnauthorized {
			return fmt.Errorf("after a refresh whose new access token is %s, the session answers %d on /v1/me (want 401)", kind, me.status)
		}
	}
	return nil
}

// loginBeforeExpiry signs in with an access token of two seconds. On a loaded
// machine the token can expire before the sign-in ends, and the back is then
// right to end the session: only a sign-in that took a second or more is tried
// again, twice at most. A back that refuses at once still fails.
func (s *suite) loginBeforeExpiry(label string, extra url.Values) (*webSession, error) {
	for try := 1; ; try++ {
		began := time.Now()
		ws, err := s.login(fmt.Sprintf("%s-%d", label, try), extra)
		if err == nil || time.Since(began) < time.Second || try == 3 {
			return ws, err
		}
	}
}

// caseWebIDToken: an ID token whose nonce is missing or wrong, badly signed,
// expired, of another issuer or audience, or of algorithm none, is refused at
// the callback and opens no session.
func caseWebIDToken(s *suite) error {
	for _, mode := range idTokenModes {
		callback, loginCookies, err := s.startLogin(s.runID+"-web-"+mode, url.Values{"test_id_token": {mode}})
		if err != nil {
			return err
		}
		r, err := s.do("GET", callback.String(), nil, cookies(loginCookies))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusBadRequest, "bad_request"); err != nil {
			return fmt.Errorf("callback with an ID token %s: %w", mode, err)
		}
		if err := noSession(r, "an ID token "+mode); err != nil {
			return err
		}
	}
	return nil
}

// issuerFamilies reads the refresh token families of a subject at the issuer.
func (s *suite) issuerFamilies(subject string) ([]family, error) {
	resp, err := s.client.Get(s.cfg.issuerURL + "/test/sessions?sub=" + url.QueryEscape(subject))
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	var body struct {
		Families []family `json:"families"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&body); err != nil {
		return nil, err
	}
	return body.Families, nil
}

// caseWebRefresh: with access tokens of two seconds, the session keeps working
// because the back refreshes them, using each new refresh token once
// (rotation): a reused one would revoke the family at the issuer.
func caseWebRefresh(s *suite) error {
	ws, err := s.login("refresh", url.Values{"test_access_ttl": {"2"}})
	if err != nil {
		return err
	}
	jar := cookies([]*http.Cookie{ws.session})
	for i := 1; i <= 2; i++ {
		time.Sleep(2500 * time.Millisecond)
		rid := fmt.Sprintf("%s-refresh-%d", s.runID, i)
		s.expectEvent("auth.token.refreshed", rid)
		me, err := s.do("GET", "/v1/me", nil, jar, header("X-Request-Id", rid))
		if err != nil {
			return err
		}
		if me.status != http.StatusOK {
			return fmt.Errorf("the session stops after its access token expired (refresh %d): %s", i, me)
		}
	}
	fams, err := s.issuerFamilies(ws.subject)
	if err != nil {
		return err
	}
	if len(fams) != 1 || fams[0].Refreshes < 2 || fams[0].Reused || fams[0].Revoked {
		return fmt.Errorf("refresh tokens not rotated (expected two refreshes, no reuse, no revocation): %+v", fams)
	}
	return nil
}

// caseWebLogout: logout revokes the session on the server and its refresh
// token at the identity provider, not only the cookie.
func caseWebLogout(s *suite) error {
	ws, err := s.login("logout", nil)
	if err != nil {
		return err
	}
	jar := cookies([]*http.Cookie{ws.session})
	rid := s.runID + "-logout"
	r, err := s.do("POST", "/auth/logout", nil, jar, header("X-CSRF-Token", ws.csrf), header("X-Request-Id", rid))
	if err != nil {
		return err
	}
	if err := expectStatus(r, http.StatusNoContent); err != nil {
		return err
	}
	s.expectEvent("auth.session.revoked", rid)
	cleared := false
	for _, c := range (&http.Response{Header: r.header}).Cookies() {
		if c.Name == sessionCookie && (c.MaxAge < 0 || c.Value == "") {
			cleared = true
		}
	}
	if !cleared {
		return fmt.Errorf("logout does not clear the session cookie")
	}
	me, err := s.do("GET", "/v1/me", nil, jar)
	if err != nil {
		return err
	}
	if err := s.expectUnauthenticated(me); err != nil {
		return fmt.Errorf("the session still works after logout (not revoked on the server): %w", err)
	}
	fams, err := s.issuerFamilies(ws.subject)
	if err != nil {
		return err
	}
	if len(fams) != 1 || !fams[0].Revoked {
		return fmt.Errorf("logout does not revoke the refresh token at the identity provider: %+v", fams)
	}
	return nil
}

func caseStructuredLogs(s *suite) error {
	events, err := s.logLines()
	if err != nil {
		return err
	}
	if len(events) == 0 {
		return fmt.Errorf("the log of the back is empty")
	}
	return nil
}

// securityEvents are the events of the security log (stack-auth.md): sign-in,
// failure, rotation, revocation and refused access. Each is a JSON log event
// whose field "event" carries the name, with the request id.
var securityEvents = []string{
	"auth.login.succeeded", "auth.login.failed", "auth.token.refreshed", "auth.session.revoked", "auth.access.denied",
}

// expectEvent records that the request carrying this id must produce this
// security event.
func (s *suite) expectEvent(name, requestID string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if _, set := s.events[name]; !set {
		s.events[name] = requestID
	}
}

// eventProducers run, on their own, the scenario that must produce each
// security event (used when that scenario was not selected).
var eventProducers = map[string]func(s *suite) error{
	"auth.login.succeeded": func(s *suite) error { _, err := s.login("event", nil); return err },
	"auth.login.failed":    caseWebState,
	"auth.token.refreshed": caseWebRefresh,
	"auth.session.revoked": caseWebLogout,
	"auth.access.denied": func(s *suite) error {
		token, err := s.mint("expired", s.runID+"-event", nil, "", "")
		if err != nil {
			return err
		}
		rid := s.runID + "-denied-event"
		s.expectEvent("auth.access.denied", rid)
		_, err = s.do("GET", "/v1/me", nil, bearer(token), header("X-Request-Id", rid))
		return err
	},
}

// caseSecurityEvents: each security event is written by the very request that
// caused it (field event, and request_id equal to the id the suite sent).
func caseSecurityEvents(s *suite) error {
	events, err := s.logLines()
	if err != nil {
		return err
	}
	var missing []string
	for _, name := range securityEvents {
		s.mu.Lock()
		_, expected := s.events[name]
		s.mu.Unlock()
		if !expected { // its scenario was not selected (--only): run it here
			if err := eventProducers[name](s); err != nil {
				return fmt.Errorf("scenario producing %s: %w", name, err)
			}
			if events, err = s.logLines(); err != nil {
				return err
			}
		}
		s.mu.Lock()
		rid := s.events[name]
		s.mu.Unlock()
		found := false
		for _, e := range events {
			if e["event"] == name && e["request_id"] == rid {
				found = true
				break
			}
		}
		if !found {
			missing = append(missing, name+" for request "+rid)
		}
	}
	if len(missing) > 0 {
		return fmt.Errorf("security log events missing (field event, request_id of the request that caused it): %s", strings.Join(missing, ", "))
	}
	return nil
}

var requestsTotal = regexp.MustCompile(`(?m)^http_requests_total(\{[^}]*\})? ([0-9.eE+]+)`)

// metricsSum reads the sum of the samples of http_requests_total.
func (s *suite) metricsSum() (float64, *response, error) {
	resp, err := s.client.Get(s.cfg.metricsURL)
	if err != nil {
		return 0, nil, err
	}
	defer resp.Body.Close()
	const limit = 4 << 20
	body, err := io.ReadAll(io.LimitReader(resp.Body, limit+1))
	if err == nil && len(body) > limit { // never judge a part of the answer as the whole
		err = fmt.Errorf("the answer is larger than %d bytes, it cannot be checked to its end", limit)
	}
	if err != nil {
		err = fmt.Errorf("metrics: the answer cannot be read to its end: %v", err)
		s.mu.Lock()
		s.metricsReadErr = err // the confidentiality checks fail too (AUT-7, PRV-1)
		s.mu.Unlock()
		return 0, nil, err
	}
	r := &response{method: "GET", path: s.cfg.metricsURL, status: resp.StatusCode, header: resp.Header, body: body}
	s.mu.Lock()
	s.metricsSeen = append(s.metricsSeen, r) // every reading is searched for secrets (AUT-7, PRV-1)
	s.mu.Unlock()
	sum, samples := 0.0, 0
	for _, m := range requestsTotal.FindAllStringSubmatch(string(r.body), -1) {
		v, err := strconv.ParseFloat(m[2], 64)
		if err == nil {
			sum += v
			samples++
		}
	}
	if r.status != http.StatusOK || samples == 0 || !strings.Contains(string(r.body), "# TYPE http_requests_total counter") {
		return 0, r, fmt.Errorf("metrics enabled but no http_requests_total counter sample: %s", r)
	}
	return sum, r, nil
}

// caseMetrics: when enabled, the counter http_requests_total is exposed in the
// Prometheus text format and grows with the traffic; when disabled, nothing is
// served. Without CONFORMANCE_METRICS_URL (run against an URL), the case is
// reported skipped; exec always checks both states.
// probeMetricsOff reads the disabled metrics address once per pass: status 0
// when nothing listens (connection refused, the only absence accepted); any
// other failure, or an answer that cannot be read whole, is kept and fails
// the confidentiality checks; an answer is kept for them (AUT-6, AUT-7, PRV-1).
func (s *suite) probeMetricsOff() (int, error) {
	s.mu.Lock()
	if s.metricsProbed {
		status, err := s.metricsOffStatus, s.metricsReadErr
		s.mu.Unlock()
		return status, err
	}
	s.metricsProbed = true
	s.mu.Unlock()
	keep := func(err error) (int, error) {
		err = fmt.Errorf("metrics disabled: the answer of %s cannot be read to its end: %v", s.cfg.metricsURL, err)
		s.mu.Lock()
		s.metricsReadErr = err
		s.mu.Unlock()
		return 0, err
	}
	resp, err := s.client.Get(s.cfg.metricsURL)
	if err != nil {
		if connRefused(err) {
			return 0, nil // nothing listens: nothing is served
		}
		return keep(err) // accepted, then cut or silent: never taken for an absence
	}
	defer resp.Body.Close()
	const limit = 1 << 20
	body, err := io.ReadAll(io.LimitReader(resp.Body, limit+1))
	if err == nil && len(body) > limit {
		err = fmt.Errorf("the answer is larger than %d bytes, it cannot be checked to its end", limit)
	}
	if err != nil {
		return keep(err)
	}
	off := &response{method: "GET", path: s.cfg.metricsURL, status: resp.StatusCode, header: resp.Header, body: body}
	s.mu.Lock()
	if s.selected("AUT-6") { // its answer is searched for secrets as any other (AUT-6)
		s.answers = append(s.answers, off)
	}
	s.metricsSeen = append(s.metricsSeen, off) // and for tokens and personal data (AUT-7, PRV-1)
	s.metricsOffStatus = resp.StatusCode
	s.mu.Unlock()
	return resp.StatusCode, nil
}

func caseMetrics(s *suite) error {
	if s.cfg.metricsURL == "" {
		return errSkip("CONFORMANCE_METRICS_URL not set: run with exec to check the metrics")
	}
	if !s.cfg.metricsOn {
		status, err := s.probeMetricsOff()
		if err != nil {
			return err
		}
		if status != 0 && status != http.StatusNotFound {
			return fmt.Errorf("metrics disabled but %s answers %d", s.cfg.metricsURL, status)
		}
		return nil
	}
	before, _, err := s.metricsSum()
	if err != nil {
		return err
	}
	for i := 0; i < 5; i++ {
		if _, err := s.do("GET", "/healthz", nil); err != nil {
			return err
		}
	}
	after, _, err := s.metricsSum()
	if err != nil {
		return err
	}
	if after < before+5 {
		return fmt.Errorf("http_requests_total does not count the traffic: %.0f before five requests, %.0f after", before, after)
	}
	return nil
}

// caseRateLimit: a sensitive endpoint answers 429 with Retry-After within 200
// calls; each endpoint is proven on its own.
func caseRateLimit(path string) func(s *suite) error {
	return func(s *suite) error {
		for i := 1; i <= 200; i++ {
			r, err := s.do("GET", path, nil)
			if err != nil {
				return err
			}
			if r.status == http.StatusTooManyRequests {
				if err := s.checkProblem(r, "rate_limited"); err != nil {
					return err
				}
				if v, err := strconv.Atoi(r.header.Get("Retry-After")); err != nil || v <= 0 {
					return fmt.Errorf("429 without a positive Retry-After: %s", r)
				}
				return nil
			}
			if r.status >= 500 {
				return fmt.Errorf("unexpected answer before the limit: %s", r)
			}
		}
		return fmt.Errorf("200 calls to %s without any 429: no rate limit", strings.SplitN(path, "?", 2)[0])
	}
}

// caseWebRights: through the session cookie too, with a valid CSRF token, a
// session without the role user (no role, or another role) is refused with 403
// on every protected operation, on a note of its own subject, and changes
// nothing; another user's notes stay invisible on every page (AUT-3 on each
// way in).
func caseWebRights(s *suite) error {
	var errs []string
	for _, roles := range []string{"", "reader"} {
		label := "norole"
		if roles != "" {
			label = "role-" + roles
		}
		ws, err := s.login(label, url.Values{"test_roles": {roles}})
		if err != nil {
			return err
		}
		jar, csrf := cookies([]*http.Cookie{ws.session}), header("X-CSRF-Token", ws.csrf)
		// The same subject with the role, through a bearer token, owns a note and
		// reads the data before and after: a refused request changes nothing.
		withRole, err := s.mint("valid", ws.subject, nil, "", "")
		if err != nil {
			return err
		}
		noteID := randomUUID()
		if s.profile == "full" {
			note, err := s.createNote(withRole, "own note of "+label, "kept")
			if err != nil {
				return err
			}
			noteID = fmt.Sprint(note["id"])
		}
		stateOf := func() (string, error) {
			me, err := s.me(withRole)
			if err != nil {
				return "", err
			}
			out := fmt.Sprint(me["id"])
			if s.profile == "full" {
				r, err := s.do("GET", "/v1/notes?limit=100", nil, bearer(withRole))
				if err != nil {
					return "", err
				}
				out += string(r.body)
			}
			return out, nil
		}
		before, err := stateOf()
		if err != nil {
			return err
		}
		for _, op := range s.contract.operations() {
			if op.isPublic() {
				continue
			}
			var body any
			if op.node["requestBody"] != nil {
				body = map[string]string{"title": "changed by a session without the role"}
			}
			r, err := s.do(strings.ToUpper(op.method), concretePath(op.path, noteID), body, jar, csrf)
			if err != nil {
				return err
			}
			if err := s.expectProblem(r, http.StatusForbidden, "forbidden"); err != nil {
				errs = append(errs, fmt.Sprintf("%s with a session of roles %q: %v", op, roles, err))
			}
			if op.method == "get" {
				if err := s.expectHead(concretePath(op.path, noteID), op.path, []int{http.StatusForbidden}, jar); err != nil {
					errs = append(errs, fmt.Sprintf("session of roles %q: %v", roles, err))
				}
			}
		}
		if after, err := stateOf(); err != nil {
			return err
		} else if after != before {
			errs = append(errs, fmt.Sprintf("requests refused to a session of roles %q changed its data", roles))
		}
	}
	if s.profile == "full" {
		owner, err := s.newUser("webowner", nil)
		if err != nil {
			return err
		}
		note, err := s.createNote(owner.token, "owned through a bearer token", "")
		if err != nil {
			return err
		}
		noteID := fmt.Sprint(note["id"])
		other, err := s.login("other", nil)
		if err != nil {
			return err
		}
		ojar, ocsrf := cookies([]*http.Cookie{other.session}), header("X-CSRF-Token", other.csrf)
		for i := 0; i < 3; i++ { // several pages of its own notes
			r, err := s.do("POST", "/v1/notes", map[string]string{"title": fmt.Sprintf("own %d", i)}, ojar, ocsrf)
			if err != nil {
				return err
			}
			if err := expectStatus(r, http.StatusCreated); err != nil {
				return err
			}
		}
		for _, try := range []struct {
			method string
			body   any
		}{{"GET", nil}, {"PATCH", map[string]string{"title": "taken through a session"}}, {"DELETE", nil}} {
			r, err := s.do(try.method, "/v1/notes/"+noteID, try.body, ojar, ocsrf)
			if err != nil {
				return err
			}
			if r.status != http.StatusNotFound && r.status != http.StatusForbidden {
				errs = append(errs, "another user's note is not refused through a session: "+r.String())
			}
		}
		if err := s.expectHead("/v1/notes/"+noteID, "/v1/notes/{id}", []int{http.StatusNotFound, http.StatusForbidden}, ojar); err != nil {
			errs = append(errs, "another user's note through a session: "+err.Error())
		}
		pages, err := s.listPages(2, ojar)
		if err != nil {
			return err
		}
		if len(pages) != 3 {
			errs = append(errs, fmt.Sprintf("the pages of a session list %d notes instead of its 3", len(pages)))
		}
		for _, n := range pages {
			if n["id"] == noteID {
				errs = append(errs, "a page of the list through a session shows another user's note")
			}
		}
		r, err := s.do("GET", "/v1/notes/"+noteID, nil, bearer(owner.token))
		if err != nil {
			return err
		}
		if got, _ := r.json(); r.status != http.StatusOK || got["title"] != "owned through a bearer token" {
			errs = append(errs, "a session changed or deleted another user's note: "+r.String())
		}
	}
	if len(errs) > 0 {
		return fmt.Errorf("%s", strings.Join(errs, "; "))
	}
	return nil
}

// caseWebSessionEnds: the web session lives no longer than the refresh token
// of the provider: once it expired (two seconds here), the session no longer
// authenticates and reports itself closed.
func caseWebSessionEnds(s *suite) error {
	ws, err := s.login("ends", url.Values{"test_access_ttl": {"1"}, "test_refresh_ttl": {"2"}})
	if err != nil {
		return err
	}
	time.Sleep(3500 * time.Millisecond)
	jar := cookies([]*http.Cookie{ws.session})
	me, err := s.do("GET", "/v1/me", nil, jar)
	if err != nil {
		return err
	}
	if err := s.expectUnauthenticated(me); err != nil {
		return fmt.Errorf("the session still authenticates after its refresh token expired: %w", err)
	}
	sr, err := s.do("GET", "/auth/session", nil, jar)
	if err != nil {
		return err
	}
	if body, err := sr.json(); err != nil || body["authenticated"] != false {
		return fmt.Errorf("/auth/session still reports an open session after its refresh token expired: %s", sr)
	}
	return nil
}

// caseAuthInput: the public entry points of the sign-in validate their input
// (SEC-1, any profile): /auth/login takes no parameter and emits a state of at
// most 512 characters; /auth/callback takes code, state, iss and
// session_state only, bounded, with iss equal to the issuer, and refuses
// before any exchange of the code. Each faulty callback is otherwise valid
// (fresh sign-in, right cookies, a code the issuer would still exchange), and
// each bound has its own fault: the code of 2049 characters is a real code of
// the issuer, the state of 513 characters starts with the emitted state, so
// the refusal can only come from the check under test.
func caseAuthInput(s *suite) error {
	r, err := s.do("GET", "/auth/login?return_to=https%3A%2F%2Fevil.example", nil)
	if err != nil {
		return err
	}
	if err := s.expectProblem(r, http.StatusBadRequest, "bad_request"); err != nil {
		return fmt.Errorf("/auth/login with an unknown parameter: %w", err)
	}
	faults := []struct {
		name  string
		extra url.Values // issuer test parameters of the sign-in
		apply func(q url.Values)
	}{
		{"an unknown parameter", nil, func(q url.Values) { q.Set("debug", "1") }},
		{"a real code of 2049 characters", url.Values{"test_code_length": {"2049"}}, nil},
		{"a state of 513 characters that starts with the emitted state", nil, func(q url.Values) {
			st := q.Get("state")
			q.Set("state", st+strings.Repeat("s", max(1, 513-len(st))))
		}},
		{"a session_state of 513 characters", nil, func(q url.Values) { q.Set("session_state", strings.Repeat("s", 513)) }},
		{"the iss of another issuer", nil, func(q url.Values) { q.Set("iss", "https://wrong-issuer.invalid/realms/app") }},
	}
	for i, f := range faults {
		callback, loginCookies, err := s.startLogin(fmt.Sprintf("%s-web-input-%d", s.runID, i), f.extra)
		if err != nil {
			return err
		}
		q := callback.Query()
		if q.Get("iss") == "" || q.Get("session_state") == "" {
			return fmt.Errorf("the issuer did not add iss and session_state to the callback")
		}
		if n := len(q.Get("state")); n > 512 {
			return fmt.Errorf("/auth/login emits a state of %d characters, above the bound of 512 in the contract", n)
		}
		code := q.Get("code")
		if f.extra.Has("test_code_length") && len(code) != 2049 {
			return fmt.Errorf("the issuer did not produce a code of 2049 characters (got %d)", len(code))
		}
		if f.apply != nil {
			f.apply(q)
		}
		callback.RawQuery = q.Encode()
		r, err := s.do("GET", callback.String(), nil, cookies(loginCookies))
		if err != nil {
			return err
		}
		if err := s.expectProblem(r, http.StatusBadRequest, "bad_request"); err != nil {
			return fmt.Errorf("callback with %s: %w", f.name, err)
		}
		if err := noSession(r, "a callback with "+f.name); err != nil {
			return err
		}
		pending, err := s.codePending(code)
		if err != nil {
			return err
		}
		if !pending {
			return fmt.Errorf("callback with %s: the code was exchanged with the identity provider before the refusal", f.name)
		}
	}
	return nil
}
