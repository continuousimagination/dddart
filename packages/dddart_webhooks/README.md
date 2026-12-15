# dddart_webhooks

Typed Shelf webhook resources with application-supplied signature verification,
payload deserialization and handling.

[Complete examples](example/README.md) ·
[Slack server setup](../../docs/quickstarts/slack_server/README.md) ·
[Public API](lib/dddart_webhooks.dart)

## Request handling

`WebhookResource<TPayload, TVerification>` reads the raw body, calls the verifier,
deserializes verified content and invokes the handler. Register its
`handleRequest` with Shelf Router or `HttpServer.addRoute('POST', ...)`.

Supply a `WebhookVerifier<T>` whose result extends `WebhookVerificationResult`.
The [custom verifier example](example/custom_verifier_example.dart) contains the
full verifier and payload types. Signature algorithms, signed fields, timestamp
policy and sender identity are application/provider contracts. An unsigned header
must not become trusted user identity merely because the body signature is valid.

`WebhookDeserializers.json` delegates object conversion to an application factory;
`form` supplies form values. A raw String payload can omit the deserializer.
For other payload types, omission is not a compile-time error: the runtime cast
can fail and the resource returns its deserialization-error response.

## Errors and deployment

An invalid signature returns 401. If the verifier or handler throws, the
resource returns 500. Undecodable bodies return 400. If a verified body fails
deserialization, the default response is a generic 400.

The `WebhookResource` logger records the processing step and an isolate-local
request number. A custom `onDeserializationError` callback receives both the
raw body and the exception. Keep both out of responses and logs, along with
signatures and credentials.

Use transport encryption and application request-size/rate controls for deployed
endpoints. The resource does not supply a deployment, request deduplication or
provider subscription. Timestamp windows reject stale requests but do not prevent
repeated delivery within the window; handlers must account for provider retries.

## Try a local sender and receiver

Start with the [signed request tests](example/README.md) or run the JSON receiver.
It prints a shell command that signs a sample `user.created` payload and sends
it to the loopback server. The response tells you which event was processed.

## Receive a Slack command

Follow the [Slack server quickstart](../../docs/quickstarts/slack_server/README.md)
to configure a signing secret, register the callback, and handle the command.
Slack signs the original body and includes a timestamp. A timestamp window
limits stale replays. If a command changes state, account for retries within
that window.
