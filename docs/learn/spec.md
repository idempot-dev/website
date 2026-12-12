# The Idempotency-Key Internet-Draft

[draft-ietf-httpapi-idempotency-key-header-09](https://www.ietf.org/archive/id/draft-ietf-httpapi-idempotency-key-header-09.html) is an Internet-Draft, not an IETF standard. The [Cucumber suite](/specs/) describes the target for a future release of [idempot-js](https://js.idempot.dev). It does not show that the released middleware conforms to the draft.

## Key syntax and identity

The draft requires a [Structured Field String](https://www.rfc-editor.org/rfc/rfc9651.html#section-3.3.3) as the value of the `Idempotency-Key` field. On the wire, the String includes double quotes. A comma inside the quotes is part of the key.

```http
Idempotency-Key: "8e03978e-40d5-43e8-bc93-6894a57f9324"
```

A client reuses the same key for retries of one operation. By default, the server processes two different keys as distinct requests, even if their payload fingerprints match.

## Key expiry

[Sections 2.3](https://www.ietf.org/archive/id/draft-ietf-httpapi-idempotency-key-header-09.html#section-2.3) and [2.5.2](https://www.ietf.org/archive/id/draft-ietf-httpapi-idempotency-key-header-09.html#section-2.5.2) recommend that the API publish its idempotency behavior and any key expiry policy. A retry after expiry is outside the replay window.

## Library policy in the target

The target keeps exact replay of the original response status and body for a completed same-key retry. The draft recommends a response consistent with the completed operation. It does not require exact replay.

| Condition                                            | Target response |
| ---------------------------------------------------- | --------------- |
| The operation requires a key and the field is absent | 400             |
| The field is malformed or has parameters             | 400             |
| The same key has a different fingerprint             | 422             |
| A same-key retry arrives before the first completes  | 409             |

Section 2.7 recommends statuses for a missing key, a payload mismatch, and an in-flight retry. It cites the [HTTP definition of 422 (RFC 9110)](https://www.rfc-editor.org/rfc/rfc9110.html#section-15.5.21) for a payload mismatch.

Its [Problem Details (RFC 9457)](https://www.rfc-editor.org/rfc/rfc9457.html) examples do not require specific type URIs or fields. The target retains the library's current type URIs. Some of those URIs refer to draft -07.

`rejectCrossKeyFingerprintMatches` defaults to `false` in the target. With `true`, the library can return 409 when a different key in the same scope has a matching fingerprint. This only applies when no record matches the requested key. The option departs from the independent requests in [draft -09 section 2.4](https://www.ietf.org/archive/id/draft-ietf-httpapi-idempotency-key-header-09.html#section-2.4). It does not change same-key processing conflicts or provide an atomic guard across different keys.
