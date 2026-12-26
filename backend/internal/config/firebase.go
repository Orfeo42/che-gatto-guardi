package config

import (
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"errors"
	"os"
	"regexp"
)

const (
	firebaseServiceAccountEnv = "FIREBASE_SERVICE_ACCOUNT"
	firebaseProjectIDEnv      = "FIREBASE_PROJECT_ID"
	firebaseAPIKeyEnv         = "FIREBASE_API_KEY"
	firebaseSenderIDEnv       = "FIREBASE_SENDER_ID"
	firebaseWebAppIDEnv       = "FIREBASE_WEB_APP_ID"
	firebaseWebVapidKeyEnv    = "FIREBASE_WEB_VAPID_KEY"
	firebaseAndroidAppIDEnv   = "FIREBASE_ANDROID_APP_ID"

	serviceAccountType = "service_account"
	senderIDPattern    = "^[0-9]+$"
)

var (
	ErrInvalidServiceAccount = errors.New("invalid service account key")
	ErrServiceAccountProject = errors.New("service account key of another project")
	ErrInvalidSenderID       = errors.New("invalid sender id")
)

var senderIDRegexp = regexp.MustCompile(senderIDPattern)

type ServiceAccount struct {
	ProjectID    string `json:"project_id"`
	ClientEmail  string `json:"client_email"`
	PrivateKeyID string `json:"private_key_id"`
	PrivateKey   string `json:"private_key"`
	TokenURI     string `json:"token_uri"`
}

type Firebase struct {
	ServiceAccount ServiceAccount
	ProjectID      string
	APIKey         string
	SenderID       string
	WebAppID       string
	WebVapidKey    string
	AndroidAppID   string
}

type rawFirebase struct {
	serviceAccount string
	projectID      string
	apiKey         string
	senderID       string
	webAppID       string
	webVapidKey    string
	androidAppID   string
}

func loadFirebase() rawFirebase {
	return rawFirebase{
		serviceAccount: os.Getenv(firebaseServiceAccountEnv),
		projectID:      os.Getenv(firebaseProjectIDEnv),
		apiKey:         os.Getenv(firebaseAPIKeyEnv),
		senderID:       os.Getenv(firebaseSenderIDEnv),
		webAppID:       os.Getenv(firebaseWebAppIDEnv),
		webVapidKey:    os.Getenv(firebaseWebVapidKeyEnv),
		androidAppID:   os.Getenv(firebaseAndroidAppIDEnv),
	}
}

// Firebase returns nil when push notifications are not configured.
func (c Config) Firebase() *Firebase {
	return c.firebase
}

func (c *Config) validateFirebase() error {
	raw := c.rawFirebase
	if raw == (rawFirebase{}) {
		return nil
	}

	if err := raw.validateComplete(); err != nil {
		return err
	}
	if !senderIDRegexp.MatchString(raw.senderID) {
		return &ValueError{Variable: firebaseSenderIDEnv, Value: raw.senderID, Err: ErrInvalidSenderID}
	}
	account, err := parseServiceAccount(raw.serviceAccount)
	if err != nil {
		return err
	}

	if account.ProjectID != raw.projectID {
		return &ValueError{Variable: firebaseProjectIDEnv, Value: raw.projectID, Err: ErrServiceAccountProject}
	}

	c.firebase = &Firebase{
		ServiceAccount: account,
		ProjectID:      raw.projectID,
		APIKey:         raw.apiKey,
		SenderID:       raw.senderID,
		WebAppID:       raw.webAppID,
		WebVapidKey:    raw.webVapidKey,
		AndroidAppID:   raw.androidAppID,
	}

	return nil
}

func (r rawFirebase) validateComplete() error {
	required := []struct{ variable, value string }{
		{firebaseServiceAccountEnv, r.serviceAccount},
		{firebaseProjectIDEnv, r.projectID},
		{firebaseAPIKeyEnv, r.apiKey},
		{firebaseSenderIDEnv, r.senderID},
		{firebaseWebAppIDEnv, r.webAppID},
		{firebaseWebVapidKeyEnv, r.webVapidKey},
		{firebaseAndroidAppIDEnv, r.androidAppID},
	}
	for _, entry := range required {
		if entry.value == "" {
			return &ValueError{Variable: entry.variable, Err: ErrMissingValue}
		}
	}

	return nil
}

func parseServiceAccount(raw string) (ServiceAccount, error) {
	var key struct {
		ServiceAccount
		Type string `json:"type"`
	}
	invalid := &ValueError{Variable: firebaseServiceAccountEnv, Err: ErrInvalidServiceAccount}
	if err := json.Unmarshal([]byte(raw), &key); err != nil {
		return ServiceAccount{}, invalid
	}
	if key.Type != serviceAccountType || key.ClientEmail == "" || key.TokenURI == "" || !validPrivateKey(key.PrivateKey) {
		return ServiceAccount{}, invalid
	}

	return key.ServiceAccount, nil
}

func validPrivateKey(encoded string) bool {
	block, _ := pem.Decode([]byte(encoded))
	if block == nil {
		return false
	}
	if _, err := x509.ParsePKCS1PrivateKey(block.Bytes); err == nil {
		return true
	}

	key, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	if err != nil {
		return false
	}
	_, isRSA := key.(*rsa.PrivateKey)

	return isRSA
}
