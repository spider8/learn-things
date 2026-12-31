/* What the piece tests use besides the pieces. Runs after reference.ts. */

/* The comparison tolerance: the math goes through sines, cosines and roots, and 0.1 + 0.2 is
   already not 0.3 in floating point. */
const TOLERANCE = 1e-6;

/* Compares numbers with tolerance inside lists and objects. A number within the tolerance comes
   back as the expected one, and the test accepts it; outside it, it comes back rounded, so the
   screen shows the first value that diverged without fifteen decimal places. */
function near(value: unknown, expected: unknown): unknown {
  if (typeof value === 'number' && typeof expected === 'number') {
    if (Math.abs(value - expected) <= TOLERANCE) return expected;
    return Number.isFinite(value) ? Number(value.toFixed(6)) : value;
  }
  if (Array.isArray(value) && Array.isArray(expected)) {
    return value.map((item, i) => near(item, expected[i]));
  }
  if (value && expected && typeof value === 'object' && typeof expected === 'object') {
    const out: Record<string, unknown> = {};
    for (const key of Object.keys(value)) out[key] = near((value as any)[key], (expected as any)[key]);
    return out;
  }
  return value;
}

/* Stores in the test step the requested point and what the piece returned: that is what the screen
   draws beside the step. The harness does the same with the reference and hands over both. */
function pictured<T>(t: TestContext, point: Vec3, value: T): T {
  if (t.current) t.current.snap = __tests.plain({ point, value });
  return value;
}
