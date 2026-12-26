package notify

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"sync"
	"time"

	"golang.org/x/oauth2"
	"golang.org/x/oauth2/jwt"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const messagingScope = "https://www.googleapis.com/auth/firebase.messaging"

//go:generate go tool moq -rm -out notifymock/access_tokens_mock.go -pkg notifymock . AccessTokens:MockAccessTokens
type AccessTokens interface {
	AccessToken(ctx context.Context) (string, error)
}

type ServiceAccountTokens struct {
	credentials *jwt.Config
	client      *http.Client
	timeout     time.Duration

	mu     sync.Mutex
	cached *oauth2.Token
}

var _ AccessTokens = (*ServiceAccountTokens)(nil)

func NewServiceAccountTokens(account config.ServiceAccount, client *http.Client, timeout time.Duration) *ServiceAccountTokens {
	return &ServiceAccountTokens{
		credentials: &jwt.Config{
			Email:        account.ClientEmail,
			PrivateKey:   []byte(account.PrivateKey),
			PrivateKeyID: account.PrivateKeyID,
			Scopes:       []string{messagingScope},
			TokenURL:     account.TokenURI,
		},
		client:  client,
		timeout: timeout,
	}
}

func (s *ServiceAccountTokens) AccessToken(ctx context.Context) (string, error) {
	if token := s.load(); token.Valid() {
		return token.AccessToken, nil
	}

	token, err := s.fetch(ctx)
	if err != nil {
		return "", err
	}
	s.save(token)

	return token.AccessToken, nil
}

func (s *ServiceAccountTokens) fetch(ctx context.Context) (*oauth2.Token, error) {
	fetchCtx, cancel := context.WithTimeout(ctx, s.timeout)
	defer cancel()

	client := *s.client
	client.Transport = contextTransport{ctx: fetchCtx, base: s.client.Transport}
	token, err := s.credentials.TokenSource(context.WithValue(fetchCtx, oauth2.HTTPClient, &client)).Token()
	if fetchCtx.Err() != nil {
		return nil, fmt.Errorf("fetch access token: %w", fetchCtx.Err())
	}
	if isRefused(err) {
		return nil, fmt.Errorf("fetch access token: %w: %w", ErrConfiguration, err)
	}
	if err != nil {
		return nil, fmt.Errorf("fetch access token: %w", err)
	}

	return token, nil
}

func isRefused(err error) bool {
	var answer *oauth2.RetrieveError
	if !errors.As(err, &answer) {
		return false
	}

	return isClientError(answer.Response.StatusCode)
}

// isClientError leaves out the client errors that pass by themselves.
func isClientError(status int) bool {
	if status == http.StatusRequestTimeout || status == http.StatusTooManyRequests {
		return false
	}

	return status >= http.StatusBadRequest && status < http.StatusInternalServerError
}

func (s *ServiceAccountTokens) load() *oauth2.Token {
	s.mu.Lock()
	defer s.mu.Unlock()

	return s.cached
}

func (s *ServiceAccountTokens) save(token *oauth2.Token) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.cached = token
}

// contextTransport makes token requests cancellable: the oauth2 package sends them without a context.
type contextTransport struct {
	ctx  context.Context
	base http.RoundTripper
}

func (t contextTransport) RoundTrip(request *http.Request) (*http.Response, error) {
	base := t.base
	if base == nil {
		base = http.DefaultTransport
	}

	return base.RoundTrip(request.WithContext(t.ctx))
}
