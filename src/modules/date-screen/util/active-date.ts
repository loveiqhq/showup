import { ChangePendingDto, ChangeStateDto } from '../../dates/dto/change.dto';
import { cancelLinkGoneCause } from '../../dates/util/cancel-link';
import { changeAllowedOf } from '../../dates/util/change-rules';
import { CancelEntry } from '../../dates/util/date-cancel';
import { EndCase, reviewPendingFor } from '../../dates/util/date-close';
import { EndReason, partnerScreenFor } from '../../dates/util/date-end';
import type { ImHereBlock, ImHereMethod } from '../../dates/util/im-here';
import { DateStatus } from '../../dates/util/date-lifecycle';
import { chatOpensAt, ChatReason } from '../../dates/util/pre-date-chat';
import { SearchProfileDto } from '../../search/dto/search.dto';
import { roundedDistanceKm } from '../../search/util/search';
import {
  ActiveDateDto,
  DateCallOffDto,
  DateMatchDto,
  DateUnreadDto,
  EndedOutcomeDto,
} from '../dto/active-date.dto';
import type { MatchAgainAnswer } from '../../dates/util/call-off';

/** One chat message, as far as "is it unread" needs it. */
export interface DateMessageRow {
  senderId: string;
  reason: ChatReason | string | null;
  body: string | null;
  createdAt: Date;
}

/** Everything the Date screen's payload is built from, already loaded. */
export interface ActiveDateSource {
  dateId: string;
  /** The latest agreed meet time (today: the date row's own). */
  scheduledAt: Date;
  venue: { name: string; address: string | null } | null;
  /** The match, built by Search's own builder, so hidden fields are already absent. */
  partner: SearchProfileDto;
  /** Between the two people's latest located Check-Ins; null when either has none. */
  distanceMeters: number | null;
  viewer: { motivation: string | null; vibes: string[]; interests: string[] };
  unread: DateUnreadDto | null;
  /** The viewer has tapped "Open the chat" on this date's tutorial (Date 02). */
  chatTutorialSeen: boolean;
  /** Date 03: the viewer's I'm here block, built by `ImHereService.blockFor` (R5). */
  imHere: ImHereBlock;
  /**
   * The date's `coordinate_unlocked_at`: set by the unlock job at meet − 1:30 (or by an old arrival
   * check-in before 8 Dec 2026). An I'm here never opens the chat early (Date 03, R4).
   */
  coordinateUnlockedAt: Date | null;
  meetDay: 'today' | 'tomorrow';
  /** Date 06 / 07: the end and cancel routes are on (`DATE_ENDS_ENABLED`). */
  endsEnabled: boolean;
  /** Date 05: the change state and the hoisted request, built by `ChangeSuggestionsService`. */
  change?: ChangeStateDto;
  changeRequest?: ChangePendingDto | null;
  /** The other person's show-up record (R10), from `ShowUpRecordService`. */
  partnerShowUp: { confirmed: number; counted: number };
  /** The viewer sent a `time` suggestion on this date, in any status (R7). */
  suggestedTime: boolean;
  /** The viewer sent an "I can't make it today" message on this date (R7). */
  cantMakeIt: boolean;
  /** Date 11: the request as the viewer reads it (`callOffViewOf`), and whether they may ask now. */
  callOff?: DateCallOffDto | null;
  canCallOff?: boolean;
  now: Date;
}

/** A date as far as "has this person still to see that it ended in the chat" needs it. */
export interface EndedRow {
  id: string;
  status: DateStatus;
  userAId: string;
  userBId: string;
  endedById: string | null;
  /** The latest agreed meet time: every outcome carries it as `meetAt`. */
  scheduledAt: Date;
  /** Date 06: set when `status` is `ended`. */
  endReason?: EndReason | null;
  /**
   * Date 07: who cancelled, where from (null on a quiet dev end and on a cancel from before Date 07,
   * which are never reported), the canceller's message and whether the other person had an I'm here.
   */
  cancelledById?: string | null;
  cancelEntry?: CancelEntry | null;
  cancelMessage?: string | null;
  partnerCheckedIn?: boolean | null;
  /** Date 08: the viewer's own I'm here method (null when none), read with the row. */
  viewerImHereMethod?: ImHereMethod | null;
  /** Date 06: the end inserted the match's I'm here. */
  endConfirmedPartner?: boolean | null;
  /** Date 06: the two met for a fact when the date ended. */
  endMetConfirmed?: boolean | null;
  /** Date 09 / 12: each person's case, set when the server closed the date. */
  aEndCase?: EndCase | null;
  bEndCase?: EndCase | null;
  aEndSeenAt: Date | null;
  bEndSeenAt: Date | null;
  /** Date 11: the request of a `called_off` date, with both I'm heres at the Agree and the Match again answers. */
  callOff?: {
    requesterId: string;
    requesterCheckedIn: boolean | null;
    partnerCheckedIn: boolean | null;
    requesterMatchAgain: MatchAgainAnswer | null;
    partnerMatchAgain: MatchAgainAnswer | null;
  } | null;
}

/**
 * The outcome `viewerId` is still to see, or null once they have seen it or when the date did not end
 * (R3). One shape for every reason: `chat` (Date 02, old rows only: G for the one who ended it, H for the match), `called_off` (Date 11: J or K for both), and
 * `met` / `partner_no_show` / `uncomfortable` (Date 06), and `cancelled` (Date 07: the canceller sees
 * `endedByYou`, the match sees H). The match of a Date 06 end also gets the Date 08
 * screen, from both people's facts at the end. `partnerName` is the other person's first name.
 */
export function endedOutcomeOf(
  row: EndedRow,
  viewerId: string,
  partnerName: string,
): EndedOutcomeDto | null {
  if (row.status === DateStatus.Cancelled) {
    // Only a Date 07 cancel (it stores its entry) is reported; older cancels were never shown.
    if (row.cancelEntry == null || !row.cancelledById) return null;
    const cancelSeen =
      row.userAId === viewerId ? row.aEndSeenAt : row.bEndSeenAt;
    if (cancelSeen) return null;
    const endedByYou = row.cancelledById === viewerId;
    const out: EndedOutcomeDto = {
      dateId: row.id,
      name: partnerName,
      endedByYou,
      reason: 'cancelled',
      meetAt: row.scheduledAt.toISOString(),
      cancelEntry: row.cancelEntry,
    };
    // The message is the canceller's, for the person cancelled on only: the canceller never gets it
    // back. `partnerCheckedIn` is the other person's I'm here from the canceller's side, so for the
    // person cancelled on it is their own: it picks H over G.
    if (!endedByYou) {
      if (row.cancelMessage) out.cancelMessage = row.cancelMessage;
      out.youWereHere = row.partnerCheckedIn === true;
    }
    return out;
  }
  if (row.status === DateStatus.CalledOff) {
    // Date 11: both people land on J (K for whoever had an I'm here at the Agree). Nobody ended it.
    const call = row.callOff;
    if (!call) return null;
    const viewerSeen =
      row.userAId === viewerId ? row.aEndSeenAt : row.bEndSeenAt;
    if (viewerSeen) return null;
    const requester = call.requesterId === viewerId;
    const own = requester ? call.requesterMatchAgain : call.partnerMatchAgain;
    return {
      dateId: row.id,
      name: partnerName,
      endedByYou: false,
      reason: 'called_off',
      meetAt: row.scheduledAt.toISOString(),
      youWereHere:
        (requester ? call.requesterCheckedIn : call.partnerCheckedIn) === true,
      ...(own ? { matchAgain: own } : {}),
    };
  }
  if (
    row.status !== DateStatus.EndedInChat &&
    row.status !== DateStatus.Ended &&
    row.status !== DateStatus.TimedOut
  ) {
    return null;
  }
  if (
    (row.status === DateStatus.Ended || row.status === DateStatus.TimedOut) &&
    !row.endReason
  ) {
    return null;
  }
  const seen = row.userAId === viewerId ? row.aEndSeenAt : row.bEndSeenAt;
  if (seen) return null;
  const endedByYou = row.endedById === viewerId;
  // Date 12 is the remaining person's screen; the account that is gone gets none.
  if (row.endReason === EndReason.AccountGone && endedByYou) return null;
  const out: EndedOutcomeDto = {
    dateId: row.id,
    name: partnerName,
    endedByYou,
    reason: row.status === DateStatus.EndedInChat ? 'chat' : row.endReason!,
    meetAt: row.scheduledAt.toISOString(),
  };
  // Date 06: only the match of an end gets Date 08. Date 09: nobody ended it, so both get it, each with
  // their own case. Date 12: the person left on the date.
  if (
    (row.status === DateStatus.Ended && !endedByYou) ||
    row.status === DateStatus.TimedOut
  ) {
    out.partnerScreen = partnerScreenFor({
      reason: row.endReason!,
      viewerCheckedIn: row.partnerCheckedIn,
      viewerMethod: row.viewerImHereMethod,
      confirmedByThisEnd: row.endConfirmedPartner,
    });
    out.metConfirmed = row.endMetConfirmed === true;
    const endCase = row.userAId === viewerId ? row.aEndCase : row.bEndCase;
    if (endCase) {
      out.endCase = endCase;
      out.reviewPending = reviewPendingFor(endCase);
    }
  }
  return out;
}

/**
 * ONLY WHAT MATCHES IS SHOWN (07a rule 7), so the server sends the overlap rather than both lists:
 * the app never has to know the vibes or interests the two do not share. The match's order, as
 * Search's shared rows use.
 */
export function sharedInOrder(
  theirs: readonly string[],
  mine: readonly string[],
): string[] {
  const own = new Set(mine);
  return theirs.filter((x) => own.has(x));
}

/** The other person's messages after the viewer last read the thread; null when there are none. */
export function unreadOf(
  messages: readonly DateMessageRow[],
  viewerId: string,
  readAt: Date | null,
): DateUnreadDto | null {
  const after = readAt?.getTime() ?? Number.NEGATIVE_INFINITY;
  const unread = messages
    .filter((m) => m.senderId !== viewerId && m.createdAt.getTime() > after)
    .sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime());
  const newest = unread.at(-1);
  if (!newest) return null;
  return {
    count: unread.length,
    reason: (newest.reason as ChatReason | null) ?? null,
    body: newest.body,
    sentAt: newest.createdAt.toISOString(),
  };
}

/** The `GET /me/date` payload. Pure, so every rule above is tested without a database. */
export function toActiveDate(src: ActiveDateSource): ActiveDateDto {
  const unlockAt = chatOpensAt(src.scheduledAt);
  const p = src.partner;
  const match: DateMatchDto = {
    userId: p.userId,
    name: p.name,
    attendedCount: p.attendedCount,
    showUp: src.partnerShowUp,
  };
  if (p.age != null) match.age = p.age;
  if (p.district) match.district = p.district;
  if (src.distanceMeters != null)
    match.distanceKm = roundedDistanceKm(src.distanceMeters);
  const photo = p.photos[0]?.url;
  if (photo) match.photoUrl = photo;

  const anyHere = src.imHere.state !== 'none' || src.imHere.partnerHere;
  const goneCause = cancelLinkGoneCause({
    suggestedTime: src.suggestedTime,
    cantMakeIt: src.cantMakeIt,
  });

  return {
    id: src.dateId,
    meetAt: src.scheduledAt.toISOString(),
    meetDay: src.meetDay,
    unlockAt: unlockAt.toISOString(),
    coordinateOpen:
      src.now.getTime() >= unlockAt.getTime() ||
      src.coordinateUnlockedAt != null,
    place: src.venue
      ? src.venue.address
        ? { name: src.venue.name, address: src.venue.address }
        : { name: src.venue.name }
      : null,
    match,
    motivations: { you: src.viewer.motivation, them: p.motivation ?? null },
    sharedVibes: sharedInOrder(p.vibes ?? [], src.viewer.vibes),
    sharedInterests: sharedInOrder(p.interests ?? [], src.viewer.interests),
    unread: src.unread,
    chatTutorialSeen: src.chatTutorialSeen,
    imHere: {
      state: src.imHere.state,
      met: src.imHere.met,
      window: src.imHere.window,
      opensAt: src.imHere.opensAt,
      closesAt: src.imHere.closesAt,
      partnerHere: src.imHere.partnerHere,
      partnerHereAt: src.imHere.partnerHereAt,
      iceBreakerId: src.imHere.iceBreakerId,
    },
    endsEnabled: src.endsEnabled,
    changeAllowed: changeAllowedOf(
      src.change,
      anyHere,
      src.scheduledAt,
      src.now,
    ),
    cancelLinkGone: goneCause !== null,
    cancelLinkGoneCause: goneCause,
    canCallOff: src.canCallOff === true,
    ...(src.callOff !== undefined ? { callOff: src.callOff } : {}),
    ...(src.change ? { change: src.change } : {}),
    ...(src.changeRequest !== undefined
      ? { changeRequest: src.changeRequest }
      : {}),
  };
}
