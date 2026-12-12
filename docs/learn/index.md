# Learn

An API can use idempotency keys to recognize retries after a network failure. The API's replay policy defines when it reuses a stored response.

## Key Concepts

### Why Idempotency Matters

Every API that processes payments, creates orders, or modifies state needs idempotency. Without it, network failures and client retries create duplicate transactions. **[Learn why →](/learn/why)**

### Duplicated vs Repeated Operations

A retry uses the same key. A new payment instruction uses a new key. The invoice example shows how the application protects a payment if a retry uses a fresh key.

[Learn the difference →](/learn/duplicated-vs-repeated)

### Client Key Strategies

How should you generate idempotency keys? Learn patterns for managing keys in your client applications. **[See strategies →](/learn/client-key-strategies)**

### Idempotency-Key Internet-Draft

Draft -09 is an Internet-Draft, not an IETF standard. The guide describes the target for a future idempot-js release, not what the current release supports.

[Read the draft and library policy guide →](/learn/spec)

## What you will learn

- Why retries can create duplicate operations
- How clients reuse a key on a retry
- What draft -09 requires and recommends
- Which behaviors come from library policy
