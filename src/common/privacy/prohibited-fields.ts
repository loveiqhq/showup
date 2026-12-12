/**
 * The single list of field names that must never leave the backend in a record a human or an outside
 * service can read — analytics events (Epic 11) and log lines (Epic 16) both key off it, so the rule
 * cannot drift between them.
 *
 * Keys are matched by normalised form (lower-case, punctuation removed) so `email`, `Email` and
 * `e_mail` are all caught, while safe look-alikes such as `city_geohash`, `age_band` and `token_type`
 * are preserved.
 */

const PROHIBITED_NORMALISED = new Set<string>([
  // Unmasked PII
  'email',
  'phone',
  'phonenumber',
  'mobile',
  'lat',
  'latitude',
  'lng',
  'lon',
  'longitude',
  'gps',
  'coordinates',
  'coords',
  // How close a location fix was (Date 03, the arrival check-in and I'm here): it travels with the
  // coordinates.
  'accuracy',
  'accuracym',
  // Date 03, I'm here (SHOWUP-211): the reported point and how far it was from the meeting point
  // never leave the server; the 50 m check answers only yes or no. A coarse `distance_km` band (the
  // Date screen's "~1 km away") is a different key and is kept.
  'location',
  'distance',
  'distancem',
  'distancemeters',
  'distancemetres',
  'meters',
  'metres',
  // The other person's id (an I'm here confirm records who confirmed whom) and the scanned code's
  // one-way id: internal, never in an event, a push or a log.
  'partnerid',
  'partneruserid',
  'otheruserid',
  'confirmedby',
  'confirmedbyid',
  'codeid',
  'address',
  'streetaddress',
  // Private chat content
  'message',
  'messagetext',
  'messagebody',
  'text',
  'content',
  // Demographics (must be bucketed into age_band instead)
  'age',
  'dob',
  'birthdate',
  'dateofbirth',
  // Special-category profile answers -- sensitivity class 2 in the tracking registry (SHOWUP-168,
  // 169, 172, 173). They arrive as plain keys on PATCH /me/profile, so a failed save would otherwise
  // carry someone's religion or orientation into a log line or a Sentry report. Analytics records
  // these as `field_id` + value under a class stamp, never under these key names, so stripping the
  // names takes nothing away from it.
  'gender',
  'orientation',
  'religion',
  'politics',
  // Substance use and relationship structure, Class 2 since SHOWUP-174 to 176 (registry 1.4.16-18):
  // the How I live alcohol and smoking answers, and the Life / Future partnership sets.
  'alcohol',
  'smoking',
  'partnership',
  'partnershipahead',
  // The 48hrs Check-In (SHOWUP-177): the gender filter is Class 2 (registry §10 meet_gender), and
  // the uplift is the user's own words, which "appear in no tracking payload" (story 06).
  'meetgender',
  'uplift',
  // Secrets. Note `code`: our one-time sign-in and email-verification payloads name the secret
  // `code` (VerifyOtpDto.code, VerifyEmailDto.code), so the bare name must be withheld. An API error
  // code is a different thing and must be named `error_code` so it is not caught by this rule.
  'code',
  'otp',
  'otpcode',
  'smscode',
  'verificationcode',
  'pin',
  'password',
  'passcode',
  'pwd',
  'token',
  'accesstoken',
  'refreshtoken',
  'pushtoken',
  'authtoken',
  'apitoken',
  'sessionkey',
  'secret',
  'apikey',
  'card',
  'cardnumber',
  'creditcard',
  'cvv',
  'cvc',
  'pan',
]);

/** Lower-case and strip punctuation so naming style cannot slip a prohibited field through. */
export function normaliseKey(key: string): string {
  return key.toLowerCase().replace(/[^a-z0-9]/g, '');
}

/** Whether a field with this name must be withheld. */
export function isProhibitedKey(key: string): boolean {
  return PROHIBITED_NORMALISED.has(normaliseKey(key));
}
