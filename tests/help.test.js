import { existsSync, readFileSync } from "node:fs";
import { describe, it, expect } from "vitest";
import { README, everydayCommands } from "../scripts/help.mjs";

const repoFile = (path) => new URL(`../${path}`, import.meta.url);

// A stand-in README, so these tests are about reading the table, not about
// what the real one says.
const FIXTURE = `# Project

## Everyday commands

Run from the repo root.

| Command | What it does |
| --- | --- |
| \`npm run a11y\` | Checks accessibility |
| quarto preview | Previews the book |

## Next section

| \`npm run elsewhere\` | Not part of the table |
`;

describe("everydayCommands", () => {
  it("reads every row, backticked or not, and nothing past the section", () => {
    expect(everydayCommands(FIXTURE)).toEqual([
      { command: "npm run a11y", description: "Checks accessibility" },
      { command: "quarto preview", description: "Previews the book" },
    ]);
  });

  it("fails loudly if the section is gone", () => {
    expect(() => everydayCommands("# Nothing here\n")).toThrow(
      /no "## Everyday commands" section/
    );
  });
});

describe("the README's table", () => {
  const rows = () => everydayCommands(readFileSync(README, "utf8"));

  it("has a command and a description in every row", () => {
    expect(rows().length).toBeGreaterThan(0);
    for (const row of rows()) {
      expect(row.command && row.description, `incomplete row: ${JSON.stringify(row)}`).toBeTruthy();
    }
  });

  // A renamed or removed script would otherwise leave the table, and
  // `npm run help`, pointing at a command that fails.
  it("names only npm scripts and script files that exist", () => {
    const { scripts } = JSON.parse(readFileSync(repoFile("package.json"), "utf8"));
    for (const { command } of rows()) {
      const npmScript = command.match(/^npm run (\S+)/)?.[1];
      if (npmScript) expect(scripts, `README names a missing npm script`).toHaveProperty([npmScript]);

      const file = command.match(/\bscripts\/\S+/)?.[0];
      if (file) expect(existsSync(repoFile(file)), `README names a missing file: ${file}`).toBe(true);
    }
  });
});
