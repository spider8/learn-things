// Affinity: the storage class a column prefers, from the type it was declared with, and the
// conversions SQLite makes before it stores a value or compares two. Ready: numberText and SQLError.

// The affinity of a declared type: the first of the five rules that matches. In a STRICT table,
// ANY is BLOB.
function typeAffinity(type: string, strict: boolean): Affinity {
  return 'BLOB'; // TODO
}

// The value converted to the class the affinity prefers, when it converts without losing
// anything; otherwise the same value.
function applyAffinity(value: Value, affinity: Affinity): Value {
  return value; // TODO
}

// The affinity both sides of a comparison take, from the affinity of each side (null when the
// side is not a column), or null when nothing converts.
function compareAffinity(left: Affinity | null, right: Affinity | null): Affinity | null {
  return null; // TODO
}

// The value the column at `position` keeps. Throws SQLError for a rowid that is not an integer,
// and in a STRICT table for a value that does not fit the declared type.
function storeValue(table: TableInfo, position: number, value: Value): Value {
  return value; // TODO
}
