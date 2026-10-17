/**
 * Tests for the greeting helpers.
 *
 * `greet.broken` and `greet.unusedHelpers` are intentionally faulty fixtures for
 * ts_ls and eslint, so nothing here exercises them.
 *
 * Unlike the Python fixture this imports through a relative path instead of a
 * bare `hello.greet`: there is no import-root configuration in a Node project
 * that both `tsc` and vitest agree on without extra aliasing. The specifier also
 * ends in `.ts`, which `allowImportingTsExtensions` permits, so the same file
 * runs under `node src/main.ts` without a build step.
 */
import { describe, expect, it } from "vitest";
import { GREETINGS, greet, shout } from "../src/hello/greet.ts";

describe("greet", () => {
  it("includes the name", () => {
    expect(greet("world")).toBe("hello world");
  });

  it.each(["world", "Ada Lovelace", "x", ""])("never fails for %j", (name) => {
    expect(greet(name)).toBe(`hello ${name}`);
  });

  it("preserves the name's case", () => {
    expect(greet("Ada")).toBe("hello Ada");
  });
});

describe("shout", () => {
  it("is upper case", () => {
    expect(shout("world")).toBe("HELLO WORLD");
  });

  it("matches the uppercased greet", () => {
    expect(shout("world")).toBe(greet("world").toUpperCase());
  });
});

describe("GREETINGS", () => {
  it("are lower case and non-empty", () => {
    expect(GREETINGS).toEqual(["hello", "hi", "hey"]);
  });
});