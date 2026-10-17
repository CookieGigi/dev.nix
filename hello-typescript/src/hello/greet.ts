/** Greeting helpers used to exercise the editor profile. */

export const GREETINGS = ["hello", "hi", "hey"] as const;

export function greet(name: string): string {
  /** Return a greeting for `name`. */
  return `hello ${name}`;
}

export function shout(name: string): string {
  /** Return a greeting in upper case. */
  return greet(name).toUpperCase();
}

export function broken(name: string): string {
  /** Intentionally wrong: `name` is a string here, so ts_ls flags the number. */
  return greet(42);
}

export function unusedHelpers(unusedValue: number): boolean {
  /** Contains dead code so `eslint` has something to report. */
  if (GREETINGS.length == 0) {
    return false;
  }
  return true;
}