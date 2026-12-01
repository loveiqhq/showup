import { textFor } from './ice-breaker-text';

const row = (text_de: string | null) => ({ text_en: 'English', text_de });

describe('textFor', () => {
  it('gives the German text to a de user when it is set', () => {
    expect(textFor(row('Deutsch'), 'de')).toBe('Deutsch');
  });

  it('falls back to English when the German text is null', () => {
    expect(textFor(row(null), 'de')).toBe('English');
  });

  it('falls back to English when the German text is empty or blank', () => {
    expect(textFor(row(''), 'de')).toBe('English');
    expect(textFor(row('   '), 'de')).toBe('English');
  });

  it('gives English to an en user even when German exists', () => {
    expect(textFor(row('Deutsch'), 'en')).toBe('English');
  });

  it('gives English to any other locale', () => {
    expect(textFor(row('Deutsch'), 'fr')).toBe('English');
  });
});
