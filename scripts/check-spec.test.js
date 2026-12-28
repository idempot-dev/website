import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { checkSpec } from "./check-spec.js";

const read = (path) =>
  readFileSync(new URL(`../docs/specs/${path}`, import.meta.url), "utf8");
const feature = read("idempotency.feature");
const page = read("index.md");

test("the published spec is classified and in sync", () => {
  assert.deepEqual(checkSpec(feature, page), []);
});

// Applies one edit to the feature and to its copy in the page, so that only
// the classification can fail.
function checkEdited(from, to) {
  assert.ok(feature.includes(from), `Not in the feature: ${from}`);
  return checkSpec(feature.replace(from, to), page.replace(from, to));
}

const firstScenario = "    Scenario: Valid Idempotency-Key is accepted";

test("rejects a Rule without a class tag", () => {
  const errors = checkEdited("  @library\n", "");
  assert.match(errors[0], /^Rule needs one of @draft and @library/);
});

test("rejects a draft Rule without a section", () => {
  const errors = checkEdited("@draft @section:2.6", "@draft");
  assert.match(errors[0], /^Rule needs @section/);
});

test("rejects a scenario with its own class tag", () => {
  for (const tag of ["@draft", "@library"]) {
    const errors = checkEdited(firstScenario, `    ${tag}\n${firstScenario}`);
    assert.match(errors[0], /^Scenario must only inherit its class tag/);
  }
});

test("rejects a scenario outside a Rule", () => {
  const rule = "  @draft @section:2.1";
  const errors = checkEdited(
    rule,
    `  @draft\n  Scenario: Stray\n    Given the SQLite store is clean\n\n${rule}`
  );
  assert.match(errors[0], /^Scenario outside a Rule: Stray/);
});

test("rejects stale counts in the overview", () => {
  const stale = (from, to) => checkSpec(feature, page.replace(from, to));
  assert.match(stale("13 of the 49", "12 of the 49")[0], /^Overview must say/);
  assert.match(
    stale("(7 scenarios)", "(8 scenarios)")[0],
    /^Overview bullets must be/
  );
});

test("rejects a gherkin block that differs from the feature", () => {
  assert.deepEqual(checkSpec(`${feature}\n`, page), [
    "The gherkin block must equal idempotency.feature"
  ]);
});

test("rejects a feature that does not parse", () => {
  assert.throws(() => checkSpec("Scenario: No feature", page));
});
