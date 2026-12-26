plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
    id("org.openapi.generator")
}

// The OpenAPI contract, emitted from the NestJS backend by `npm run openapi:emit` at the repo root.
//
// The path reaches out of the Android project because backend and both apps share one repository.
// That is a real coupling to the repo layout, and it is the deliberate trade: the alternative is
// publishing the spec as an artifact and downloading it, which makes an app build need the network
// and a live pipeline. If the apps ever move to their own repository, this is the line that has to
// change.
val openApiSpec = file("$rootDir/../../../openapi.json")

// WHY GENERATED CODE IS NOT COMMITTED
//
// Committing it means every backend field rename produces a large diff nobody reads, and -- worse --
// it makes the generated files *editable*. The moment somebody fixes a bug by hand in a generated
// file, the generator stops being a source of truth and becomes a suggestion. Writing into build/
// removes the temptation structurally: the next build erases it.
val generatedApiDir = layout.buildDirectory.dir("generated/openapi")

openApiGenerate {
    generatorName.set("kotlin")
    inputSpec.set(openApiSpec.absolutePath)
    outputDir.set(generatedApiDir.map { it.asFile.absolutePath })

    apiPackage.set("com.showup.api.generated.api")
    modelPackage.set("com.showup.api.generated.model")
    packageName.set("com.showup.api.generated")

    // jvm-retrofit2 rather than the multiplatform or plain-jvm libraries: this is a single-platform
    // Android app, Retrofit is the interface style Android developers already read, and it composes
    // with OkHttp -- which is where the auth interceptor lives, keeping tokens out of every
    // generated endpoint method.
    library.set("jvm-retrofit2")
    // One line of the stock template overridden: a DELETE with a body (DELETE /me/push-tokens) came
    // out as @DELETE + @Body, which Retrofit rejects at call time. See the template's own header.
    templateDir.set("$projectDir/openapi-templates")

    configOptions.set(
        mapOf(
            // kotlinx.serialization rather than Moshi or Gson: it is compile-time generated, so it
            // needs no reflection and therefore almost no R8 keep rules. Moshi's reflective adapter
            // would need a keep rule per model, and a missing one fails only in release.
            "serializationLibrary" to "kotlinx_serialization",
            "dateLibrary" to "java8",
            // Coroutines instead of Call<T>. Every caller is already in a coroutine.
            "useCoroutines" to "true",
        )
    )

    // No globalProperties filter here, deliberately. Setting `supportingFiles` on its own reads as
    // "generate supporting files" but acts as "generate ONLY supporting files" -- it produced the
    // infrastructure package and zero APIs or models. The generator also writes a build.gradle,
    // settings.gradle and README alongside; those are harmless, because only the src/main/kotlin
    // subtree is added to the source set and Gradle never looks for a nested project inside build/.
}

// Generation must happen before anything tries to compile against it. Depending on preBuild rather
// than on the Kotlin compile task is deliberate: preBuild runs for every variant, so debug, release
// and unit tests all get the same generated sources without three separate wirings.
tasks.named("preBuild") { dependsOn("openApiGenerate") }

android {
    // Must match the `import com.showup.R` in WelcomeScreen.kt
    namespace = "com.showup"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.showup"
        // API 30 (Android 11), confirmed by the product side on 2026-09-01. It was 24, which is
        // 2016 and well under 1% of active devices -- the cost of that floor was desugaring, more
        // OEM quirks, and testing on hardware essentially nobody runs.
        minSdk = 30
        // API 36 (Android 16). Google Play has required this of new apps and updates since
        // 31 August 2026 -- below it, the first submission is simply rejected.
        targetSdk = 36
        versionCode = 1
        versionName = "0.1"
    }

    // One base URL per build type, read from BuildConfig rather than chosen at runtime. A runtime
    // condition can be wrong -- a debug flag left on, an environment variable unset -- and then a
    // release build talks to staging. This way the URL is decided by which build you made.
    //
    // These mirror the three-branch workflow in CONTRIBUTING.md: development, staging, main.
    buildTypes {
        debug {
            // 10.0.2.2 is the host machine as seen from the Android emulator; localhost inside the
            // emulator is the emulator itself.
            buildConfigField("String", "API_BASE_URL", "\"http://10.0.2.2:3000/\"")
            // Crash reporting off in debug: a crash you are looking at in the debugger does not
            // need to travel to a server, and development noise would drown real reports.
            buildConfigField("boolean", "SENTRY_ENABLED", "false")
            buildConfigField("String", "SENTRY_DSN", "\"\"")
        }
        release {
            // On now rather than later, deliberately. R8 breaks the things it cannot see -- data
            // loaded by a name built at runtime, anything reached by reflection -- and it breaks
            // them ONLY in release, so a debug build keeps working and the failure waits until the
            // build that goes to the store. Switching it on while the app is five screens means
            // any such breakage is found today, against code we still remember.
            isMinifyEnabled = true
            // Unused drawables, layouts and strings as well as unused code. Our 245 flag PNGs are
            // in assets/, which is never shrunk, so they are unaffected.
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            buildConfigField("String", "API_BASE_URL", "\"https://api.showup.example/\"")
            // Still false, and the DSN still empty. Off is the committed default so the repository
            // carries no credential and anyone can build it; both are supplied by the release
            // pipeline when there is one. The DSN must be an EU-region ingest host.
            buildConfigField("boolean", "SENTRY_ENABLED", "false")
            buildConfigField("String", "SENTRY_DSN", "\"\"")
        }
    }

    // The generated client is compiled as part of the app rather than as a separate module: one
    // module, one build, and nothing to publish. It is still isolated in package terms
    // (com.showup.api.generated), which is what the "never edit generated code" rule relies on.
    sourceSets {
        getByName("main") {
            java.srcDir(generatedApiDir.map { it.dir("src/main/kotlin") })
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    testOptions {
        // Robolectric needs the real resources -- fonts and the drawable the welcome card uses.
        unitTests.isIncludeAndroidResources = true
        // android.jar in a unit test is stubs that THROW. Without this, touching anything from
        // the framework -- android.util.Log, in AuthTrace -- fails the test with "not mocked"
        // rather than doing nothing, which is a strange default for code whose whole job is to
        // be absent from a test. Robolectric tests provide the real implementations regardless;
        // this only affects the plain JVM ones.
        unitTests.isReturnDefaultValues = true
        unitTests.all {
            // 2 GB FOR THE TEST JVM, where Gradle's default is 512 MB. The fit harnesses render
            // every screen state at 17 phone sizes and three type sizes under Robolectric -- about
            // 1,300 compositions in PickFitTest alone (SHOWUP-174 to 176) -- and the suite ran out
            // of heap on CI at 512 the day those landed, failing every test after it.
            it.maxHeapSize = "2g"
            // A FRESH JVM EVERY FOUR CLASSES. 2 GB alone was not enough: Robolectric keeps a little
            // of every composition it renders, so the heap fills ACROSS classes, not within one --
            // each fit class passes on its own, and the 66 sharing one JVM ran out partway through
            // on CI (13 October 2026, "OutOfMemoryError ... 125 tests completed, 14 failed"). A
            // restart frees all of it, for a few seconds of start-up each.
            it.setForkEvery(4)
            // Two at once on CI, which has 4 cores and 16 GB, to win that start-up back. One
            // locally: this machine reaps a Gradle run that asks for too much memory.
            if (System.getenv("CI") != null) it.maxParallelForks = 2
            // THE SCREENSHOT HARNESS RUNS ALONE, in its own invocation: `-Pevidence` runs only it,
            // and the ordinary run excludes it. It draws real Views with animations off, and a
            // Compose test sharing its JVM afterwards never goes idle -- three MediaAboveTheFoldTest
            // failures on PR #143, the day a new class shifted the fork grouping. The reasons are in
            // the header of EvidenceScreenshots.kt. CI runs both.
            if (project.hasProperty("evidence")) {
                it.filter.includeTestsMatching("com.showup.fit.EvidenceScreenshots")
                // The Match Mate pixel probe (SHOWUP-201, audit/pixel-201) draws real Views like the harness above.
                it.filter.includeTestsMatching("com.showup.fit.MatchMatePixelProbe")
                // The I'm here pixel probe (SHOWUP-211, audit/pixel-211), likewise.
                it.filter.includeTestsMatching("com.showup.fit.ImHerePixelProbe")
                // The Date 01 update's pixel probe (SHOWUP-212, audit/pixel-212), likewise.
                it.filter.includeTestsMatching("com.showup.date.DatePixelProbe")
                // The Date 03 addendum's pixel probe (SHOWUP-216, audit/pixel-216), likewise.
                it.filter.includeTestsMatching("com.showup.date.AddendumPixelProbe")
                // Date 08's pixel probe (SHOWUP-217, audit/pixel-217), likewise.
                it.filter.includeTestsMatching("com.showup.date.PartnerEndPixelProbe")
                // Date 11's pixel probe (SHOWUP-215, audit/pixel-215), likewise.
                it.filter.includeTestsMatching("com.showup.date.CallOffPixelProbe")
            } else {
                it.filter.excludeTestsMatching("com.showup.fit.EvidenceScreenshots")
                it.filter.excludeTestsMatching("com.showup.fit.MatchMatePixelProbe")
                it.filter.excludeTestsMatching("com.showup.fit.ImHerePixelProbe")
                it.filter.excludeTestsMatching("com.showup.date.DatePixelProbe")
                it.filter.excludeTestsMatching("com.showup.date.AddendumPixelProbe")
                it.filter.excludeTestsMatching("com.showup.date.PartnerEndPixelProbe")
                it.filter.excludeTestsMatching("com.showup.date.CallOffPixelProbe")
            }
        }
    }
}

dependencies {
    // ── the generated API client's runtime dependencies ─────────────────────────
    // The generator emits interfaces and data classes; these are what make them work. Versions are
    // pinned rather than ranged, because a client that regenerates itself is quite enough moving
    // parts without the HTTP stack moving too.
    implementation("com.squareup.retrofit2:retrofit:2.11.0")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")

    // These three are not optional extras -- the generated infrastructure/ApiClient.kt imports all
    // of them directly, so leaving any one out is a compile error in generated code rather than a
    // missing feature. Retrofit's own kotlinx converter is used rather than Jake Wharton's, so the
    // converter and Retrofit are versioned together.
    implementation("com.squareup.retrofit2:converter-kotlinx-serialization:2.11.0")
    implementation("com.squareup.retrofit2:converter-scalars:2.11.0")
    implementation("com.squareup.okhttp3:logging-interceptor:4.12.0")

    // Tokens on disk, encrypted with a Keystore-held master key. A refresh token is a durable
    // credential -- it mints new access tokens -- so plain SharedPreferences, which is a readable
    // file on a rooted device and can end up in a backup, is not an acceptable place for one.
    implementation("androidx.security:security-crypto:1.0.0")

    // Crash reporting, off unless a DSN is configured for the build type. Nothing is sent and no
    // account is needed to build -- see observability/Crashes.kt.
    implementation("io.sentry:sentry-android:8.9.0")

    implementation(platform("androidx.compose:compose-bom:2024.10.00"))
    implementation("androidx.core:core-ktx:1.13.1")

    // ── the profile flow owns asynchronous work, so it gets a ViewModel ─────────
    //
    // CLAUDE.md said when: "Introduce one the moment a screen loads, uploads or retries; then it
    // exposes StateFlow and the screen collects it lifecycle-aware with collectAsStateWithLifecycle(),
    // never bare collectAsState()." SHOWUP-153 is that moment -- it sends a code, waits, and
    // retries -- and these two are what that sentence requires.
    //
    // runtime-compose is the one that matters for correctness: collectAsStateWithLifecycle lives
    // there, and bare collectAsState keeps collecting while the app is backgrounded.
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    // Navigation Compose, adopted at the Date search epic (SHOWUP-187) as CLAUDE.md prescribes: the
    // shell first, the existing flow one destination (AppRoute.kt). 2.8 for type-safe routes over
    // kotlinx.serialization, which the build already has; it matches lifecycle 2.8.7 and BOM 2024.10.
    implementation("androidx.navigation:navigation-compose:2.8.3")

    // ── other people's photos (Date search, SHOWUP-184) ─────────────────────────
    //
    // The first screen that shows photos from a URL: everything before drew the user's own picks
    // from local URIs. Coil 2.7 rather than 3: it fetches over OkHttp 4.12, the version the API
    // client already ships, so nothing here pulls a second HTTP stack or upgrades Compose (it is
    // built against 1.6, under the 2024.10 BOM). It brings its own R8 rules.
    implementation("io.coil-kt:coil-compose:2.7.0")

    // Google's libphonenumber — Apache 2.0, free, offline. It carries the real numbering rules for
    // every country, which is what makes a full country list possible: hand-writing length and
    // mobile-prefix rules for 250 countries would mean guessing, and a wrong guess rejects a real
    // person's real number.
    implementation("com.googlecode.libphonenumber:libphonenumber:8.13.52")
    implementation("androidx.activity:activity-compose:1.9.2")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-graphics")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")

    // ── capture, for the media step (SHOWUP-161) ────────────────────────────────
    //
    // CameraX rather than Camera2 or an intent to the camera app. The ticket rules the intent out
    // in as many words -- "capture runs through our OWN session... UIImagePickerController / an
    // intent to the OS camera app is NOT an acceptable substitute" -- because handing off loses the
    // prompt under the lens, the 10-second cap and the review screen, which are three of the four
    // things this screen is for. Camera2 would do the same job with an order of magnitude more code
    // and its own device-quirk list.
    //
    // `camera-view` carries LifecycleCameraController, which binds preview and video capture to a
    // lifecycle in one object; `camera-video` is the Recorder. Both are needed and neither is
    // transitive from the other.
    implementation("androidx.camera:camera-core:1.4.0")
    implementation("androidx.camera:camera-camera2:1.4.0")
    implementation("androidx.camera:camera-lifecycle:1.4.0")
    implementation("androidx.camera:camera-video:1.4.0")
    implementation("androidx.camera:camera-view:1.4.0")

    // ── the I'm here code (SHOWUP-211, R13) ─────────────────────────────────────
    //
    // zxing-core for BOTH drawing the viewer's code and reading the other person's. Pure Java with no Android or
    // Play services dependency: decoding runs on the CameraX ImageAnalysis frames the camera above already gives, so
    // the whole read path is unit-tested on the JVM with synthetic frames. ML Kit's scanner was the alternative; it
    // brings Play services and a model download, and could not be tested without a device. Apache 2.0, free.
    implementation("com.google.zxing:core:3.5.3")

    // Audio playback on the review screen and the filled voice card. Media3 rather than the
    // platform MediaPlayer: MediaPlayer's state machine throws on a call in the wrong state and
    // gives no way to ask which state it is in, which is exactly the shape of bug that a
    // play-pause-replay control on a screen the user can leave at any moment produces.
    implementation("androidx.media3:media3-exoplayer:1.4.1")
    implementation("androidx.media3:media3-ui:1.4.1")

    // The phone rules are pure JVM logic, so they are tested off-device.
    testImplementation("junit:junit:4.13.2")

    // Serves canned HTTP responses in-process, so the client and the auth interceptor can be tested
    // without a backend, a network or an emulator.
    testImplementation("com.squareup.okhttp3:mockwebserver:4.12.0")
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.8.1")

    // Layout verification without a device. Robolectric runs the real Compose runtime on the JVM,
    // so every screen can be measured at every phone size in seconds -- which an emulator on one
    // machine cannot do, and which @Preview cannot assert on.
    testImplementation("org.robolectric:robolectric:4.14.1")
    testImplementation("androidx.compose.ui:ui-test-junit4")
    debugImplementation("androidx.compose.ui:ui-test-manifest")

    // Needed for the @Preview panel to render inside Android Studio
    implementation("androidx.compose.ui:ui-tooling-preview")
    debugImplementation("androidx.compose.ui:ui-tooling")
}
