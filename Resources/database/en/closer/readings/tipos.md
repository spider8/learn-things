## The value has the type

In most databases a column's type is a rule. In SQLite it is the value that has a type, and you have already met them: the serial types of the record checkpoint. A record keeps a NULL, an integer in 0 to 8 bytes (0 and 1 are in the type itself), a real in 8, a text or a blob. Those are the five **storage classes**, and nothing in the file ties a column to one of them. Two rows of the same table can hold an integer and a text in the same column, and SQLite reads both without complaint.

So what is the type in `CREATE TABLE person(age INTEGER)` for? It gives the column an **affinity**: the class the column prefers. SQLite reads the type with five rules, in order, and the first that matches wins:

```figure affinity-rules
The five rules in order, with the types each one catches: the first that matches decides the affinity, and the ones after it are not tried.
```

The rules look at substrings because SQLite wanted to take the `CREATE TABLE` of other databases as it was written. The price is a few surprises: `FLOATING POINT` contains `INT` and is an integer column, `CHARINT` is too, and `STRING` matches nothing and is NUMERIC. The type is kept exactly as declared, in the SQL of `sqlite_schema`, and the affinity is worked out again every time the schema is read.

## On the way in

Before a value is stored, the column's affinity gets a chance to convert it:

- A **TEXT** column turns numbers into text. The integer 7 becomes `'7'`, the real 7.5 becomes `'7.5'`, and 1e20 becomes `'1.0e+20'`, the way SQLite prints reals.
- An **INTEGER**, **REAL** or **NUMERIC** column turns text into a number when the whole text is a decimal number, with spaces around it allowed: `'12'`, `' 3.5 '`, `'1e3'`. A text with anything else in it stays text: `'12abc'`, `'0x10'`, `'1e'`, and the empty text.
- A **BLOB** column converts nothing.
- NULL is never converted.

Nothing is refused. A temperature column that receives `'n/a'` keeps `'n/a'`, and a program that reads it gets a text where it expected a number. That is the deal SQLite offers: a conversion that changes nothing important happens quietly, and anything else is the program's business.

One column is stricter than the rest. The `INTEGER PRIMARY KEY` is the rowid, the key of the B-tree, and it can only be an integer. It converts with INTEGER affinity, so `'6.0'` and `' 8 '` become 6 and 8, and whatever is left that is not an integer fails with `datatype mismatch`.

## Before a comparison

Affinity also acts when two values are compared, because a text and a number are never equal. The order between the classes is fixed: NULL, then the numbers, integers and reals mixed together, then the texts, and the blobs last. It is the order `ORDER BY` and the indexes follow. Without a conversion, `WHERE age = '30'` would find nothing in a column of integers. So before comparing, SQLite looks at both sides. A side that is a column has that column's affinity; a value written in the query, or the result of a calculation, has none.

- If either side has INTEGER, REAL or NUMERIC affinity, the other side is converted as a numeric column would convert it.
- Otherwise, if one side is a TEXT column and the other has no affinity, the other side is converted to text.
- Otherwise nothing changes.

So `age = '30'` finds the 30, and `name = 42`, on a TEXT column, finds the text `'42'`. Comparisons between text follow the byte order, so `name < 9` on a TEXT column puts `'10'` before `'9'`.

```figure affinity-converter
What a column does to a value on the way in and in a comparison: only a column converts the other side.
```

The pocket database converts only the values written in the query, before it plans. That is enough for the index: `age = '30'` becomes `age = 30` and the index on `age` can be used. Real SQLite also converts between two columns and between a column and a calculation, row by row; the pocket database leaves those as they are.

## STRICT

In 2021 SQLite added `STRICT` tables, for programs that want the rule instead of the preference. A STRICT table accepts only six types, `INT`, `INTEGER`, `REAL`, `TEXT`, `BLOB` and `ANY`, and refuses any other name when the table is created. Every value still goes through the affinity first, so `'42'` in an INTEGER column is stored as 42. What still does not fit after that is refused:

```text
cannot store TEXT value in INTEGER column person.age
```

A REAL column takes integers, and `ANY` takes anything, without converting it: in a STRICT table, ANY has BLOB affinity. Outside STRICT, a column declared `ANY` matches no rule and is NUMERIC.

## What the pocket database leaves out

- **Blobs.** The pocket database's values are only NULL, numbers and text, and the record checkpoint refuses the serial type of a blob. A BLOB column in a STRICT table refuses every value other than NULL.
- **Integers and reals.** JavaScript has one kind of number, so 3 and 3.0 are the same value. The pocket database stores a whole real as an integer, and a TEXT column gets `'3'` where SQLite writes `'3.0'`. The console shows numbers from REAL columns with their point, as `sqlite3` does.
- **`typeof()` and `CAST`.** Both would need the evaluator to know the storage class of every value.
- **Collations.** Text is compared byte by byte. SQLite also has `NOCASE`, which ignores the case of ASCII letters, and `RTRIM`, which ignores trailing spaces, declared on a column or written in a comparison.
- **Large integers.** Past 2^53, integers lose their last digits, as they do everywhere in JavaScript.
