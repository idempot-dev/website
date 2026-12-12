---
prev:
  text: "Why Idempotency"
  link: "/learn/why"
next: false
---

<script setup>
import { data } from './idempotency.data.js'
import featureUrl from './idempotency.feature?url&no-inline'
import draftUrl from './draft-ietf-httpapi-idempotency-key-header-09.txt?url&no-inline'
</script>

# Cucumber specifications

This suite is the target for a future release. It does not show that the released middleware conforms to [Internet-Draft -09](/learn/spec).

Each scenario inherits its classification from its `Rule`. `@draft` names behavior from a draft section. `@library` marks library policy for validation errors, exact replay, and the cross-key opt-in.

By default, different keys identify distinct requests even when their fingerprints match. The library opt-in can return 409 for a match in the same scope.

## Overview

{{ data.features }} {{ data.features === 1 ? 'feature' : 'features' }}, {{ data.scenarios }} scenarios: {{ data.draft }} draft and {{ data.library }} library.

<ul>
  <li v-for="[section, count] in data.draftSections" :key="section">
    Draft section {{ section }}: {{ count }} {{ count === 1 ? 'scenario' : 'scenarios' }}
  </li>
</ul>

## Download

- <a :href="featureUrl" download="idempotency.feature">Download the Gherkin target</a>
- <a :href="draftUrl" download="draft-ietf-httpapi-idempotency-key-header-09.txt">Download the Internet-Draft TXT</a>

## Specification

<<< ./idempotency.feature{gherkin}
