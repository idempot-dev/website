import { randomUUID } from "node:crypto";
import {
  AstBuilder,
  compile,
  GherkinClassicTokenMatcher,
  Parser
} from "@cucumber/gherkin";

const classTags = ({ tags }) =>
  tags
    .map(({ name }) => name)
    .filter((t) => t === "@draft" || t === "@library");

// Returns every way in which the feature breaks its classification rules, or
// the page that publishes it disagrees with it.
export function checkSpec(featureSource, page) {
  const errors = [];
  const parser = new Parser(
    new AstBuilder(randomUUID),
    new GherkinClassicTokenMatcher()
  );
  const document = parser.parse(featureSource);
  const pickles = compile(document, "idempotency.feature", randomUUID);
  const { children } = document.feature;

  for (const { scenario } of children) {
    if (scenario) {
      errors.push(`Scenario outside a Rule: ${scenario.name}`);
    }
  }

  const bullets = [];
  for (const { rule } of children.filter((child) => child.rule)) {
    const section = rule.tags.find(({ name }) => name.startsWith("@section:"));
    const isDraft = classTags(rule)[0] === "@draft";
    if (classTags(rule).length !== 1) {
      errors.push(`Rule needs one of @draft and @library: ${rule.name}`);
    }
    if (isDraft !== Boolean(section)) {
      errors.push(`Rule needs @section if and only if @draft: ${rule.name}`);
    }
    const label = section
      ? section.name.replace("@section:", "Section ")
      : rule.name.replace("Library policy - ", "");
    const count = rule.children.filter(({ scenario }) => scenario).length;
    bullets.push(`${label}: ${count}`);
  }

  // Pickles carry inherited tags, as `cucumber --tags` sees them.
  for (const pickle of pickles) {
    if (classTags(pickle).length !== 1) {
      errors.push(`Scenario must only inherit its class tag: ${pickle.name}`);
    }
  }

  const draft = pickles.filter((p) => classTags(p).includes("@draft")).length;
  const totals = `${draft} of the ${pickles.length} scenarios trace to the draft. The other ${pickles.length - draft} cover`;
  if (!page.includes(totals)) {
    errors.push(`Overview must say: ${totals}`);
  }

  const published = [
    ...page.matchAll(/^- \*\*(.+?)\*\* .*\((\d+) scenarios?\)$/gm)
  ].map(([, label, count]) => `${label}: ${count}`);
  if (published.join("\n") !== bullets.join("\n")) {
    errors.push(
      `Overview bullets must be:\n${bullets.join("\n")}\nbut are:\n${published.join("\n")}`
    );
  }

  if (page.match(/^```gherkin\n(.*?)^```$/ms)?.[1] !== featureSource) {
    errors.push("The gherkin block must equal idempotency.feature");
  }

  return errors;
}
