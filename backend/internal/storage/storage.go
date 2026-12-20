package storage

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"strconv"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/credentials"
	"github.com/aws/aws-sdk-go-v2/service/s3"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	endpointScheme = "http://"
	presignExpires = 15 * time.Minute
	portBase       = 10
)

//go:generate go tool moq -rm -out storagemock/storage_mock.go -pkg storagemock . Storage:MockStorage
type Storage interface {
	Put(ctx context.Context, key string, body io.Reader, size int64, contentType string) error
	Delete(ctx context.Context, key string) error
	PresignGet(ctx context.Context, key string) (string, error)
}

type S3 struct {
	client    *s3.Client
	presigner *s3.PresignClient
	bucket    string
}

var _ Storage = (*S3)(nil)

func NewS3(cfg config.S3) *S3 {
	client := s3.New(s3.Options{
		Region:       cfg.Region,
		BaseEndpoint: aws.String(endpointScheme + net.JoinHostPort(cfg.Host, strconv.FormatUint(uint64(cfg.Port), portBase))),
		UsePathStyle: true,
		Credentials:  credentials.NewStaticCredentialsProvider(cfg.AccessKeyID, cfg.SecretAccessKey, ""),
	})

	return &S3{
		client:    client,
		presigner: s3.NewPresignClient(client, func(o *s3.PresignOptions) { o.Expires = presignExpires }),
		bucket:    cfg.Bucket,
	}
}

func (s *S3) Put(ctx context.Context, key string, body io.Reader, size int64, contentType string) error {
	_, err := s.client.PutObject(ctx, &s3.PutObjectInput{
		Bucket:        aws.String(s.bucket),
		Key:           aws.String(key),
		Body:          body,
		ContentLength: aws.Int64(size),
		ContentType:   aws.String(contentType),
	})
	if err != nil {
		return fmt.Errorf("put object: %w", apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, err)))
	}

	return nil
}

func (s *S3) Delete(ctx context.Context, key string) error {
	_, err := s.client.DeleteObject(ctx, &s3.DeleteObjectInput{
		Bucket: aws.String(s.bucket),
		Key:    aws.String(key),
	})
	if err != nil {
		return fmt.Errorf("delete object: %w", apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, err)))
	}

	return nil
}

func (s *S3) PresignGet(ctx context.Context, key string) (string, error) {
	request, err := s.presigner.PresignGetObject(ctx, &s3.GetObjectInput{
		Bucket: aws.String(s.bucket),
		Key:    aws.String(key),
	})
	if err != nil {
		return "", fmt.Errorf("presign object: %w", apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, err)))
	}

	return request.URL, nil
}
