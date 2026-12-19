// en: A text object (iw aw iW aW i" a" i' a' i` a` i( a( i[ a[ i{ a{ i< a< ip ap) around the cursor.
// pt: Um objeto de texto (iw aw iW aW i" a" i' a' i` a` i( a( i[ a[ i{ a{ i< a< ip ap) em volta do cursor.
type TextObject = { start: Pos; to: Pos; kind: Kind; ok: boolean };

function textObject(doc: Doc, pos: Pos, key: string, count: number): TextObject | null {
  return null;
}
