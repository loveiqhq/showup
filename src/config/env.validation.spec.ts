import { validationSchema } from './env.validation';

/** The boot validation of `IM_HERE_CODE_SECRET` (Date 03, SHOWUP-211; spec R8). */
describe('env validation: IM_HERE_CODE_SECRET', () => {
  const base = {
    DB_HOST: 'localhost',
    DB_USER: 'showup',
    DB_PASSWORD: 'showup',
    DB_NAME: 'showup',
    JWT_ACCESS_SECRET: 'a-jwt-secret-long-enough',
  };
  const LONG = 'x'.repeat(32);
  const check = (env: Record<string, string>) =>
    validationSchema.validate({ ...base, ...env }, { abortEarly: false }).error;

  it('is required in production', () => {
    expect(check({ NODE_ENV: 'production' })?.message).toMatch(
      /IM_HERE_CODE_SECRET/,
    );
    expect(
      check({ NODE_ENV: 'production', IM_HERE_CODE_SECRET: '' })?.message,
    ).toMatch(/IM_HERE_CODE_SECRET/);
  });

  it('needs at least 32 characters wherever it is set', () => {
    expect(
      check({ NODE_ENV: 'production', IM_HERE_CODE_SECRET: 'x'.repeat(31) })
        ?.message,
    ).toMatch(/IM_HERE_CODE_SECRET/);
    expect(
      check({ NODE_ENV: 'local', IM_HERE_CODE_SECRET: 'short' })?.message,
    ).toMatch(/IM_HERE_CODE_SECRET/);
  });

  it('accepts a long secret in production', () => {
    expect(
      check({ NODE_ENV: 'production', IM_HERE_CODE_SECRET: LONG }),
    ).toBeUndefined();
  });

  it('may be unset or empty outside production', () => {
    for (const NODE_ENV of ['local', 'development', 'staging', 'test']) {
      expect(check({ NODE_ENV })).toBeUndefined();
      expect(check({ NODE_ENV, IM_HERE_CODE_SECRET: '' })).toBeUndefined();
    }
    expect(check({})).toBeUndefined();
  });
});
