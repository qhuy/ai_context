package auth

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"sync"
	"time"
)

// Provider reads the OpenID Connect discovery document of the issuer once,
// on first use. The read is shared by every caller and detached from them
// (bounded to five seconds): a cancelled caller returns at once without
// cancelling it for the others. A failure is shared too, and the document is
// read again only after a delay that doubles at each failure (one second to
// thirty), so a provider that is down is not called in a loop.
type Provider struct {
	issuer    string
	discovery string // address of the discovery document
	client    *http.Client
	now       func() time.Time

	mu       sync.Mutex // guards the fields below
	doc      *discovery
	inflight *flight
	failures int
	lastErr  error
	retryAt  time.Time
}

type discovery struct {
	Issuer     string `json:"issuer"`
	Authorize  string `json:"authorization_endpoint"`
	Token      string `json:"token_endpoint"`
	Revocation string `json:"revocation_endpoint"`
	JWKS       string `json:"jwks_uri"`
}

// Retry delays after a failed discovery.
const (
	discoveryFirstDelay = time.Second
	discoveryMaxDelay   = 30 * time.Second
)

// NewProvider returns the provider of issuer; discoveryURL, when not empty,
// is where its discovery document is read (it must still name issuer).
func NewProvider(issuer, discoveryURL string, client *http.Client) *Provider {
	if discoveryURL == "" { // OpenID Connect Discovery § 4: the issuer without its trailing slash
		discoveryURL = strings.TrimRight(issuer, "/") + "/.well-known/openid-configuration"
	}
	return &Provider{issuer: issuer, discovery: discoveryURL, client: client, now: time.Now}
}

func (p *Provider) metadata(ctx context.Context) (*discovery, error) {
	p.mu.Lock()
	if p.doc != nil {
		doc := p.doc
		p.mu.Unlock()
		return doc, nil
	}
	f := p.inflight
	if f == nil {
		if p.now().Before(p.retryAt) {
			err := p.lastErr
			p.mu.Unlock()
			return nil, err
		}
		f = &flight{done: make(chan struct{})}
		p.inflight = f
		go p.read(context.WithoutCancel(ctx), f)
	}
	p.mu.Unlock()
	select {
	case <-f.done:
		if f.err != nil {
			return nil, f.err
		}
		p.mu.Lock()
		defer p.mu.Unlock()
		return p.doc, nil
	case <-ctx.Done():
		return nil, ctx.Err()
	}
}

// read downloads the document for every caller waiting on f.
func (p *Provider) read(ctx context.Context, f *flight) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	doc, err := p.fetch(ctx)
	p.mu.Lock()
	if err == nil {
		p.doc, p.failures, p.lastErr = doc, 0, nil
	} else {
		p.failures++
		delay := discoveryMaxDelay
		if p.failures <= 5 {
			delay = min(discoveryMaxDelay, discoveryFirstDelay<<(p.failures-1))
		}
		p.lastErr, p.retryAt = err, p.now().Add(delay)
	}
	p.inflight = nil
	f.err = err
	p.mu.Unlock()
	close(f.done)
}

func (p *Provider) fetch(ctx context.Context) (*discovery, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, p.discovery, nil)
	if err != nil {
		return nil, fmt.Errorf("discovery request: %w", err)
	}
	resp, err := p.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("discovery: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("discovery: status %d", resp.StatusCode)
	}
	var doc discovery
	if err := json.NewDecoder(io.LimitReader(resp.Body, 1<<20)).Decode(&doc); err != nil {
		return nil, fmt.Errorf("discovery document: %w", err)
	}
	// OpenID Connect Discovery § 4.3: the document must name this very issuer.
	if doc.Issuer != p.issuer || doc.Authorize == "" || doc.Token == "" {
		return nil, errors.New("discovery document does not match the configured issuer")
	}
	return &doc, nil
}

// JWKSURL returns the jwks_uri of the discovery document.
func (p *Provider) JWKSURL(ctx context.Context) (string, error) {
	doc, err := p.metadata(ctx)
	if err != nil {
		return "", err
	}
	if doc.JWKS == "" {
		return "", errors.New("discovery document has no jwks_uri")
	}
	return doc.JWKS, nil
}
