package notify

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"time"

	"golang.org/x/oauth2"
	"golang.org/x/oauth2/jwt"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	FirebaseBaseURL = "https://fcm.googleapis.com"

	messagingScope   = "https://www.googleapis.com/auth/firebase.messaging"
	messageTTL       = 24 * time.Hour
	androidPriority  = "HIGH"
	webpushUrgency   = "high"
	headerTTL        = "TTL"
	headerUrgency    = "Urgency"
	maxResponseBytes = 64 * 1024

	fcmErrorType         = "type.googleapis.com/google.firebase.fcm.v1.FcmError"
	codeUnregistered     = "UNREGISTERED"
	codeInvalidArgument  = "INVALID_ARGUMENT"
	codeSenderIDMismatch = "SENDER_ID_MISMATCH"
	tokenField           = "message.token"
)

type fcmRequest struct {
	Message fcmMessage `json:"message"`
}

type fcmMessage struct {
	Token   string            `json:"token"`
	Data    map[string]string `json:"data"`
	Android fcmAndroid        `json:"android"`
	Webpush fcmWebpush        `json:"webpush"`
}

type fcmAndroid struct {
	Priority string `json:"priority"`
	TTL      string `json:"ttl"`
}

type fcmWebpush struct {
	Headers map[string]string `json:"headers"`
}

type fcmErrorResponse struct {
	Error struct {
		Status  string           `json:"status"`
		Details []fcmErrorDetail `json:"details"`
	} `json:"error"`
}

type fcmErrorDetail struct {
	Type            string `json:"@type"`
	ErrorCode       string `json:"errorCode"`
	FieldViolations []struct {
		Field string `json:"field"`
	} `json:"fieldViolations"`
}

type fcmError struct {
	httpStatus int
	code       string
	deadToken  bool
}

func (e *fcmError) Error() string {
	return fmt.Sprintf("fcm answered with status %d (%s)", e.httpStatus, e.code)
}

// NewFirebaseClient returns an HTTP client that authenticates with the service account key.
func NewFirebaseClient(ctx context.Context, account config.ServiceAccount, timeout time.Duration) *http.Client {
	credentials := &jwt.Config{
		Email:        account.ClientEmail,
		PrivateKey:   []byte(account.PrivateKey),
		PrivateKeyID: account.PrivateKeyID,
		Scopes:       []string{messagingScope},
		TokenURL:     account.TokenURI,
	}

	return credentials.Client(context.WithValue(ctx, oauth2.HTTPClient, &http.Client{Timeout: timeout}))
}

func newFCMRequest(token string, data map[string]string) fcmRequest {
	ttl := strconv.Itoa(int(messageTTL.Seconds()))

	return fcmRequest{Message: fcmMessage{
		Token:   token,
		Data:    data,
		Android: fcmAndroid{Priority: androidPriority, TTL: ttl + "s"},
		Webpush: fcmWebpush{Headers: map[string]string{headerUrgency: webpushUrgency, headerTTL: ttl}},
	}}
}

func sendURL(baseURL, projectID string) string {
	return baseURL + "/v1/projects/" + url.PathEscape(projectID) + "/messages:send"
}

func postMessage(ctx context.Context, client *http.Client, endpoint string, message fcmRequest) error {
	payload, err := json.Marshal(message)
	if err != nil {
		return fmt.Errorf("encode message: %w", err)
	}
	request, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(payload))
	if err != nil {
		return fmt.Errorf("build request: %w", err)
	}
	request.Header.Set("Content-Type", "application/json")

	response, err := client.Do(request)
	if err != nil {
		return fmt.Errorf("call fcm: %w", err)
	}
	defer func() { _ = response.Body.Close() }()
	if response.StatusCode == http.StatusOK {
		return nil
	}

	return readFCMError(response)
}

func readFCMError(response *http.Response) error {
	body, err := io.ReadAll(io.LimitReader(response.Body, maxResponseBytes))
	if err != nil {
		return fmt.Errorf("read fcm error: %w", err)
	}

	var parsed fcmErrorResponse
	if err = json.Unmarshal(body, &parsed); err != nil {
		return &fcmError{httpStatus: response.StatusCode, code: "unreadable body"}
	}
	code := errorCode(parsed.Error.Details)
	if code == "" {
		return &fcmError{httpStatus: response.StatusCode, code: parsed.Error.Status}
	}

	return &fcmError{httpStatus: response.StatusCode, code: code, deadToken: isDeadToken(code, parsed.Error.Details)}
}

func errorCode(details []fcmErrorDetail) string {
	for _, detail := range details {
		if detail.Type == fcmErrorType {
			return detail.ErrorCode
		}
	}

	return ""
}

func isDeadToken(code string, details []fcmErrorDetail) bool {
	switch code {
	case codeUnregistered, codeSenderIDMismatch:
		return true
	case codeInvalidArgument:
		return !blamesPayload(details)
	default:
		return false
	}
}

func blamesPayload(details []fcmErrorDetail) bool {
	for _, detail := range details {
		for _, violation := range detail.FieldViolations {
			if violation.Field != tokenField {
				return true
			}
		}
	}

	return false
}
