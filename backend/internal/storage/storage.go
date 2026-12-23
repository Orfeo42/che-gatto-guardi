package storage

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"strconv"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/credentials"
	"github.com/aws/aws-sdk-go-v2/service/s3"
	"github.com/aws/aws-sdk-go-v2/service/s3/types"

	"github.com/Orfeo42/che-gatto-guardi/backend/internal/apperr"
	"github.com/Orfeo42/che-gatto-guardi/backend/internal/config"
)

const (
	endpointScheme = "http://"
	portBase       = 10
)

//go:generate go tool moq -rm -out storagemock/storage_mock.go -pkg storagemock . Storage:MockStorage
type Storage interface {
	Put(ctx context.Context, key string, body io.Reader, size int64, contentType string) error
	Delete(ctx context.Context, key string) error
	Get(ctx context.Context, key string) (Object, error)
}

type Object struct {
	Body        io.ReadCloser
	ContentType string
	Size        int64
}

type upstreamBody struct {
	io.ReadCloser
}

func (b upstreamBody) Read(p []byte) (int, error) {
	n, err := b.ReadCloser.Read(p)
	if err == nil || errors.Is(err, io.EOF) {
		return n, err
	}

	return n, fmt.Errorf("read object: %w", apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, err)))
}

type S3 struct {
	client *s3.Client
	bucket string
}

var _ Storage = (*S3)(nil)

func NewS3(cfg config.S3) *S3 {
	client := s3.New(s3.Options{
		Region:       cfg.Region,
		BaseEndpoint: aws.String(endpointScheme + net.JoinHostPort(cfg.Host, strconv.FormatUint(uint64(cfg.Port), portBase))),
		UsePathStyle: true,
		Credentials:  credentials.NewStaticCredentialsProvider(cfg.AccessKeyID, cfg.SecretAccessKey, ""),
	})

	return &S3{client: client, bucket: cfg.Bucket}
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

func (s *S3) Get(ctx context.Context, key string) (Object, error) {
	output, err := s.client.GetObject(ctx, &s3.GetObjectInput{
		Bucket: aws.String(s.bucket),
		Key:    aws.String(key),
	})
	var noSuchKey *types.NoSuchKey
	if errors.As(err, &noSuchKey) {
		return Object{}, fmt.Errorf("get object: %w", apperr.With(apperr.ReasonNotFound, errors.Join(apperr.ErrNotFound, err)))
	}
	if err != nil {
		return Object{}, fmt.Errorf("get object: %w", apperr.With(apperr.ReasonStorageUnavailable, errors.Join(apperr.ErrUpstream, err)))
	}

	return Object{Body: upstreamBody{output.Body}, ContentType: aws.ToString(output.ContentType), Size: aws.ToInt64(output.ContentLength)}, nil
}
