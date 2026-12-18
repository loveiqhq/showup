import * as Joi from 'joi';

/**
 * Joi schema validating environment variables at boot. The app fails fast (and reports every
 * problem, not just the first — abortEarly:false in AppModule) when a required variable is
 * missing or malformed. Required vars are limited to what the backend cannot run without (the
 * database); integration credentials are optional so each environment can enable them as needed.
 */
export const validationSchema = Joi.object({
  // Application. REQUIRED, no default: a deploy that forgot it used to boot as `local`, which signs
  // I'm here codes with the committed dev secret (anyone could forge one) and exposes OTPs
  // (SHOWUP-216 audit, 18 Dec 2026). Local `.env`, CI and Jest all set it.
  NODE_ENV: Joi.string()
    .valid('local', 'development', 'staging', 'production', 'test')
    .required(),
  PORT: Joi.number().port().default(3000),
  APP_NAME: Joi.string().default('showup-backend'),
  CORS_ORIGINS: Joi.string().default('*'),
  // Date 06's end routes and Date 07's cancel (R1). Unset = on everywhere; false hides them.
  DATE_ENDS_ENABLED: Joi.string()
    .valid('true', 'false')
    .insensitive()
    .optional(),

  // Date 09's +2 h switch (SHOWUP-200). Unset = off; true turns the sweep on (after flow 10 exists).
  DATE_TIMEOUT_ENABLED: Joi.string()
    .valid('true', 'false')
    .insensitive()
    .optional(),

  // Database (required)
  DB_HOST: Joi.string().required(),
  DB_PORT: Joi.number().port().default(5432),
  DB_USER: Joi.string().required(),
  DB_PASSWORD: Joi.string().required(),
  DB_NAME: Joi.string().required(),
  DB_SSL: Joi.boolean().default(false),
  DB_MIGRATIONS_RUN: Joi.boolean().default(false),
  DB_LOGGING: Joi.boolean().default(false),

  // Redis (used by BullMQ — Epic 17)
  REDIS_HOST: Joi.string().default('localhost'),
  REDIS_PORT: Joi.number().port().default(6379),
  REDIS_PASSWORD: Joi.string().allow('').optional(),

  // API docs
  SWAGGER_ENABLED: Joi.boolean().default(true),
  // The remote flag `filters_dealbreakers` (SHOWUP-189); off until matching applies the soft range.
  FILTERS_DEALBREAKERS: Joi.boolean().default(false),
  SWAGGER_PATH: Joi.string().default('docs'),
  SWAGGER_USER: Joi.string().allow('').optional(),
  SWAGGER_PASSWORD: Joi.string().allow('').optional(),

  // RevenueCat (Epic 9)
  REVENUECAT_API_KEY: Joi.string().allow('').optional(),
  REVENUECAT_WEBHOOK_SECRET: Joi.string().allow('').optional(),

  // Firebase Cloud Messaging (Epic 10)
  FCM_PROJECT_ID: Joi.string().allow('').optional(),
  FCM_CLIENT_EMAIL: Joi.string().allow('').optional(),
  FCM_PRIVATE_KEY: Joi.string().allow('').optional(),

  // Transactional email (Epic 10). 'log' = dev stub; 'ses' = AWS SES (eu-west-1).
  EMAIL_PROVIDER: Joi.string().valid('log', 'ses').default('log'),
  EMAIL_FROM: Joi.string().default('no-reply@showup.app'),
  EMAIL_REPLY_TO: Joi.string().allow('').optional(),
  AWS_SES_REGION: Joi.string().default('eu-west-1'),
  AWS_ACCESS_KEY_ID: Joi.string().allow('').optional(),
  AWS_SECRET_ACCESS_KEY: Joi.string().allow('').optional(),

  // Notifications tuning (Epic 10)
  DATE_REMINDER_LEAD_MINUTES: Joi.number().integer().positive().default(60),
  CHECK_IN_EXPIRY_LEAD_MINUTES: Joi.number().integer().positive().default(10),
  DEFAULT_LOCALE: Joi.string().valid('en', 'de').default('en'),

  // Google Places API (New), server side only (Date 05, SHOWUP-196). Unset = fixture venues outside
  // production; unset in production = the change-place routes answer 503.
  GOOGLE_PLACES_API_KEY: Joi.string().allow('').optional(),

  // PostHog EU (Epic 11)
  POSTHOG_ENABLED: Joi.boolean().default(false),
  POSTHOG_API_KEY: Joi.string().allow('').optional(),
  POSTHOG_HOST: Joi.string().uri().default('https://eu.i.posthog.com'),

  // Sentry (Epic 16)
  SENTRY_ENABLED: Joi.boolean().default(false),
  SENTRY_DSN: Joi.string().allow('').optional(),
  SENTRY_ENVIRONMENT: Joi.string().allow('').optional(),

  // CMS (Epic 13)
  CMS_BASE_URL: Joi.string().uri().allow('').optional(),
  CMS_API_KEY: Joi.string().allow('').optional(),

  // Auth & tokens (Epic 2)
  JWT_ACCESS_SECRET: Joi.string().min(16).required(),
  // Signs the I'm here code one person shows and the other scans (Date 03, SHOWUP-211). At least 32
  // characters, required in every NODE_ENV but local and test (staging and development included: a
  // committed dev secret would let anyone forge a code there). Local and test may leave it unset.
  IM_HERE_CODE_SECRET: Joi.when('NODE_ENV', {
    is: Joi.valid('local', 'test'),
    then: Joi.string().min(32).allow('').optional(),
    otherwise: Joi.string().min(32).required(),
  }),
  JWT_ACCESS_TTL: Joi.string().default('15m'),
  JWT_REFRESH_TTL: Joi.string().default('30d'),
  // 6 digits is the product rule. This default MUST match configuration.ts: the validated schema's
  // defaults are applied back onto the environment, so a mismatch here silently wins over that file.
  OTP_LENGTH: Joi.number().integer().min(4).max(8).default(6),
  OTP_TTL: Joi.number().integer().positive().default(300),
  OTP_MAX_ATTEMPTS: Joi.number().integer().positive().default(5),
  OTP_RESEND_COOLDOWN: Joi.number().integer().positive().default(60),
  AUTH_EXPOSE_OTP: Joi.boolean().optional(),
  THROTTLE_TTL_MS: Joi.number().integer().positive().default(60000),
  THROTTLE_LIMIT: Joi.number().integer().positive().default(60),

  // Social login (Epic 2) — comma-separated client IDs; optional until configured
  GOOGLE_CLIENT_IDS: Joi.string().allow('').optional(),
  APPLE_CLIENT_IDS: Joi.string().allow('').optional(),
  APPLE_ISSUER: Joi.string().uri().default('https://appleid.apple.com'),
});
