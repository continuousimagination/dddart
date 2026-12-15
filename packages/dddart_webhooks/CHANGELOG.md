> Historical record; it may describe retired APIs. For current usage, start at
> [the documentation index](../../docs/README.md).

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Unreleased

### Fixed

- Report the failed processing step and an isolate-local request number.
  Webhook logs omit verifier messages, thrown values and stack traces.
  A verifier exception still returns a generic 500 response.
- Return a generic 400 when the request body cannot be decoded.

## [0.9.0] - 2024-11-16

### Added

- Initial release of dddart_webhooks
- WebhookResource class for handling incoming webhooks
- WebhookVerifier interface for signature verification
- WebhookVerificationResult base class for verification results
- WebhookDeserializers helper functions for JSON and form-encoded payloads
- Integration with dddart_http HttpServer
- Comprehensive documentation and examples
