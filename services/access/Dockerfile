FROM golang:1.26-alpine AS build
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY *.go ./
RUN CGO_ENABLED=0 go build -o /access .

FROM scratch
COPY --from=build /access /access
USER 10001:101
ENTRYPOINT ["/access"]
