// Prints the README's "Everyday commands" table, for when you're in the
// terminal and can't remember a command. The README is the one list, so
// the two can't drift apart: add a row there and it shows up here.
//
// Run it with `npm run help` from the repo root.

import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

export const README = fileURLToPath(new URL("../README.md", import.meta.url));
const HEADING = "## Everyday commands";

// Each row of the table under HEADING, as { command, description }.
export function everydayCommands(readme) {
  const start = readme.indexOf(`\n${HEADING}\n`);
  if (start === -1) throw new Error(`README.md has no "${HEADING}" section`);
  const section = readme.slice(start + HEADING.length + 2).split(/\n## /)[0];

  // Every table line but the header and the |---| line under it, so a row
  // written without backticks is still read rather than skipped.
  const [, , ...rows] = section.split("\n").filter((line) => line.startsWith("|"));
  return rows.map((line) => {
    const [command, description] = line
      .replace(/^\|\s*|\s*\|$/g, "")
      .split(/\s+\|\s+/);
    return { command: command.replace(/^`|`$/g, ""), description };
  });
}

function plain(markdown) {
  return markdown.replace(/`([^`]*)`/g, "$1");
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const rows = everydayCommands(readFileSync(README, "utf8"));
  console.log('Everyday commands, from the repo root. The list lives in README.md, "Everyday commands".\n');
  for (const { command, description } of rows) {
    console.log(`  ${command}\n      ${plain(description)}\n`);
  }
}
