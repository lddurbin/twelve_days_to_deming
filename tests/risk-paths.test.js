import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, it, expect } from "vitest";

// The `risk: high` list in .github/labeler.yml (#955) has to cover what a
// deploy runs, and every entry has to match something.

const root = fileURLToPath(new URL("..", import.meta.url));
const read = (path) => readFileSync(`${root}${path}`, "utf8");
const withoutComments = (text) =>
  text.split("\n").filter((line) => line.trim() && !line.trim().startsWith("#"));

// Reads only the shape the list has today, and throws on anything else: a
// matcher or glob this doesn't understand could mean something different to
// actions/labeler.
function riskHighPaths() {
  const [label, files, matcher, ...entries] = withoutComments(read(".github/labeler.yml"));
  expect([label, files, matcher].map((line) => line.trim())).toEqual([
    '"risk: high":',
    "- changed-files:",
    "- any-glob-to-any-file:",
  ]);
  return entries.map((line) => {
    const path = line.match(/^ {10}- ([\w./-]+?(?:\/\*\*)?)$/)?.[1];
    if (!path) throw new Error(`labeler.yml: not an exact path or a "folder/**": ${line.trim()}`);
    return path;
  });
}

const covers = (entry, file) =>
  entry.endsWith("/**") ? file.startsWith(entry.slice(0, -2)) : file === entry;

const paths = riskHighPaths();
const isRiskHigh = (file) => paths.some((entry) => covers(entry, file));

// Tracked files, plus new ones git isn't ignoring.
const repoFiles = execFileSync(
  "git",
  ["ls-files", "--cached", "--others", "--exclude-standard"],
  { cwd: root, encoding: "utf8" }
).trim().split("\n");

describe("the risk: high list", () => {
  it.each(paths)("%s matches a file", (entry) => {
    expect(repoFiles.some((file) => covers(entry, file))).toBe(true);
  });

  it("covers itself and the workflow that applies it", () => {
    expect(isRiskHigh(".github/labeler.yml")).toBe(true);
    expect(isRiskHigh(".github/workflows/label-risk.yml")).toBe(true);
  });

  it("covers every script and deploy/ file deploy.yml uses, and the R they source", () => {
    const used = withoutComments(read(".github/workflows/deploy.yml"))
      .join("\n")
      .match(/\b(?:scripts|deploy)\/[\w-]+\.\w+|\bdeploy\/known_hosts\b/g);
    expect(used).toContain("scripts/security-headers.sh");

    const sourced = used
      .filter((file) => file.endsWith(".R"))
      .flatMap((file) => [...read(file).matchAll(/source\(here::here\("([^"]+)"\)\)/g)])
      .map((match) => match[1]);
    expect(sourced).toContain("R/functions/old-origin-bridge.R");

    const missing = [...new Set([...used, ...sourced])].filter((file) => !isRiskHigh(file));
    expect(missing, "add these to .github/labeler.yml").toEqual([]);
  });

  it("leaves an ordinary content change alone", () => {
    expect(isRiskHigh("content/days/day-01/01-overture.qmd")).toBe(false);
  });
});

describe("label-risk.yml", () => {
  const workflow = withoutComments(read(".github/workflows/label-risk.yml")).join("\n");

  // pull_request_target takes the rules from main, and is only safe while
  // nothing runs the PR's code with the token it gets.
  it("runs main's rules and only the labeler", () => {
    expect(workflow).toMatch(/^ {2}pull_request_target:/m);
    expect(workflow).not.toMatch(/^ {2}pull_request:/m);
    expect(workflow.match(/uses: \S+?@/g)).toEqual(["uses: actions/labeler@"]);
    expect(workflow).not.toMatch(/\brun:/);
  });

  it("keeps the label sticky", () => {
    expect(workflow).not.toContain("sync-labels");
  });
});
