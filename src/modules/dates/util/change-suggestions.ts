import { localParts } from '../../search/util/search';
import {
  ChangePendingDto,
  ChangeStateDto,
  ChangeSuggestionDto,
} from '../dto/change.dto';
import {
  ChangeKind,
  ChangeStatus,
} from '../entities/date-change-suggestion.entity';
import { changeDeadline, cutoffPassed, type PlaceType } from './change-rules';
import { chatOpensAt } from './pre-date-chat';

/** A suggestion row as far as the payload, the thread and the rules read it (no coordinates). */
export interface ChangeRow {
  id: string;
  senderId: string;
  kind: ChangeKind;
  valueTime: Date | null;
  placeId: string | null;
  placeName: string | null;
  placeType: PlaceType | null;
  placeAddress: string | null;
  wasTime: Date;
  wasPlaceName: string | null;
  status: ChangeStatus;
  deadline: Date;
  createdAt: Date;
  answeredAt: Date | null;
  replacedAt: Date | null;
  expiredAt: Date | null;
  expiredBindingTime: Date | null;
  expiredBindingPlaceName: string | null;
}

/** Why a suggestion is refused with 409 (R7); null when it may be made. */
export type SuggestRefusal = 'ended' | 'cutoff' | 'checked_in';

export function suggestRefusal(input: {
  status: string;
  bindingAt: Date;
  now: Date;
  /** Either person has a stored I'm here (Date 03, `date_im_here`). */
  anyConfirmed: boolean;
}): SuggestRefusal | null {
  if (input.status !== 'confirmed') return 'ended';
  if (cutoffPassed(input.bindingAt, input.now)) return 'cutoff';
  if (input.anyConfirmed) return 'checked_in';
  return null;
}

/**
 * Why `I agree` is refused with 409; null when the viewer may agree (R15, R22). `already_agreed` is
 * not a refusal: the receiver's own earlier agree whose answer was lost, answered with the stored
 * state and nothing fired again.
 */
export type AgreeRefusal =
  | 'sender'
  | 'not_pending'
  | 'expired'
  | 'already_agreed';

/**
 * Only the receiver of a PENDING suggestion agrees. A suggestion still pending past its deadline
 * (the expiry job runs once a minute) is already expired in effect, so it is refused rather than
 * agreed on a race. A stored I'm here does NOT refuse: an open suggestion stays answerable until
 * its own deadline in every case (the ticket), it only stops NEW suggestions.
 */
export function agreeRefusal(input: {
  status: ChangeStatus;
  senderId: string;
  viewerId: string;
  deadline: Date;
  now: Date;
}): AgreeRefusal | null {
  if (input.senderId === input.viewerId) return 'sender';
  if (input.status === ChangeStatus.Agreed) return 'already_agreed';
  if (input.status !== ChangeStatus.Pending) return 'not_pending';
  if (input.now.getTime() >= input.deadline.getTime()) return 'expired';
  return null;
}

/**
 * Why `Keep the original` is refused with 409 (SHOWUP-221); null when the viewer may keep. The same rules
 * as `I agree`, but a second keep is refused like any settled one: the phone re-reads and shows the kept card.
 */
export function keepRefusal(
  input: Parameters<typeof agreeRefusal>[0],
): 'sender' | 'not_pending' | 'expired' | null {
  const refusal = agreeRefusal(input);
  return refusal === 'already_agreed' ? 'not_pending' : refusal;
}

/**
 * When messaging opened, for a time suggestion made BEFORE that and still open at that moment (SHOWUP-221,
 * frame G): its card is the first item in the thread. Null for every other one.
 *
 * Read from the row alone, so it never moves: while a time suggestion is open its `wasTime` IS the binding
 * time. `unlockedAt` rules out a chat already open when the suggestion was made (an agreed later time keeps
 * an open chat open, and the new meet time's own − 1:30 is then still ahead).
 */
export function messagingOpenedAt(
  row: ChangeRow,
  unlockedAt: Date | null,
  now: Date,
): Date | null {
  if (row.kind !== ChangeKind.Time) return null;
  const opens = chatOpensAt(row.wasTime);
  const made = row.createdAt.getTime();
  if (made >= opens.getTime() || now.getTime() < opens.getTime()) return null;
  if (unlockedAt && unlockedAt.getTime() <= made) return null;
  const settled = row.answeredAt ?? row.replacedAt ?? row.expiredAt;
  return settled && settled.getTime() < opens.getTime() ? null : opens;
}

/** `change_suggested.replaces`: whose open same-kind suggestion this one replaced. */
export function replacesOf(
  replacedSenderId: string | null,
  senderId: string,
): 'none' | 'own' | 'theirs' {
  if (replacedSenderId === null) return 'none';
  return replacedSenderId === senderId ? 'own' : 'theirs';
}

/** Local `HH:mm` of an instant in a zone, as a push or a clock reads it. */
export function clockLabel(instant: Date, zone: string): string {
  const p = localParts(instant, zone);
  const two = (n: number): string => String(n).padStart(2, '0');
  return `${two(p.hour)}:${two(p.minute)}`;
}

export function toPendingDto(
  row: ChangeRow,
  viewerId: string,
): ChangePendingDto {
  const dto: ChangePendingDto = {
    id: row.id,
    kind: row.kind,
    byYou: row.senderId === viewerId,
    wasTime: row.wasTime.toISOString(),
    wasPlace: row.wasPlaceName ? { name: row.wasPlaceName } : null,
    deadline: row.deadline.toISOString(),
    createdAt: row.createdAt.toISOString(),
  };
  if (row.kind === ChangeKind.Time && row.valueTime) {
    dto.time = row.valueTime.toISOString();
  }
  if (row.kind === ChangeKind.Place && row.placeId && row.placeName) {
    dto.place = {
      placeId: row.placeId,
      name: row.placeName,
      type: row.placeType as PlaceType,
      address: row.placeAddress ?? '',
    };
  }
  return dto;
}

/** A suggestion with its history, for the chat thread (system lines are derived from it, R9). */
export function toSuggestionDto(
  row: ChangeRow,
  viewerId: string,
  openedAt: Date | null = null,
): ChangeSuggestionDto {
  const dto: ChangeSuggestionDto = {
    ...toPendingDto(row, viewerId),
    status: row.status,
  };
  if (openedAt) dto.messagingOpenedAt = openedAt.toISOString();
  if (row.answeredAt) dto.answeredAt = row.answeredAt.toISOString();
  if (row.expiredAt) dto.expiredAt = row.expiredAt.toISOString();
  if (row.expiredBindingTime) {
    dto.expiredBindingTime = row.expiredBindingTime.toISOString();
  }
  return dto;
}

/**
 * The match's pending suggestion (R8): what the hoisted request card shows. Only the MATCH's own, and a
 * time (at most one is ever open); null when there is none.
 */
export function pickChangeRequest(
  rows: readonly ChangeRow[],
  viewerId: string,
): ChangeRow | null {
  return (
    rows.find(
      (r) =>
        r.kind === ChangeKind.Time &&
        r.status === ChangeStatus.Pending &&
        r.senderId !== viewerId,
    ) ?? null
  );
}

/** The first time that was agreed: its `wasTime` is the original (R13). */
function firstAgreed(rows: readonly ChangeRow[]): ChangeRow | undefined {
  return rows
    .filter(
      (r) =>
        r.kind === ChangeKind.Time &&
        r.status === ChangeStatus.Agreed &&
        r.answeredAt,
    )
    .sort(
      (a, b) =>
        (a.answeredAt as Date).getTime() - (b.answeredAt as Date).getTime(),
    )[0];
}

/** `change` on the Date screen payload (R7, R13). */
export function changeStateOf(input: {
  rows: readonly ChangeRow[];
  viewerId: string;
  bindingAt: Date;
  slots: readonly Date[];
}): ChangeStateDto {
  const state: ChangeStateDto = {
    cutoffAt: changeDeadline(input.bindingAt).toISOString(),
    slots: input.slots.map((s) => s.toISOString()),
    pending: input.rows
      .filter(
        (r) => r.kind === ChangeKind.Time && r.status === ChangeStatus.Pending,
      )
      .map((r) => toPendingDto(r, input.viewerId)),
  };
  const time = firstAgreed(input.rows);
  if (time) state.timeWas = time.wasTime.toISOString();
  return state;
}
