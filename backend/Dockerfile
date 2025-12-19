FROM thevlang/vlang:alpine AS builder

WORKDIR /app
COPY . .

RUN apk add postgresql-dev

# Build the app strictly
RUN v -prod -o app .

FROM alpine

WORKDIR /app

# Install runtime dependencies
RUN apk add libpq

COPY --from=builder /app/app .

EXPOSE 8080

CMD ["./app"]
