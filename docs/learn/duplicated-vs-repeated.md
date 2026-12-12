# Duplicated vs repeated operations

An HTTP idempotency key identifies retries of a request. A payment instruction ID identifies the payment that the application can make.

## Example: monthly invoice payments

Your company pays the same vendor €100 each month. The IBAN, amount, and currency are the same, but January and February have distinct invoices and payment instructions.

The `internal_reason` field refers to a payment instruction that the server approved for the authenticated account. The field does not authorize a payment on its own.

The HTTP examples use the quoted values and default behavior of the [draft -09 target](/learn/spec). They do not describe the current idempot-js release.

Before any idempotency lookup, the server authenticates the caller and authorizes access to the account. The middleware's `scope` callback returns the account ID from that authorization step, not a value taken directly from the request.

A same-key replay skips the handler. The handler's database guard protects the transfer queue, not access to stored HTTP responses.

### Retry with the same key

The client sends the January payment request. The amount is in cents.

```http
POST /api/transfers
Idempotency-Key: "550e8400-e29b-41d4-a716-446655440000"
Content-Type: application/json

{
  "iban": "DE89370400440532013000",
  "amount": 10000,
  "currency": "EUR",
  "description": "Monthly consulting fee",
  "internal_reason": "invoice-INV-001"
}
```

The client times out and retries with the same key and body:

```http
POST /api/transfers
Idempotency-Key: "550e8400-e29b-41d4-a716-446655440000"
Content-Type: application/json

{
  "iban": "DE89370400440532013000",
  "amount": 10000,
  "currency": "EUR",
  "description": "Monthly consulting fee",
  "internal_reason": "invoice-INV-001"
}
```

While the first request is in flight, the target middleware returns 409. After completion and before the key expires, it replays the stored response without a second handler call.

### Retry with a fresh key

If the client generates a fresh key by mistake, the body still refers to the January payment instruction:

```http
POST /api/transfers
Idempotency-Key: "8e03978e-40d5-43e8-bc93-6894a57f9324"
Content-Type: application/json

{
  "iban": "DE89370400440532013000",
  "amount": 10000,
  "currency": "EUR",
  "description": "Monthly consulting fee",
  "internal_reason": "invoice-INV-001"
}
```

Under the draft -09 default, the fresh key reaches the handler even though the fingerprint matches. The application must prevent a second transfer for the January instruction.

### New invoice with a fresh key

The February request uses a fresh key and a distinct payment instruction:

```http
POST /api/transfers
Idempotency-Key: "a1b2c3d4-e5f6-7890-abcd-ef1234567890"
Content-Type: application/json

{
  "iban": "DE89370400440532013000",
  "amount": 10000,
  "currency": "EUR",
  "description": "Monthly consulting fee",
  "internal_reason": "invoice-INV-002"
}
```

The handler can queue a new transfer because the February request refers to a different approved payment instruction.

## Reserve the payment instruction and queue the transfer

In this SQLite example, the handler uses the verified account and `internal_reason` to find an approved payment instruction. It rejects a request that does not match the approved instruction. The handler uses the account and instruction IDs from that record as the two SQL parameters.

```sql
CREATE TABLE transfer_jobs (
  account_id TEXT NOT NULL,
  instruction_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  PRIMARY KEY (account_id, instruction_id)
);

INSERT INTO transfer_jobs (account_id, instruction_id)
VALUES (?, ?)
ON CONFLICT (account_id, instruction_id) DO NOTHING;
```

The insert reserves the instruction and queues the transfer in one atomic statement. Even if two handlers race, only one insert can create the job for that account and instruction. A worker reads only committed jobs and uses the payment details from the approved instruction, not from the request body. The job row stays in the database after completion so a later request cannot queue it again.

The unique row prevents duplicate jobs, not duplicate calls to an external payment provider.

Use the provider's idempotency mechanism with a stable key for the job. Reconcile an unknown outcome with the provider before another attempt.

The library's [`rejectCrossKeyFingerprintMatches` option](/learn/spec#library-policy-in-the-target) is not an atomic guard across different HTTP keys. The database constraint does not depend on that option or on the HTTP key's expiry.

See [client key strategies](/learn/client-key-strategies) for ways to store a key and reuse it on a retry.
