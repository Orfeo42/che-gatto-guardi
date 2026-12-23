FROM --platform=$BUILDPLATFORM golang:1.27.5-alpine3.25 AS build
ARG TARGETOS TARGETARCH
WORKDIR /src
COPY backend/go.mod backend/go.sum ./
RUN go mod download
COPY backend/ ./
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -tags timetzdata -o /out/api ./cmd/api

FROM gcr.io/distroless/static-debian13:nonroot@sha256:8ce6dd87e9823c5b48dcfb2c8604714ccb351ce59607327bcc4957448da279b5
COPY --from=build /out/api /usr/local/bin/api
USER 65532:65532
EXPOSE 8080 8081
ENTRYPOINT ["/usr/local/bin/api"]
