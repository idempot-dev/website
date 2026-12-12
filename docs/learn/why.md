# Why idempotency matters

A client can lose the response to a request that succeeds. Without idempotency, a retry can charge a customer twice or create a second order.

## The Problem

These events can cause duplicate requests:

| Cause            | Example                               |
| ---------------- | ------------------------------------- |
| User behavior    | Double-clicking a submit button       |
| Client retries   | Automatic retry on connection timeout |
| Network issues   | Request succeeds but response is lost |
| Load balancers   | Backend timeout triggers retry        |
| Webhook delivery | Provider retries failed deliveries    |

```mermaid
sequenceDiagram
    participant Client
    participant Server

    Client->>Server: POST /api/transfers
    Server-->>Client: 201 Created (response LOST)
    Note over Client: Network timeout<br/>Client retries...
    Client->>Server: POST /api/transfers
    Server-->>Client: 201 Created
    Note over Server: ❌ Duplicate created
```

In this example, the retry creates a second transfer.

## The Pattern

APIs such as Stripe and PayPal use keys to recognize retries. A client generates a unique key for each operation and sends it in the `Idempotency-Key` field. The client uses the same key and payload for a retry.

This example uses the quoted String syntax from [Internet-Draft -09](/learn/spec). The server stores the key and response. For a retry after completion, the server returns the stored response without a second transfer.

```mermaid
sequenceDiagram
    participant Client
    participant Server

    Client->>Server: POST /api/transfers<br/>Idempotency-Key: "8e03978e-40d5-43e8-bc93-6894a57f9324"
    Note over Server: Store key, process request
    Server-->>Client: 201 Created
    Note over Client: Network timeout<br/>Client retries...
    Client->>Server: POST /api/transfers<br/>Idempotency-Key: "8e03978e-40d5-43e8-bc93-6894a57f9324"
    Note over Server: Key found<br/>Return cached response
    Server-->>Client: 201 Created
    Note over Server: ✅ No duplicate
```

This protection depends on the server's published policy. A retry after the key expires is outside the replay window.

## Different keys

In the [target for a future release](/specs/), a new key identifies a distinct request, even if the payload matches. The library's `rejectCrossKeyFingerprintMatches` opt-in can return 409 for a different key with a matching fingerprint in the same scope. The option is off by default in the target.

## Further learning

<iframe width="560" height="315" src="https://www.youtube-nocookie.com/embed/29NNiZhXe2Q" title="YouTube video player" frameborder="0" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" referrerpolicy="strict-origin-when-cross-origin" allowfullscreen></iframe>

**[Try, try again](https://www.youtube.com/watch?v=29NNiZhXe2Q)** — Sam Newman explains the importance of idempotency in distributed systems at LeadDev Berlin 2025.
