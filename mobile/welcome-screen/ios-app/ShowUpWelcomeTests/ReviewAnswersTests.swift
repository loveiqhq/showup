// ReviewAnswersTests.swift
// ShowUp · `reviewComplete`, the reset rules and the payload builder (SHOWUP-203). Android's `ReviewAnswersTest.kt`, case for
// case.
//
// The oracle below is `complete` from `screen-rating-reference.jsx` transcribed with the reference's own strings
// ('On time' | 'Late' | 'No' | null), and the table pins the same rules by hand with the reference line each comes from.

import XCTest
@testable import ShowUpWelcome

final class ReviewAnswersTests: XCTestCase {

    private let both = ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .onTime)

    /// Both on time, everything shown answered with Yes and a vibe.
    private var full: ReviewAnswers { both.withMetPlace(.yes).withMetTime(.yes).withVibe(0) }

    // MARK: complete(): by hand, reference lines named

    private struct Row {
        let why: String
        let answers: ReviewAnswers
        let expected: Bool
    }

    private var table: [Row] {
        var badTime = full.withMetTime(.no)
        badTime.timeText = "7pm"
        return [
            Row(why: "nothing answered: `!has(youTime) || !has(sheTime)` -> false", answers: ReviewAnswers(), expected: false),
            Row(why: "only Q1: the same line", answers: ReviewAnswers(selfAttendance: .onTime), expected: false),
            Row(why: "only Q2: the same line", answers: ReviewAnswers(partnerAttendance: .onTime), expected: false),
            Row(why: "both on time, nothing else: `has(metPlace)` fails", answers: both, expected: false),
            Row(why: "place, time, vibe all answered Yes: complete", answers: full, expected: true),
            Row(why: "charms never block: the same with charms picked", answers: full.withCharmToggled("spark"), expected: true),
            Row(why: "vibe missing: `vibe != null` fails", answers: both.withMetPlace(.yes).withMetTime(.yes), expected: false),
            Row(why: "time missing", answers: both.withMetPlace(.yes).withVibe(1), expected: false),
            Row(why: "place missing", answers: both.withMetTime(.yes).withVibe(2), expected: false),
            Row(why: "place No, blank text: `placeName.trim() !== ''` fails", answers: full.withMetPlace(.no), expected: false),
            Row(why: "place No, spaces only: trim", answers: full.withMetPlace(.no).withPlaceText("   "), expected: false),
            Row(why: "place No with text: complete", answers: full.withMetPlace(.no).withPlaceText("Cafe"), expected: true),
            Row(why: "time No, no time: `has(actualTime)` fails", answers: full.withMetTime(.no), expected: false),
            Row(why: "time No with a time: complete", answers: full.withMetTime(.no).withTimeText("19:35"), expected: true),
            Row(why: "Late asks place, time and vibe like On time",
                answers: ReviewAnswers(selfAttendance: .late, partnerAttendance: .late), expected: false),
            Row(why: "Late with all answers is complete (follow-ups under Late are Review 02)",
                answers: full.withSelfAttendance(.late), expected: true),
            Row(why: "`if (selfNo) return true` with no other answer",
                answers: ReviewAnswers(selfAttendance: .no, partnerAttendance: .onTime), expected: true),
            Row(why: "selfNo with partner Late",
                answers: ReviewAnswers(selfAttendance: .no, partnerAttendance: .late), expected: true),
            Row(why: "both No: selfNo wins", answers: ReviewAnswers(selfAttendance: .no, partnerAttendance: .no), expected: true),
            Row(why: "partner No (Review 02's waiting branch): attendance only here",
                answers: ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .no), expected: true),
            Row(why: "a time that is not HH:mm is no answer (the server would refuse it)", answers: badTime, expected: false),
        ]
    }

    func testTheHandTable() {
        for row in table { XCTAssertEqual(reviewComplete(row.answers), row.expected, row.why) }
    }

    /// The reference's `complete`, line for line, on the strings the reference uses.
    private func oracle(you: String?, she: String?, metPlace: String?, placeName: String, metTime: String?,
                        actualTime: String, vibe: Int?) -> Bool {
        func has(_ v: String?) -> Bool { v != nil && v != "" }
        if !has(you) || !has(she) { return false }
        if you == "No" { return true }
        if she == "No" { return true } // Review 02's branch: nothing more is asked here
        return has(metPlace) && (metPlace != "No" || !placeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            && has(metTime) && (metTime != "No" || has(actualTime)) && vibe != nil
    }

    func testEveryCombinationOfAttendancePlaceTimeVibeAndCharmsMatchesTheReference() {
        let att: [Attendance?] = [nil, .onTime, .late, .no]
        let yn: [YesNo?] = [nil, .yes, .no]
        let places = ["", "   ", "Cafe"]
        let times = ["", "19:35"]
        let vibes: [Int?] = [nil, 0, 1, 2]
        let charms: [Set<String>] = [[], ["spark"]]
        func sAtt(_ a: Attendance?) -> String? {
            switch a {
            case nil: return nil
            case .onTime?: return "On time"
            case .late?: return "Late"
            case .no?: return "No"
            }
        }
        func sYn(_ y: YesNo?) -> String? { y?.label }
        var n = 0
        for a in att { for p in att { for mp in yn { for pt in places { for mt in yn { for tt in times {
            for v in vibes { for c in charms {
                // Built by the memberwise init, not the `with` functions: the rule must hold for ANY state, hidden answers included.
                let answers = ReviewAnswers(selfAttendance: a, partnerAttendance: p, metPlace: mp, placeText: pt,
                                            metTime: mt, timeText: tt, vibe: v, charms: c)
                XCTAssertEqual(reviewComplete(answers),
                               oracle(you: sAtt(a), she: sAtt(p), metPlace: sYn(mp), placeName: pt, metTime: sYn(mt), actualTime: tt, vibe: v),
                               "\(answers)")
                n += 1
            } }
        } } } } } }
        XCTAssertEqual(n, 4 * 4 * 3 * 3 * 3 * 2 * 4 * 2)
        XCTAssertEqual(n, 6912)
    }

    // MARK: which blocks are shown

    func testPlaceTimeAndVibeAreShownOnlyWhenNeitherPersonAnsweredNo() {
        for a in Attendance.allCases {
            for p in Attendance.allCases {
                let shown = a != .no && p != .no
                XCTAssertEqual(ReviewAnswers(selfAttendance: a, partnerAttendance: p).showRest, shown, "\(a)/\(p)")
            }
        }
        XCTAssertTrue(ReviewAnswers().showRest)
    }

    func testCharmsShowAfterVibeRow1Or2Only() {
        func with(_ vibe: Int?) -> ReviewAnswers {
            var a = full
            a.vibe = vibe
            return a
        }
        XCTAssertFalse(with(nil).showCharms)
        XCTAssertTrue(with(0).showCharms)
        XCTAssertTrue(with(1).showCharms)
        XCTAssertFalse(with(2).showCharms)
    }

    func testTheFollowUpsOpenUnderANoOnly() {
        XCTAssertFalse(full.showPlaceFollowUp)
        XCTAssertTrue(full.withMetPlace(.no).showPlaceFollowUp)
        XCTAssertTrue(full.withMetTime(.no).showTimeFollowUp)
        XCTAssertFalse(full.showTimeFollowUp)
    }

    // MARK: reset rules

    func testPlaceYesClearsTheTypedPlaceAndTimeYesClearsTheTypedTime() {
        let a = full.withMetPlace(.no).withPlaceText("Cafe").withMetTime(.no).withTimeText("19:35")
        let b = a.withMetPlace(.yes)
        XCTAssertEqual(b.placeText, "")
        XCTAssertEqual(b.timeText, "19:35")
        let c = b.withMetTime(.yes)
        XCTAssertEqual(c.timeText, "")
    }

    func testTypingAFollowUpThatIsNotOpenStoresNothing() {
        XCTAssertEqual(full.withPlaceText("x").placeText, "")
        XCTAssertEqual(full.withTimeText("19:35").timeText, "")
    }

    func testThePlaceTextIsCappedAtTheServersLimit() {
        let a = full.withMetPlace(.no).withPlaceText(String(repeating: "a", count: maxPlaceText + 50))
        XCTAssertEqual(a.placeText.utf16.count, maxPlaceText)
    }

    func testAnEmojiPairStraddlingIndex200CutsTo199CodeUnits() {
        // 199 letters, then U+1F600 as its two UTF-16 units (indexes 199 and 200), then a tail.
        let typed = String(repeating: "a", count: 199) + "\u{1F600}" + "tail"
        XCTAssertEqual(typed.utf16[typed.utf16.index(typed.utf16.startIndex, offsetBy: 199)], 0xD83D, "the pair starts at 199")
        let cut = typed.cutAtCodePoint(maxPlaceText)
        XCTAssertEqual(cut.utf16.count, 199)
        XCTAssertEqual(cut, String(repeating: "a", count: 199))
        let viaAnswers = full.withMetPlace(.no).withPlaceText(typed).placeText
        XCTAssertEqual(viaAnswers.utf16.count, 199)
        XCTAssertFalse(UTF16.isLeadSurrogate(viaAnswers.utf16.last ?? 0))
    }

    func testExactly200CodeUnitsIsKeptWholeAPairThatFitsIncluded() {
        let plain = String(repeating: "a", count: 200)
        XCTAssertEqual(plain.cutAtCodePoint(maxPlaceText), plain)
        let withPair = String(repeating: "a", count: 198) + "\u{1F600}" // 200 units, the pair ends exactly at the limit
        XCTAssertEqual(withPair.utf16.count, 200)
        XCTAssertEqual(withPair.cutAtCodePoint(maxPlaceText), withPair)
    }

    func testALoneHighSurrogateAtIndex199IsDropped() {
        // A Swift String cannot hold a lone surrogate, so the rule is proved on the units themselves.
        var units = [UInt16](repeating: 0x61, count: 199)
        units.append(0xD83D)
        units += [UInt16](repeating: 0x62, count: 10)
        XCTAssertEqual(cutUTF16(units, max: 200), [UInt16](repeating: 0x61, count: 199))
        XCTAssertEqual(cutUTF16([0x61, 0x62], max: 5), [0x61, 0x62])
    }

    func testAnOrdinary300CharacterStringCutsTo200() {
        let typed = String(repeating: "b", count: 300)
        XCTAssertEqual(typed.cutAtCodePoint(maxPlaceText), String(repeating: "b", count: 200))
        XCTAssertEqual(full.withMetPlace(.no).withPlaceText(typed).placeText.utf16.count, 200)
    }

    func testVibeRow3ClearsTheCharmsAndRows1And2KeepThem() {
        let picked = full.withCharmToggled("spark").withCharmToggled("kind")
        XCTAssertEqual(picked.charms, ["spark", "kind"])
        XCTAssertEqual(picked.withVibe(1).charms, ["spark", "kind"])
        XCTAssertEqual(picked.withVibe(2).charms, [])
        XCTAssertEqual(picked.withVibe(2).withVibe(0).charms, [])
    }

    func testACharmTogglesAndOnlyAfterRow1Or2AndOnlyASection51Id() {
        XCTAssertEqual(both.withCharmToggled("spark").charms, [])
        XCTAssertEqual(full.withVibe(2).withCharmToggled("spark").charms, [])
        XCTAssertEqual(full.withCharmToggled("not-a-charm").charms, [])
        let on = full.withCharmToggled("spark")
        XCTAssertEqual(on.charms, ["spark"])
        XCTAssertEqual(on.withCharmToggled("spark").charms, [])
    }

    func testANoOnEitherAttendanceQuestionDropsPlaceTimeVibeAndCharmsWithTheirAnswers() {
        let loaded = full.withMetPlace(.no).withPlaceText("Cafe").withMetTime(.no).withTimeText("19:35").withCharmToggled("spark")
        for a in [loaded.withSelfAttendance(.no), loaded.withPartnerAttendance(.no)] {
            XCTAssertNil(a.metPlace)
            XCTAssertNil(a.metTime)
            XCTAssertNil(a.vibe)
            XCTAssertEqual(a.placeText, "")
            XCTAssertEqual(a.timeText, "")
            XCTAssertEqual(a.charms, [])
        }
    }

    func testAnswersCannotBeGivenToAHiddenBlock() {
        let hidden = ReviewAnswers(selfAttendance: .no, partnerAttendance: .onTime)
        XCTAssertEqual(hidden.withMetPlace(.yes).withMetTime(.yes).withVibe(0), hidden)
    }

    func testChangingBackFromNoDoesNotBringTheOldAnswersBack() {
        let a = full.withSelfAttendance(.no).withSelfAttendance(.onTime)
        XCTAssertNil(a.metPlace)
        XCTAssertNil(a.vibe)
        XCTAssertFalse(reviewComplete(a))
    }

    func testAVibeRowOutside0To2IsNotARow() {
        XCTAssertEqual(full.withVibe(3), full)
        XCTAssertEqual(full.withVibe(-1), full)
    }

    // MARK: toSubmitBody

    /// Key order is not the contract; the keys and values are.
    private func assertBody(_ expected: String, _ a: ReviewAnswers, file: StaticString = #filePath, line: UInt = #line) {
        guard let body = toSubmitBody(a) else { return XCTFail("no body built", file: file, line: line) }
        let want = try? JSONSerialization.jsonObject(with: Data(expected.utf8)) as? NSDictionary
        let got = NSDictionary(dictionary: body.json)
        XCTAssertEqual(got, want, file: file, line: line)
    }

    private func json(_ a: ReviewAnswers) -> String {
        guard let body = toSubmitBody(a), let data = try? JSONSerialization.data(withJSONObject: body.json) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    func testFixtureSIMPLEFromTheServersE2E() {
        // test/review.e2e-spec.ts SIMPLE: on_time, on_time, metAtPlace true, metAtTime true, vibe not_my_vibe
        let a = both.withMetPlace(.yes).withMetTime(.yes).withVibe(2)
        assertBody(#"{"partnerAttendance":"on_time","selfAttendance":"on_time","metAtPlace":true,"metAtTime":true,"vibe":"not_my_vibe"}"#, a)
    }

    func testFixtureFULLFromTheServersE2E() {
        // test/review.e2e-spec.ts FULL: typed place and time, see_again, charms spark + kind (its duplicate spark is not built)
        let a = both.withMetPlace(.no).withPlaceText("  Cafe Mitte Hinterhof ").withMetTime(.no).withTimeText("19:35")
            .withVibe(0).withCharmToggled("kind").withCharmToggled("spark")
        assertBody(#"{"partnerAttendance":"on_time","selfAttendance":"on_time","metAtPlace":false,"metAtTime":false,"# +
                   #""metPlaceText":"Cafe Mitte Hinterhof","metTime":"19:35","vibe":"see_again","charmIds":["spark","kind"]}"#, a)
    }

    func testFixtureANoForYourselfFromTheServersE2EIsAttendanceOnly() {
        // test/review.e2e-spec.ts: { selfAttendance: 'no', partnerAttendance: 'on_time' }
        let a = full.withCharmToggled("spark").withSelfAttendance(.no)
        assertBody(#"{"partnerAttendance":"on_time","selfAttendance":"no"}"#, a)
    }

    func testAPartnerNoIsAttendanceOnlyToo() {
        assertBody(#"{"partnerAttendance":"no","selfAttendance":"late"}"#, ReviewAnswers(selfAttendance: .late, partnerAttendance: .no))
    }

    func testLateIsSentAsGivenAndTheShownQuestionsFollow() {
        let a = ReviewAnswers(selfAttendance: .late, partnerAttendance: .onTime).withMetPlace(.yes).withMetTime(.yes).withVibe(1)
        assertBody(#"{"partnerAttendance":"on_time","selfAttendance":"late","metAtPlace":true,"metAtTime":true,"vibe":"no_spark"}"#, a)
    }

    func testAHiddenAnswerIsNeverSentEvenIfAStateHeldOne() {
        // Built by the memberwise init on purpose: the builder must drop what the screen did not ask, whatever the state holds.
        let dirty = ReviewAnswers(selfAttendance: .onTime, partnerAttendance: .onTime, metPlace: .yes, placeText: "typed",
                                  metTime: .yes, timeText: "19:35", vibe: 2, charms: ["spark"])
        let body = json(dirty)
        for key in ["metPlaceText", "metTime\"", "charmIds"] { XCTAssertFalse(body.contains(key), "\(key) in \(body)") }
        XCTAssertFalse(body.contains("null"))
        XCTAssertFalse(body.contains("typed"))
    }

    func testNoBodyIsBuiltForAnIncompleteReview() {
        XCTAssertNil(toSubmitBody(both))
        XCTAssertNil(toSubmitBody(ReviewAnswers()))
    }

    func testAnEmptyCharmSetLeavesTheKeyOut() {
        XCTAssertFalse(json(full.withVibe(0)).contains("charmIds"))
    }

    func testTheBodyKeysAreCamelCaseOnTheWireNames() {
        let a = both.withMetPlace(.no).withPlaceText("x").withMetTime(.no).withTimeText("07:05").withVibe(0).withCharmToggled("spark")
        let keys = Set((toSubmitBody(a)?.json ?? [:]).keys)
        XCTAssertEqual(keys, ["partnerAttendance", "selfAttendance", "metAtPlace", "metAtTime", "metPlaceText", "metTime", "vibe", "charmIds"])
    }

    // MARK: the time

    func testTheHHmmShapeTheServerTakes() {
        for ok in ["00:00", "07:05", "19:35", "23:59"] { XCTAssertTrue(isHHmm(ok), ok) }
        for bad in ["", "7:05", "24:00", "19:60", "19-35", "7pm", "19:3", "19:355", "١٩:٣٥"] { XCTAssertFalse(isHHmm(bad), bad) }
    }

    func testThePickedTimeIsAlwaysZeroPaddedTwentyFourHour() {
        XCTAssertEqual(formatPickedTime(hour: 7, minute: 5), "07:05")
        XCTAssertEqual(formatPickedTime(hour: 0, minute: 0), "00:00")
        XCTAssertEqual(formatPickedTime(hour: 19, minute: 35), "19:35")
        XCTAssertEqual(formatPickedTime(hour: 23, minute: 59), "23:59")
        // And through the date the wheel holds, in a calendar whose own digits are not ASCII.
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ar_SA")
        let base = Date(timeIntervalSince1970: 1_796_000_000)
        let seven = pickerDate(for: "07:05", now: base, calendar: calendar)
        XCTAssertEqual(pickedTime(seven, calendar: calendar), "07:05")
        XCTAssertTrue(isHHmm(pickedTime(seven, calendar: calendar)))
        XCTAssertEqual(pickerDate(for: "", now: base, calendar: calendar), base)
        XCTAssertEqual(pickerDate(for: "junk", now: base, calendar: calendar), base)
    }
}
