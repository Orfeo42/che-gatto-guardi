package configtest

import (
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/pem"
	"testing"

	"github.com/stretchr/testify/require"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	ProjectID = "test-project"

	keyBits = 2048
)

func NewServiceAccount(t *testing.T, tokenURI string) config.ServiceAccount {
	t.Helper()
	key, err := rsa.GenerateKey(rand.Reader, keyBits)
	require.NoError(t, err)

	return config.ServiceAccount{
		ProjectID:    ProjectID,
		ClientEmail:  "push@example.com",
		PrivateKeyID: "key-id",
		PrivateKey:   EncodePKCS8(t, key),
		TokenURI:     tokenURI,
	}
}

func EncodePKCS8(t *testing.T, key any) string {
	t.Helper()
	encoded, err := x509.MarshalPKCS8PrivateKey(key)
	require.NoError(t, err)

	return string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: encoded}))
}
