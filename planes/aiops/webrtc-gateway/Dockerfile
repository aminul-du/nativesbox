FROM golang:1.23-bookworm AS builder
WORKDIR /src
COPY go.mod go.sum ./
COPY vendor/ ./vendor/
COPY main.go ./
RUN CGO_ENABLED=0 GOOS=linux go build -mod=vendor -trimpath -ldflags="-s -w" -o /out/webrtc-gateway .

FROM gcr.io/distroless/static-debian12:nonroot
WORKDIR /app
COPY --from=builder --chown=65532:65532 /out/webrtc-gateway /app/webrtc-gateway
USER 65532:65532
ENV WEBRTC_LISTEN_ADDR=0.0.0.0:8443
EXPOSE 8443
ENTRYPOINT ["/app/webrtc-gateway"]
