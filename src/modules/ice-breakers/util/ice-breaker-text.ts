/**
 * The text a user reads: German only when their language is `de` AND a German text exists; otherwise
 * English. Blank counts as missing so a half-filled translation never shows an empty card.
 */
export function textFor(
  row: { text_en: string; text_de: string | null },
  locale: string,
): string {
  if (locale === 'de' && row.text_de && row.text_de.trim() !== '') {
    return row.text_de;
  }
  return row.text_en;
}
