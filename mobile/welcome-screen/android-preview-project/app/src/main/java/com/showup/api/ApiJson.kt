package com.showup.api

import com.showup.api.generated.infrastructure.Serializer
import com.showup.api.generated.model.ReviewVariant
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.KSerializer
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonEncoder
import kotlinx.serialization.json.JsonUnquotedLiteral
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.modules.SerializersModule
import kotlinx.serialization.modules.overwriteWith
import java.math.BigDecimal
import okhttp3.MediaType.Companion.toMediaType
import retrofit2.Converter
import retrofit2.converter.kotlinx.serialization.asConverterFactory
import retrofit2.converter.scalars.ScalarsConverterFactory

/**
 * The JSON the app sends. It differs from the generated default in exactly one setting, and that
 * setting is the difference between a partial update and a destructive one.
 *
 * WHY THIS EXISTS
 *
 * The generated `Serializer` builds its `Json` with `encodeDefaults = true`. Every optional field
 * on a generated request model defaults to `null`, so a body built to change one field arrives
 * carrying every other field explicitly set to null:
 *
 *     UpsertProfileDto(hiddenFields = listOf("age"))
 *     -> {"dateOfBirth":null,"displayName":null,"gender":null,
 *         "hiddenFields":["age"],"isVisible":null,"lookingFor":null}
 *
 * The backend's `PATCH /me/profile` applies any key that is present. An explicit null is present.
 * So that request would clear the user's name, date of birth, gender and looking-for, and set a
 * NOT NULL boolean column to null. A request meant to hide an age would empty the profile.
 *
 * `encodeDefaults = false` omits an unset optional entirely, which is what "optional" means in the
 * contract and what PATCH semantics require. Required fields have no default and are unaffected.
 *
 * WHY NOT EDIT THE GENERATED FILE
 *
 * It lives in `build/` and is rewritten on every build; a fix there survives exactly until the next
 * one. `ApiClient` takes `converterFactories` as a constructor parameter precisely so callers can
 * do this, so this is the generator's own seam rather than a workaround.
 *
 * Decoding is unaffected: `encodeDefaults` governs serialisation only.
 */
/**
 * A `number` in the contract is a JSON number on the wire. The generated adapter writes a BigDecimal as a
 * quoted string, which the backend's `@IsNumber` refuses (the arrival check-in's `accuracyM`, SHOWUP-195,
 * would have been a 400 on every real fix). Reads accept both forms.
 */
@OptIn(ExperimentalSerializationApi::class)
object NumberBigDecimalSerializer : KSerializer<BigDecimal> {
    override val descriptor: SerialDescriptor = PrimitiveSerialDescriptor("BigDecimal", PrimitiveKind.STRING)

    override fun deserialize(decoder: Decoder): BigDecimal =
        BigDecimal((decoder as? JsonDecoder)?.decodeJsonElement()?.jsonPrimitive?.content ?: decoder.decodeString())

    override fun serialize(encoder: Encoder, value: BigDecimal) {
        if (encoder is JsonEncoder) encoder.encodeJsonElement(JsonUnquotedLiteral(value.toPlainString())) else encoder.encodeString(value.toPlainString())
    }
}

/**
 * `reviewVariant` on the ended outcome, read leniently (Review 01, R5). The generator writes every enum as strict and marks
 * the property `@Contextual`, so `coerceInputValues` cannot reach it and a value this build has never heard of would fail the
 * WHOLE date read. This reads an unknown wire value as `unsafe`: the client treats every variant but `normal` the same way
 * (no review is built for it yet, see `com.showup.review.ReviewVariant`), so which non-normal value it lands on changes
 * nothing, and the date flow stays as it was. Writing is the generated value.
 */
object LenientReviewVariantSerializer : KSerializer<ReviewVariant> {
    override val descriptor: SerialDescriptor = PrimitiveSerialDescriptor("ReviewVariant", PrimitiveKind.STRING)

    override fun deserialize(decoder: Decoder): ReviewVariant {
        val wire = decoder.decodeString()
        return ReviewVariant.entries.firstOrNull { it.value == wire } ?: ReviewVariant.unsafe
    }

    override fun serialize(encoder: Encoder, value: ReviewVariant) = encoder.encodeString(value.value)
}

object ApiJson {
    val json: Json = Json {
        // Same adapters as the generated default -- the contextual date/UUID adapters are required
        // for OffsetDateTime fields to decode at all -- except the BigDecimal one, which writes a number.
        serializersModule = Serializer.kotlinxSerializationAdapters.overwriteWith(
            SerializersModule {
                contextual(BigDecimal::class, NumberBigDecimalSerializer)
                contextual(ReviewVariant::class, LenientReviewVariantSerializer)
            },
        )
        encodeDefaults = false
        ignoreUnknownKeys = true
        isLenient = true
    }

    /**
     * Pass to `ApiClient(converterFactories = ...)`. Order matches the generated default:
     * scalars first, then JSON.
     */
    val converterFactories: List<Converter.Factory> = listOf(
        ScalarsConverterFactory.create(),
        json.asConverterFactory("application/json".toMediaType()),
    )
}
