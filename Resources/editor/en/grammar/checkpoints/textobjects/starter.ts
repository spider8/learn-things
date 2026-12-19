// A text object (iw aw iW aW i" a" i' a' i` a` i( a( i[ a[ i{ a{ i< a< ip ap) around the cursor.
type TextObject = { start: Pos; to: Pos; kind: Kind; ok: boolean };

function textObject(doc: Doc, pos: Pos, key: string, count: number): TextObject | null {
  return null;
}
