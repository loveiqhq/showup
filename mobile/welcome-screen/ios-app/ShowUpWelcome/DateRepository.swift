// DateRepository.swift
// ShowUp · what the Date screen asks the backend (SHOWUP-193)
//
// Every call goes through the GENERATED client. Nothing here describes a URL or a request body.
// Android's `DateRepository.kt`, the same calls and the same reading.

import Foundation
import ShowUpAPI

/// The Date screen's calls, behind a protocol so the model is tested with no network.
protocol DateStoring: Sendable {
    /// The viewer's active date, read in `zone` (for `today` / `tomorrow`).
    func active(zone: String) async -> Result<DateRead, CallFailure>
    /// "See {name}'s full profile": the match, built by the server as Search builds a profile.
    func partnerProfile(zone: String) async -> Result<SearchProfile, CallFailure>
    /// Debug only: a date with the test match Leonie in `minutes`.
    func createTestDate(minutes: Int) async -> Bool
    /// Debug only: a message from Leonie (the chat must be open: 90 minutes or less to go). A nil `reason`
    /// sends it with no chip, as a message typed without one.
    func messageFromMatch(reason: ChatReason?, body: String) async -> Bool
    /// Debug only: ends the viewer's date, the escape from a screen whose exits are later tickets.
    func endTestDate() async -> Bool
    /// The viewer opened the chat from the other person's "{name} is here" card (Date 03 N): the chat-read stamp, the
    /// same one the chat's open sets. A stamp: a failed one is not reported, the chat's open stamps the same field. The
    /// card itself is cleared by this phone for the session (`DateModel.arrivalSeen`), not by the server.
    func markArrivalSeen(dateId: String) async
    /// Debug only: the test match taps I'm here at the meeting point through the real tap (SHOWUP-211, `POST
    /// /dev/date/im-here`): window, 50 m, event and push are production's, so it is refused outside meet − 10 … + 30.
    func partnerChecksIn() async -> Bool
    /// Debug only (Date 05): the test match suggests a later time or another place, so the request card shows.
    func matchSuggests(kind: ChangeKind) async -> Bool
    /// Debug only (Date 05): the test match agrees to the viewer's earliest-deadline pending suggestion.
    func matchAgrees() async -> Bool
    /// Debug only (Date 05): every pending suggestion is past its deadline and the expiry runs once.
    func expireSuggestions() async -> Bool
    /// Debug only (Date 07 H): the test match cancels the viewer's date from the red link; the viewer's next read is
    /// the cancelled outcome. Android's `partnerCancels`. A default that refuses, so only the real store and the demo
    /// carry it.
    func partnerCancels() async -> Bool
    /// Debug only (Date 06, whose match sees Date 08): the test match ends the viewer's date with `reason`. The server has her
    /// check in first for the two problem reasons. Android's `partnerEnds`.
    func partnerEnds(reason: EndReason) async -> Bool
    /// Debug only (Date 09, SHOWUP-218): the +2 h switch closes the viewer's test date now, through the server's own
    /// close (`POST /dev/date/time-out`). Android's `timesOut`. The default refuses, for the fakes that carry no dev calls.
    func timesOut() async -> Bool
    /// Debug only (Date 12, SHOWUP-219): the test match's account is blocked, which closes the date
    /// (`POST /dev/date/account-gone`). Android's `accountGone`.
    func accountGone() async -> Bool
    /// Debug only (Date 11, SHOWUP-215): the test match sends "I can't make it today" and asks to call the date off together
    /// (`POST /dev/date/partner-calls-off`), through the real paths: refused outside meet - 1:30 to meet. The viewer sees D / E.
    func partnerCallsOff() async -> Bool
    /// Debug only (Date 11): the test match answers the viewer's request (`POST /dev/date/partner-answers-call-off`).
    func partnerAnswersCallOff(_ answer: CallOffChoice) async -> Bool
    /// Debug only (Date 11): the viewer's open request expires now (`POST /dev/date/call-off/expire`): L for the requester.
    func expireCallOff() async -> Bool
}

extension DateStoring {
    func partnerCancels() async -> Bool { false }
    func partnerEnds(reason: EndReason) async -> Bool { false }
    func timesOut() async -> Bool { false }
    func accountGone() async -> Bool { false }
    func partnerCallsOff() async -> Bool { false }
    func partnerAnswersCallOff(_ answer: CallOffChoice) async -> Bool { false }
    func expireCallOff() async -> Bool { false }
}

struct DateRepository: DateStoring {
    let api: ShowUpAPI

    func active(zone: String) async -> Result<DateRead, CallFailure> {
        do {
            if case .ok(let ok) = try await api.client.getActiveDate(query: .init(tz: zone)) {
                let dto = try ok.body.json
                if let date = dto.date?.value1 { return .success(.active(ActiveDate(date, api: api))) }
                if let ended = dto.ended?.value1 {
                    return .success(.ended(EndedOutcome(ended, api: api)))
                }
                return .success(.none)
            }
            return .failure(.server)
        } catch {
            return .failure(Self.failure(error))
        }
    }

    func partnerProfile(zone: String) async -> Result<SearchProfile, CallFailure> {
        do {
            if case .ok(let ok) = try await api.client.getActiveDateProfile(query: .init(tz: zone)) {
                return .success(SearchProfile(try ok.body.json, api: api))
            }
            return .failure(.server)
        } catch {
            return .failure(Self.failure(error))
        }
    }

    func createTestDate(minutes: Int) async -> Bool {
        let body = Components.Schemas.CreateDevDateDto(minutesFromNow: minutes)
        guard case .noContent? = try? await api.client.createDevDate(body: .json(body)) else { return false }
        return true
    }

    func messageFromMatch(reason: ChatReason?, body: String) async -> Bool {
        // By wire value, not case name: a regenerated enum case must not change what is sent.
        var payload: Components.Schemas.DevDateMessageDto.reasonPayload?
        if let reason {
            guard let wire = Components.Schemas.ChatReason(rawValue: reason.rawValue) else { return false }
            payload = .init(value1: wire)
        }
        let dto = Components.Schemas.DevDateMessageDto(body: body, reason: payload)
        guard case .noContent? = try? await api.client.sendDevDateMessage(body: .json(dto)) else { return false }
        return true
    }

    func endTestDate() async -> Bool {
        guard case .noContent? = try? await api.client.endDevDate() else { return false }
        return true
    }

    func markArrivalSeen(dateId: String) async {
        _ = try? await api.client.markDateChatRead(path: .init(id: dateId))
    }

    func partnerChecksIn() async -> Bool {
        guard case .noContent? = try? await api.client.devPartnerImHere() else { return false }
        return true
    }

    func matchSuggests(kind: ChangeKind) async -> Bool {
        // By wire value, not case name: a regenerated enum case must not change what is sent.
        guard let wire = Components.Schemas.ChangeKind(rawValue: kind.rawValue) else { return false }
        let dto = Components.Schemas.DevDateChangeDto(kind: .init(value1: wire))
        guard case .noContent? = try? await api.client.createDevDateChange(body: .json(dto)) else { return false }
        return true
    }

    func matchAgrees() async -> Bool {
        guard case .noContent? = try? await api.client.agreeDevDateChange() else { return false }
        return true
    }

    func expireSuggestions() async -> Bool {
        guard case .noContent? = try? await api.client.expireDevDateChange() else { return false }
        return true
    }

    func partnerCancels() async -> Bool {
        guard case .noContent? = try? await api.client.cancelDevDateAsPartner() else { return false }
        return true
    }

    func partnerEnds(reason: EndReason) async -> Bool {
        // By wire value, not case name, as every dev call here.
        guard let wire = Components.Schemas.DateEndReason(rawValue: reason.rawValue) else { return false }
        let dto = Components.Schemas.DevDatePartnerEndsDto(reason: .init(value1: wire))
        guard case .noContent? = try? await api.client.endDevDateAsPartner(body: .json(dto)) else { return false }
        return true
    }

    func timesOut() async -> Bool {
        guard case .noContent? = try? await api.client.timeOutDevDate() else { return false }
        return true
    }

    func accountGone() async -> Bool {
        guard case .noContent? = try? await api.client.accountGoneDevDate() else { return false }
        return true
    }

    func partnerCallsOff() async -> Bool {
        guard case .noContent? = try? await api.client.callOffDevDateAsPartner() else { return false }
        return true
    }

    func partnerAnswersCallOff(_ answer: CallOffChoice) async -> Bool {
        // By wire value, not case name, as every dev call here.
        guard let wire = Components.Schemas.CallOffAnswer(rawValue: answer.rawValue) else { return false }
        let dto = Components.Schemas.DevCallOffAnswerDto(answer: .init(value1: wire))
        guard case .noContent? = try? await api.client.answerDevDateCallOffAsPartner(body: .json(dto)) else { return false }
        return true
    }

    func expireCallOff() async -> Bool {
        guard case .noContent? = try? await api.client.expireDevDateCallOff() else { return false }
        return true
    }

    /// No response is `network`; a response that could not be read is the server's.
    private static func failure(_ error: any Error) -> CallFailure {
        ShowUpAPI.isNoResponse(error) ? .network : .server
    }
}

extension ActiveDate {
    /// The payload, read into the app's own types. The photo path becomes a loadable URL here.
    init(_ dto: Components.Schemas.ActiveDateDto, api: ShowUpAPI) {
        let place = dto.place?.value1
        let match = dto.match
        let unread = dto.unread?.value1
        let here = ImHere(dto.imHere.value1)
        self.init(
            id: dto.id,
            meetAt: dto.meetAt,
            meetDay: dto.meetDay.rawValue,
            unlockAt: dto.unlockAt,
            coordinateOpen: dto.coordinateOpen,
            place: place.map { DatePlace(name: $0.name, address: $0.address) },
            match: DateMatch(
                userId: match.userId,
                name: match.name,
                age: match.age,
                district: match.district,
                distanceKm: match.distanceKm,
                photoUrl: match.photoUrl.flatMap { api.absoluteURL($0) },
                showUp: ShowUpRecord(confirmed: match.showUp.value1.confirmed, counted: match.showUp.value1.counted)),
            motivationYou: dto.motivations.you,
            motivationThem: dto.motivations.them,
            sharedVibes: dto.sharedVibes,
            sharedInterests: dto.sharedInterests,
            unread: unread.map {
                DateUnread(count: $0.count, reason: ChatReason.fromWire($0.reason?.value1.rawValue), body: $0.body,
                           sentAt: $0.sentAt)
            },
            chatTutorialSeen: dto.chatTutorialSeen,
            change: dto.change.map { DateChange($0.value1) },
            changeRequest: dto.changeRequest.flatMap { ChangeSuggestion($0.value1) },
            endsEnabled: dto.endsEnabled,
            imHereBlock: here,
            changeAllowed: dto.changeAllowed,
            // By wire value, not case name: a regenerated enum case must not change what is read.
            cancelLinkGone: CancelLinkGone.resolve(gone: dto.cancelLinkGone, cause: dto.cancelLinkGoneCause?.value1.rawValue),
            callOff: dto.callOff.map { CallOff($0.value1) },
            // Absent from a server before SHOWUP-215: false.
            canCallOff: dto.canCallOff ?? false)
    }
}

extension CallOff {
    /// The request, read into the app's own types. A status this build cannot name is `open`: the request still waits.
    init(_ dto: Components.Schemas.DateCallOffDto) {
        self.init(sentAt: dto.sentAt, deadline: dto.deadline, requestedByYou: dto.requestedByYou,
                  status: CallOffStatus.fromWire(dto.status.value1.rawValue) ?? .open, answeredAt: dto.answeredAt)
    }
}
