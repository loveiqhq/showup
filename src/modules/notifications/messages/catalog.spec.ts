import { renderMessage } from './catalog';

describe('message catalog (EN/DE rendering)', () => {
  it('renders an English date reminder with interpolated params', () => {
    const msg = renderMessage('date_reminder', 'en', {
      time: '8:00 PM',
      venue: 'Café Central',
    });
    expect(msg.title).toMatch(/date/i);
    expect(msg.body).toContain('8:00 PM');
    expect(msg.body).toContain('Café Central');
  });

  it('renders the German variant differently from English', () => {
    const en = renderMessage('date_reminder', 'en', {
      time: '20:00',
      venue: 'X',
    });
    const de = renderMessage('date_reminder', 'de', {
      time: '20:00',
      venue: 'X',
    });
    expect(de.body).not.toBe(en.body);
    expect(de.body).toContain('20:00');
  });

  it('renders the I’m here push (Date 03, temporary copy): {name} repeated, no pronoun', () => {
    expect(renderMessage('date_partner_here', 'en', { name: 'Max' })).toEqual({
      title: 'Your date with Max',
      body: 'Max is here at your meeting point.',
    });
    expect(renderMessage('date_partner_here', 'de', { name: 'Max' })).toEqual({
      title: 'Dein Date mit Max',
      body: 'Max ist an eurem Treffpunkt.',
    });
  });

  it('renders neutral I’m here copy when the name is empty', () => {
    expect(renderMessage('date_partner_here', 'en', { name: '' })).toEqual({
      title: 'Your date',
      body: 'Your date is here at your meeting point.',
    });
    expect(renderMessage('date_partner_here', 'de', { name: '' })).toEqual({
      title: 'Dein Date',
      body: 'Dein Date ist an eurem Treffpunkt.',
    });
  });

  it('renders the two I’m here reminders (Date 03, temporary copy) with typographic apostrophes', () => {
    expect(
      renderMessage('date_im_here_open', 'en', { name: 'Leonie' }),
    ).toEqual({
      title: 'Your date with Leonie',
      body: 'You can tap I’m here',
    });
    expect(
      renderMessage('date_im_here_nudge', 'en', { name: 'Leonie' }),
    ).toEqual({
      title: 'Your date with Leonie',
      body: 'Are you there? Tap I’m here',
    });
    expect(renderMessage('date_im_here_open', 'en', { name: '' }).title).toBe(
      'Your date',
    );
    expect(
      renderMessage('date_im_here_open', 'de', { name: 'Leonie' }),
    ).toEqual({
      title: 'Dein Date mit Leonie',
      body: 'Du kannst jetzt auf I’m here tippen',
    });
    expect(renderMessage('date_im_here_nudge', 'de', { name: '' })).toEqual({
      title: 'Dein Date',
      body: 'Bist du da? Tippe auf I’m here',
    });
    for (const type of ['date_im_here_open', 'date_im_here_nudge'] as const) {
      for (const locale of ['en', 'de'] as const) {
        const m = renderMessage(type, locale, { name: 'Leonie' });
        expect(`${m.title} ${m.body}`).not.toContain("'");
      }
    }
  });

  it('renders the Date 07 cancel push (temporary copy) in full, with and without a name', () => {
    expect(renderMessage('date_cancelled', 'en', { name: 'Max' })).toEqual({
      title: 'Max cancelled your date',
      body: 'Open Show Up to see what happens next.',
    });
    expect(renderMessage('date_cancelled', 'en', { name: '' })).toEqual({
      title: 'Your date was cancelled',
      body: 'Open Show Up to see what happens next.',
    });
    expect(renderMessage('date_cancelled', 'de', { name: 'Max' })).toEqual({
      title: 'Max hat euer Date abgesagt',
      body: '\u00d6ffne Show Up, um zu sehen, wie es weitergeht.',
    });
    expect(renderMessage('date_cancelled', 'de', { name: '' })).toEqual({
      title: 'Dein Date wurde abgesagt',
      body: '\u00d6ffne Show Up, um zu sehen, wie es weitergeht.',
    });
  });

  it('renders the Date 08 partner-ended push (temporary copy) in full, with and without a name', () => {
    expect(
      renderMessage('date_partner_ended', 'en', { name: 'Leonie' }),
    ).toEqual({
      title: 'Leonie ended your date',
      body: 'Open Show Up to see what happens next.',
    });
    expect(renderMessage('date_partner_ended', 'en', { name: '' })).toEqual({
      title: 'Your date was ended',
      body: 'Open Show Up to see what happens next.',
    });
    expect(
      renderMessage('date_partner_ended', 'de', { name: 'Leonie' }),
    ).toEqual({
      title: 'Leonie hat euer Date beendet',
      body: 'Öffne Show Up, um zu sehen, wie es weitergeht.',
    });
    expect(renderMessage('date_partner_ended', 'de', { name: '' })).toEqual({
      title: 'Dein Date wurde beendet',
      body: 'Öffne Show Up, um zu sehen, wie es weitergeht.',
    });
  });

  it('renders the Date 05 change pushes in English and German (interim copy)', () => {
    expect(
      renderMessage('date_change_suggested', 'en', {
        name: 'Max',
        deadline: '18:30',
      }),
    ).toEqual({
      title: 'Max suggested a change',
      body: 'Answer in Show Up before 18:30.',
    });
    expect(
      renderMessage('date_change_suggested', 'de', {
        name: 'Max',
        deadline: '18:30',
      }),
    ).toEqual({
      title: 'Max schlägt eine Änderung vor',
      body: 'Antworte in Show Up bis 18:30.',
    });
    expect(renderMessage('date_change_agreed', 'en', { name: 'Max' })).toEqual({
      title: 'Max agreed to your change',
      body: "It's now binding for you both.",
    });
    expect(renderMessage('date_change_agreed', 'de', { name: 'Max' })).toEqual({
      title: 'Max hat deiner Änderung zugestimmt',
      body: 'Sie gilt jetzt für euch beide.',
    });
    expect(renderMessage('date_change_expired', 'en', {})).toEqual({
      title: "Your change wasn't agreed",
      body: 'The original time and place stay.',
    });
    expect(renderMessage('date_change_expired', 'de', {})).toEqual({
      title: 'Deine Änderung wurde nicht bestätigt',
      body: 'Die ursprüngliche Zeit und der Ort bleiben.',
    });
  });

  it('renders neutral change copy when the name is empty', () => {
    expect(
      renderMessage('date_change_suggested', 'en', {
        name: '',
        deadline: '18:30',
      }).title,
    ).toBe('Your date suggested a change');
    expect(
      renderMessage('date_change_suggested', 'de', {
        name: '',
        deadline: '18:30',
      }).title,
    ).toBe('Dein Date schlägt eine Änderung vor');
    expect(renderMessage('date_change_agreed', 'en', { name: '' }).title).toBe(
      'Your date agreed to your change',
    );
    expect(renderMessage('date_change_agreed', 'de', { name: '' }).title).toBe(
      'Dein Date hat deiner Änderung zugestimmt',
    );
  });

  it('renders a discreet check-in expiry reminder (no location detail)', () => {
    const en = renderMessage('check_in_expiry', 'en', {});
    expect(en.title.length).toBeGreaterThan(0);
    expect(en.body.length).toBeGreaterThan(0);
  });

  it('renders transactional email content (email verification)', () => {
    const en = renderMessage('email_verification', 'en', { code: '123456' });
    expect(en.body).toContain('123456');
    const de = renderMessage('email_verification', 'de', { code: '123456' });
    expect(de.body).toContain('123456');
  });

  it('falls back to English for an unknown locale', () => {
    const en = renderMessage('password_reset', 'en', { code: '999' });
    const unknown = renderMessage('password_reset', 'fr' as unknown as 'en', {
      code: '999',
    });
    expect(unknown.body).toBe(en.body);
  });

  it('throws for an unknown message type', () => {
    expect(() => renderMessage('nope' as never, 'en', {})).toThrow(/template/i);
  });
});
