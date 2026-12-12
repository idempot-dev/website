# Client Key Strategies

Both strategies create a transfer record before the client sends the request. The client can retrieve the same key from that record on a retry.

These examples use the quoted wire format of the [draft -09 target](/learn/spec). They do not show what the current idempot-js release supports. The UUID and decimal ID contain no characters that need escapes in an [RFC 9651 String](https://www.rfc-editor.org/rfc/rfc9651.html#section-3.3.3).

Use the format and expiry policy that the destination API documents. On a retry within that policy, reuse the existing transfer record. Send the same key and payload. Use an RFC 9651 serializer for other String values with the target format.

## Strategy 1: random keys

Generate a random [UUID (RFC 9562)](https://www.rfc-editor.org/rfc/rfc9562.html) for the transfer. Store the key on the transfer record.

```javascript
// Create transfer record first
const transfer = await db.transfers.create({
  supplier_id: supplierId,
  invoice_id: invoiceId,
  iban,
  amount: 10000,
  currency: "EUR",
  description: "Monthly consulting fee",
  internal_reason: `invoice-${supplierId}-${invoiceId}`,
  idempotency_key: crypto.randomUUID(),
  status: "pending"
});

await fetch("/api/transfers", {
  method: "POST",
  headers: {
    "Content-Type": "application/json",
    "Idempotency-Key": `"${transfer.idempotency_key}"`
  },
  body: JSON.stringify({
    iban: transfer.iban,
    amount: transfer.amount,
    currency: transfer.currency,
    description: transfer.description,
    internal_reason: transfer.internal_reason
  })
});
```

The key does not depend on the database ID scheme.

## Strategy 2: database ID as key

Use the transfer's numeric database ID only if both conditions apply:

- The ID is unique within the scope that the API requires.
- The API accepts the format and length of the decoded ID, without the wire quotes.

The idempot-js target defaults to a minimum of 21 decoded characters. The wire value `"42"` decodes to two characters, so it fails that limit.

If either condition fails, use the [UUID strategy](#strategy-1-random-keys).

```javascript
// Create transfer record first
const transfer = await db.transfers.create({
  supplier_id: supplierId,
  invoice_id: invoiceId,
  iban,
  amount: 10000,
  currency: "EUR",
  description: "Monthly consulting fee",
  internal_reason: `invoice-${supplierId}-${invoiceId}`,
  status: "pending"
});

const idempotencyKey = String(transfer.id);

await fetch("/api/transfers", {
  method: "POST",
  headers: {
    "Content-Type": "application/json",
    "Idempotency-Key": `"${idempotencyKey}"`
  },
  body: JSON.stringify({
    iban: transfer.iban,
    amount: transfer.amount,
    currency: transfer.currency,
    description: transfer.description,
    internal_reason: transfer.internal_reason
  })
});
```

The client does not need a separate column for the key.
