# Each scenario inherits @draft or @library from its Rule.
# A @draft Rule cites a section of draft-ietf-httpapi-idempotency-key-header-09.
# A @library Rule describes policy specific to the library.
# Logical key steps serialize an RFC 9651 String. Wire value steps send the
# literal DocString as one field value, not as separate HTTP field lines.
# For default cases, omit rejectCrossKeyFingerprintMatches from the options.
# Observe accepted keys at the claim boundary and handler entries at handler
# entry. Attribute each observation to the request that caused it.
Feature: Idempotency-Key Header Target
  This feature describes the target for a future release, not released behavior.

  Background:
    Given a POST endpoint at "/api" that creates an order
    And the SQLite store is clean

  @draft @section:2.1
  Rule: Draft section 2.1 - The key value is a Structured Field String
    The Idempotency-Key field must carry one Item with a String value.
    A comma inside the quoted String is part of the key.

    Scenario: A quoted Idempotency-Key is accepted
      Given a logical Idempotency-Key "8e03978e-40d5-43e8-bc93-6894a57f9324"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the request should be accepted under the key "8e03978e-40d5-43e8-bc93-6894a57f9324"
      And 1 orders should exist in the database

    Scenario: An embedded comma is part of one key
      Given the Idempotency-Key wire value is
        """
        "payment-instruction-123,456"
        """
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the request should be accepted under the key "payment-instruction-123,456"
      And 1 orders should exist in the database

    Scenario: A bare token does not supply a String key
      Given the Idempotency-Key wire value is
        """
        payment-instruction-123456
        """
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the request should not be accepted under an idempotency key

    Scenario: Two combined quoted values do not supply a String key
      Given the Idempotency-Key wire value is
        """
        "payment-instruction-123456", "payment-instruction-789012"
        """
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the request should not be accepted under an idempotency key

  @draft @section:2.4
  Rule: Draft section 2.4 - Different keys identify distinct requests
    By default, the server processes requests with different keys independently,
    even when their fingerprints match.

    Scenario: A second key runs after the first request completes
      Given a logical Idempotency-Key "key1-12345678901234567"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      Then the request should be accepted under the key "key1-12345678901234567"
      Given a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the request should be accepted under the key "key2-12345678901234567"
      And 2 orders should exist in the database

    Scenario: A second key runs while the first request is in flight
      Given a logical Idempotency-Key "key1-12345678901234567"
      And a POST request to "/api" with body '{"foo":"bar"}' is paused in the handler
      Then the request should be accepted under the key "key1-12345678901234567"
      Given a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the request should be accepted under the key "key2-12345678901234567"
      And 1 orders should exist in the database
      When I let the paused request finish
      Then 2 orders should exist in the database

  @draft @section:2.6
  Rule: Draft section 2.6 - Idempotency enforcement
    The draft recommends normal processing for a first request. For a duplicate
    after completion, it recommends a response consistent with the completed
    operation. The retry does not repeat the operation.

    Scenario: First request creates the resource
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then 1 orders should exist in the database

    Scenario: Same-key retry does not create another resource
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      Then the original operation should have completed successfully
      And 1 orders should exist in the database
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then 1 orders should exist in the database

  @library
  Rule: Library policy - Error responses for missing or reused keys
    Section 2.7 recommends 400, 422, and 409 for these cases. Its Problem Details
    examples do not specify the media type, fields, or type URIs for the library.
    The library keeps its published type URIs, which refer to draft -07.

    Scenario: Missing Idempotency-Key header on POST returns 400
      When I send a POST request to "/api" without an Idempotency-Key header
      Then the response status should be 400
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.1"

    Scenario: Same key with different body returns 422
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"baz":"qux"}'
      Then the response status should be 422
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.2"

    Scenario: Key reuse conflict response contains error message
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"baz":"qux"}'
      Then the response status should be 422
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.2"
      And the response body should contain "title"

    Scenario: Request during processing returns 409
      Given a logical Idempotency-Key "abc123456789012345678"
      And the key "abc123456789012345678" is currently being processed
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.6"

    Scenario: Concurrent request response contains error message
      Given a logical Idempotency-Key "abc123456789012345678"
      And the key "abc123456789012345678" is currently being processed
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.6"
      And the response body should contain "processed"

    Scenario: Missing key error follows RFC 9457
      When I send a POST request to "/api" without an Idempotency-Key header
      Then the response status should be 400
      And the response content-type should be "application/problem+json"
      And the response body should contain "type"
      And the response body should contain "title"
      And the response body should contain "detail"

    Scenario: Key reuse error follows RFC 9457
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"baz":"qux"}'
      Then the response status should be 422
      And the response content-type should be "application/problem+json"
      And the response body should contain "type"
      And the response body should contain "title"
      And the response body should contain "detail"

  @library
  Rule: Library policy - Key validation and decoded length limits
    The library rejects malformed or parameterized fields with 400.
    A decoded key must contain 21 to 255 characters under the default limits.

    Scenario: Missing key error includes RFC 9457 instance field
      When I send a POST request to "/api" without an Idempotency-Key header
      Then the response status should be 400
      And the response body should contain "instance"
      And the response body instance field should match pattern "urn:uuid:"

    Scenario: Missing key error includes RFC 9457 retryable field
      When I send a POST request to "/api" without an Idempotency-Key header
      Then the response status should be 400
      And the response body should contain "retryable"
      And the response retryable field should be false

    Scenario: Empty decoded key returns 400
      Given a logical Idempotency-Key ""
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.1"
      And the response body should contain "type"
      And the response body should contain "title"
      And the response body should contain "detail"

    Scenario: Empty key error includes RFC 9457 instance field
      Given a logical Idempotency-Key ""
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response body should contain "instance"
      And the response body instance field should match pattern "urn:uuid:"

    Scenario: Empty key error includes RFC 9457 retryable field
      Given a logical Idempotency-Key ""
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response body should contain "retryable"
      And the response retryable field should be false

    Scenario: Empty key error includes idempotency_key extension
      Given a logical Idempotency-Key ""
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response body should contain "idempotency_key"

    Scenario: Idempotency-Key exceeding 255 characters returns 400
      Given a logical Idempotency-Key of 256 characters
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.1"
      And the response body should contain "type"
      And the response body should contain "title"
      And the response body should contain "detail"

    Scenario: Too long key error includes RFC 9457 instance field
      Given a logical Idempotency-Key of 256 characters
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response body should contain "instance"
      And the response body instance field should match pattern "urn:uuid:"

    Scenario: Too long key error includes RFC 9457 retryable field
      Given a logical Idempotency-Key of 256 characters
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response body should contain "retryable"
      And the response retryable field should be false

    Scenario: Wire quotes do not satisfy the minimum decoded length
      Given a logical Idempotency-Key of 20 characters
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And 0 orders should exist in the database

    Scenario: Escapes do not count toward the maximum decoded length
      Given a logical Idempotency-Key of 255 double quotes
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then 1 orders should exist in the database
      And an idempotency record should exist for the current logical key

    Scenario: A parameterized String returns 400
      Given the Idempotency-Key wire value is
        """
        "payment-instruction-123456";version=1
        """
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 400
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.1"
      And 0 orders should exist in the database

    Scenario: An absent optional field lets the request run without a key
      Given the middleware does not require an Idempotency-Key
      When I send a POST request to "/api" without an Idempotency-Key header
      Then the response status should be 200
      And the request should not be accepted under an idempotency key
      And the handler entry count for the request should be 1

    Scenario: A bare token returns 400 even when the field is optional
      Given the middleware does not require an Idempotency-Key
      And the Idempotency-Key wire value is
        """
        payment-instruction-123456
        """
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response should be the 400 key validation problem of type "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.1"
      And the request should not be accepted under an idempotency key
      And the handler entry count for the request should be 0

    Scenario: Two combined values return 400 even when the field is optional
      Given the middleware does not require an Idempotency-Key
      And the Idempotency-Key wire value is
        """
        "payment-instruction-123456", "payment-instruction-789012"
        """
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response should be the 400 key validation problem of type "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.1"
      And the request should not be accepted under an idempotency key
      And the handler entry count for the request should be 0

  @library
  Rule: Library policy - Stored records and exact replay
    The library stores and replays the original status and body.
    It marks a replay with the x-idempotent-replayed header.

    Scenario: The order endpoint returns its success response
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 200
      And the response body should contain "success"

    Scenario: A same-key retry replays the original status and body
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      Then the original operation should have completed successfully
      And the handler entry count for the request should be 1
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response should match the original status and body
      And the handler entry count for the request should be 0

    Scenario: Multiple same-key retries replay without another order
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      Then the original operation should have completed successfully
      And the handler entry count for the request should be 1
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response should match the original status and body
      And the handler entry count for the request should be 0
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response should match the original status and body
      And the handler entry count for the request should be 0
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response should match the original status and body
      And the handler entry count for the request should be 0
      And 1 orders should exist in the database

    Scenario: First request creates idempotency record
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then an idempotency record should exist with key "abc123456789012345678"
      And the idempotency record status should be "complete"

    Scenario: First request stores response status
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the idempotency record response status should be 200

    Scenario: First request stores response body
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the idempotency record response body should contain "success"

    Scenario: Duplicate request sets replay header
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response should have header "x-idempotent-replayed" with value "true"

    Scenario: Duplicate request does not create additional idempotency records
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then 1 idempotency records should exist with key "abc123456789012345678"

  @library
  Rule: Library policy - Opt-in cross-key fingerprint conflicts
    With rejectCrossKeyFingerprintMatches enabled, the library can return 409
    for a matching fingerprint under a different key in the same scope.
    This departs from the independent requests in draft -09 section 2.4.

    Scenario: Different key with same body returns 409
      Given rejectCrossKeyFingerprintMatches is enabled
      And a logical Idempotency-Key "key1-12345678901234567"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      And a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.2"

    Scenario: Fingerprint conflict response contains error message
      Given rejectCrossKeyFingerprintMatches is enabled
      And a logical Idempotency-Key "key1-12345678901234567"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      And a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.2"
      And the response body should contain "title"

    Scenario: Fingerprint conflict does not create duplicate resources
      Given rejectCrossKeyFingerprintMatches is enabled
      And a logical Idempotency-Key "key1-12345678901234567"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      And a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response content-type should be "application/problem+json"
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.2"
      And 1 orders should exist in the database

    Scenario: Fingerprint conflict includes RFC 9457 instance field
      Given rejectCrossKeyFingerprintMatches is enabled
      And a logical Idempotency-Key "key1-12345678901234567"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      And a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response body should contain "instance"
      And the response body instance field should match pattern "urn:uuid:"

    Scenario: Fingerprint conflict includes RFC 9457 retryable field
      Given rejectCrossKeyFingerprintMatches is enabled
      And a logical Idempotency-Key "key1-12345678901234567"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      And a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response body should contain "retryable"
      And the response retryable field should be false

    Scenario: Fingerprint conflict error follows RFC 9457
      Given rejectCrossKeyFingerprintMatches is enabled
      And a logical Idempotency-Key "key1-12345678901234567"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      And a logical Idempotency-Key "key2-12345678901234567"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response content-type should be "application/problem+json"
      And the response body should contain "type"
      And the response body should contain "title"
      And the response body should contain "detail"

  @library
  Rule: Library policy - Problem Details members
    The library uses the instance member from RFC 9457. It also provides the
    retryable and idempotency_key extension members.

    Scenario: Key reuse conflict includes RFC 9457 instance field
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"baz":"qux"}'
      Then the response status should be 422
      And the response body should contain "instance"
      And the response body instance field should match pattern "urn:uuid:"

    Scenario: Key reuse conflict includes RFC 9457 retryable field
      Given a logical Idempotency-Key "abc123456789012345678"
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"baz":"qux"}'
      Then the response status should be 422
      And the response body should contain "retryable"
      And the response retryable field should be false

    Scenario: Key reuse conflict includes the decoded idempotency_key
      Given the Idempotency-Key wire value is
        """
        "payment-instruction-123\"456\\789"
        """
      And I previously sent a POST request to "/api" with body '{"foo":"bar"}'
      When I send a POST request to "/api" with body '{"baz":"qux"}'
      Then the response status should be 422
      And the response type field should be "https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-idempotency-key-header-07#section-2.2"
      And the response idempotency_key field should be 'payment-instruction-123"456\789'

    Scenario: Concurrent request includes RFC 9457 instance field
      Given a logical Idempotency-Key "abc123456789012345678"
      And the key "abc123456789012345678" is currently being processed
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response body should contain "instance"
      And the response body instance field should match pattern "urn:uuid:"

    Scenario: Concurrent request includes RFC 9457 retryable field
      Given a logical Idempotency-Key "abc123456789012345678"
      And the key "abc123456789012345678" is currently being processed
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 409
      And the response body should contain "retryable"
      And the response retryable field should be true

  @library
  Rule: Library policy - Store failures
    The library returns a 503 Problem Details response when the store is
    unavailable. It marks this response as retryable.

    Scenario: Store unavailable returns 503
      Given the idempotency store is unavailable
      And a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 503
      And the response content-type should be "application/problem+json"

    Scenario: Store unavailable includes RFC 9457 instance field
      Given the idempotency store is unavailable
      And a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 503
      And the response body should contain "instance"
      And the response body instance field should match pattern "urn:uuid:"

    Scenario: Store unavailable includes RFC 9457 retryable field
      Given the idempotency store is unavailable
      And a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 503
      And the response body should contain "retryable"
      And the response retryable field should be true

  @library
  Rule: Library policy - Method scope and edge cases
    The library protects POST and PATCH by default. GET, PUT, and DELETE bypass
    the middleware because RFC 9110 defines them as idempotent.

    Scenario: GET requests bypass idempotency processing
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a GET request to "/api"
      Then the response status should be 200

    Scenario: PUT requests bypass idempotency processing
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a PUT request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 200

    Scenario: DELETE requests bypass idempotency processing
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a DELETE request to "/api"
      Then the response status should be 200

    Scenario: Empty request body is handled
      Given a logical Idempotency-Key "abc123456789012345678"
      When I send a POST request to "/api" with empty body
      Then the response status should be 200

    Scenario: PATCH requests are protected by idempotency
      Given a PATCH endpoint at "/api" that creates an order
      And a logical Idempotency-Key "abc123456789012345678"
      When I send a PATCH request to "/api" with body '{"foo":"bar"}'
      Then the response status should be 200
      And an idempotency record should exist with key "abc123456789012345678"
