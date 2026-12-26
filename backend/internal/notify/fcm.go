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
)

const (
	FirebaseBaseURL = "https://fcm.googleapis.com"

	messageTTL       = 24 * time.Hour
	androidPriority  = "HIGH"
	webpushUrgency   = "high"
	headerTTL        = "TTL"
	headerUrgency    = "Urgency"
	maxResponseBytes = 64 * 1024

	fcmErrorType        = "type.googleapis.com/google.firebase.fcm.v1.FcmError"
	codeUnregistered    = "UNREGISTERED"
	codeInvalidArgument = "INVALID_ARGUMENT"
	codeSenderMismatch  = "SENDER_ID_MISMATCH"
	fidField            = "message.fid"
)

type fcmRequest struct {
	Message fcmMessage `json:"message"`
}

type fcmMessage struct {
	FID     string            `json:"fid"`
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
	deadDevice bool
}

func (e *fcmError) Error() string {
	return fmt.Sprintf("fcm answered with status %d (%s)", e.httpStatus, e.code)
}

func (e *fcmError) Is(target error) bool {
	return target == ErrConfiguration && e.refusesServer()
}

// refusesServer is about our key or settings. A sender mismatch is about one device, registered with another project.
func (e *fcmError) refusesServer() bool {
	if e.code == codeSenderMismatch {
		return false
	}

	return e.httpStatus == http.StatusUnauthorized || e.httpStatus == http.StatusForbidden
}

func newFCMRequest(fid string, data map[string]string) fcmRequest {
	ttl := strconv.Itoa(int(messageTTL.Seconds()))

	return fcmRequest{Message: fcmMessage{
		FID:     fid,
		Data:    data,
		Android: fcmAndroid{Priority: androidPriority, TTL: ttl + "s"},
		Webpush: fcmWebpush{Headers: map[string]string{headerUrgency: webpushUrgency, headerTTL: ttl}},
	}}
}

func sendURL(baseURL, projectID string) string {
	return baseURL + "/v1/projects/" + url.PathEscape(projectID) + "/messages:send"
}

func postMessage(ctx context.Context, client *http.Client, endpoint, accessToken string, message fcmRequest) error {
	payload, err := json.Marshal(message)
	if err != nil {
		return fmt.Errorf("encode message: %w", err)
	}
	request, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(payload))
	if err != nil {
		return fmt.Errorf("build request: %w", err)
	}
	request.Header.Set("Content-Type", "application/json")
	request.Header.Set("Authorization", "Bearer "+accessToken)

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

	return &fcmError{httpStatus: response.StatusCode, code: code, deadDevice: isDeadDevice(code, parsed.Error.Details)}
}

func errorCode(details []fcmErrorDetail) string {
	for _, detail := range details {
		if detail.Type == fcmErrorType {
			return detail.ErrorCode
		}
	}

	return ""
}

func isDeadDevice(code string, details []fcmErrorDetail) bool {
	switch code {
	case codeUnregistered:
		return true
	case codeInvalidArgument:
		return blamesOnlyDevice(details)
	default:
		return false
	}
}

func blamesOnlyDevice(details []fcmErrorDetail) bool {
	blamed := false
	for _, detail := range details {
		for _, violation := range detail.FieldViolations {
			if violation.Field != fidField {
				return false
			}
			blamed = true
		}
	}

	return blamed
}
