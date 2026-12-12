package com.showup.observability

/**
 * Field names that must never leave the device in anything a human or an outside service can read.
 *
 * A deliberate mirror of `src/common/privacy/prohibited-fields.ts` on the backend, and of
 * `ProhibitedFields.swift` on iOS. All three lists are compared by
 * `audit/check-privacy-parity.py`, because a name added to one and not the others is a silent hole
 * -- the kind nobody notices until a phone number turns up in a crash report.
 *
 * Names are matched by NORMALISED form: lower-cased with punctuation removed, so `email`, `Email`
 * and `e_mail` are all caught, while safe look-alikes such as `age_band`, `city_geohash` and
 * `token_type` survive.
 */
internal object ProhibitedFields {

    private val PROHIBITED = setOf(
        // Unmasked PII
        "email",
        "phone",
        "phonenumber",
        "mobile",
        "lat",
        "latitude",
        "lng",
        "lon",
        "longitude",
        "gps",
        "coordinates",
        "coords",
        // How close a location fix was (Date 03, the arrival check-in and I'm here): it travels with the
        // coordinates.
        "accuracy",
        "accuracym",
        // Date 03, I'm here (SHOWUP-211): the reported point and how far it was from the meeting point
        // never leave the server; the 50 m check answers only yes or no. A coarse `distance_km` band (the
        // Date screen's "~1 km away") is a different key and is kept.
        "location",
        "distance",
        "distancem",
        "distancemeters",
        "distancemetres",
        "meters",
        "metres",
        // The other person's id (an I'm here confirm records who confirmed whom) and the scanned code's
        // one-way id: internal, never in an event, a push or a log.
        "partnerid",
        "partneruserid",
        "otheruserid",
        "confirmedby",
        "confirmedbyid",
        "codeid",
        "address",
        "streetaddress",
        // Private chat content
        "message",
        "messagetext",
        "messagebody",
        "text",
        "content",
        // Demographics (bucketed into age_band instead)
        "age",
        "dob",
        "birthdate",
        "dateofbirth",
        // Special-category profile answers, sensitivity class 2 (SHOWUP-168, 169, 172, 173). A
        // crash report built around a failed profile save could otherwise carry someone's religion
        // or orientation. Analytics records them as `field_id` + value under a class stamp, never
        // under these names, so withholding the names takes nothing from it.
        "gender",
        "orientation",
        "religion",
        "politics",
        // Substance use and relationship structure, Class 2 since SHOWUP-174 to 176 (registry 1.4.16-18):
        // the How I live alcohol and smoking answers, and the Life / Future partnership sets.
        "alcohol",
        "smoking",
        "partnership",
        "partnershipahead",
        // The 48hrs Check-In (SHOWUP-177): the gender filter is Class 2 (registry §10 meet_gender),
        // and the uplift is the user's own words, which "appear in no tracking payload" (story 06).
        "meetgender",
        "uplift",
        // Secrets. Note `code`: the one-time sign-in and email-verification payloads name the
        // secret `code`, so the bare name is withheld. An API error code is a different thing and
        // must be named `error_code` so it is not caught by this rule.
        "code",
        "otp",
        "otpcode",
        "smscode",
        "verificationcode",
        "pin",
        "password",
        "passcode",
        "pwd",
        "token",
        "accesstoken",
        "refreshtoken",
        "pushtoken",
        "authtoken",
        "apitoken",
        "sessionkey",
        "secret",
        "apikey",
        "card",
        "cardnumber",
        "creditcard",
        "cvv",
        "cvc",
        "pan",
    )

    /** Lower-case and strip punctuation, so naming style cannot slip a prohibited field through. */
    fun normalise(key: String): String =
        key.lowercase().filter { it in 'a'..'z' || it in '0'..'9' }

    /** Whether a field with this name must be withheld. */
    fun isProhibited(key: String): Boolean = normalise(key) in PROHIBITED

    /** The whole set, for the parity test. */
    fun all(): Set<String> = PROHIBITED
}
