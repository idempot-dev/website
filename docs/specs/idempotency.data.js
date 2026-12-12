import { readFileSync } from "node:fs";
import { defineLoader } from "vitepress";

const sectionTag = "@section:";

export default defineLoader({
  watch: ["./idempotency.feature"],
  load([featurePath]) {
    const source = readFileSync(featurePath, "utf8");
    const draftSections = new Map();
    let features = 0;
    let scenarios = 0;
    let draft = 0;
    let library = 0;
    let isLibraryRule = false;
    let section;
    let docStringMarker;
    let tags = [];

    for (const rawLine of source.split("\n")) {
      const line = rawLine.trim();
      if (docStringMarker) {
        if (line === docStringMarker) {
          docStringMarker = undefined;
        }
      } else if (line.startsWith('"""') || line.startsWith("```")) {
        docStringMarker = line.slice(0, 3);
      } else if (line.startsWith("@")) {
        tags.push(...line.split(/\s+/));
      } else if (line.startsWith("Feature:")) {
        features++;
        section = undefined;
        isLibraryRule = false;
        tags = [];
      } else if (line.startsWith("Rule:")) {
        section = tags.includes("@draft")
          ? tags
              .find((tag) => tag.startsWith(sectionTag))
              ?.slice(sectionTag.length)
          : undefined;
        isLibraryRule = tags.includes("@library");
        tags = [];
      } else if (/^Scenario(?: Outline)?:/.test(line)) {
        scenarios++;
        if (section) {
          draft++;
          draftSections.set(section, (draftSections.get(section) ?? 0) + 1);
        } else if (isLibraryRule) {
          library++;
        }
        tags = [];
      }
    }

    return {
      features,
      scenarios,
      draft,
      library,
      draftSections: [...draftSections]
    };
  }
});
