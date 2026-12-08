# User blocking

Any signed-in user can block another account. It affects chat and pending bookings.

Migrations: `20261210000008_create_user_blocks.sql`, `20261210000009_reject_pending_bookings_on_block.sql`.

## Schema and access

`public.user_blocks`: `id`, `blocker_id`, `blocked_id`, `created_at`, `updated_at`. One row per direction.

| Who | Can |
|---|---|
| The blocker | Create, read and remove the block |
| The blocked account | Read it |
| Anyone else | Nothing |

Realtime sends the id of a removed row to every subscriber, so the primary key is a surrogate `id`, not the two account ids.

## Effect on chat

`can_send_message` refuses while either side has blocked the other, so no messages or images can be sent, `is_read_only` is `true` and (as in any read-only chat) sent messages cannot be deleted. History stays readable, and reporting still works. A chat can still be opened for a new booking, so the blocker can unblock from it.

## Effect on bookings

Creating a block sets every `PENDING` booking between the two to `REJECTED` (trigger `trg_user_blocks_reject_bookings`), whichever side blocked. "Between" means one is the customer and the other the company, or one of the guards when there is no company. A booking with several independent guards is rejected as a whole.

- RPC `get_pending_bookings_with(p_user_id)` lists them; the app shows them in the **Block** popup before the user confirms.
- The customer gets the usual "Booking rejected" notification. The provider gets none.
- Confirmed bookings are not touched, unblocking restores nothing, and new bookings between blocked accounts are still possible.

## Mobile app (`guardup/lib/features/blocking/`)

| Piece | Has |
|---|---|
| `UserBlockRepository` | `getBetween`, `isBlockedByMe`, `hasBlockedMe`, `isBlockedEitherWay`, `getBlockedUserIds`, `block`, `unblock`, `toggle`, change streams |
| `UserBlockCubit` | One other account: `open`, `load`, `block`, `unblock`, `toggle`; state has `isBlockedByMe`, `hasBlockedMe`, `isBlocked` |

The chat's three-dot menu has **Block** (asks for confirmation) or **Unblock**. A blocked chat shows who blocked whom in place of the input, updating live for both.

## Effect on customer listings

`supabase/migrations/20261210000011_hide_blocked_from_listings.sql`

While either side has blocked the other, the customer does not see the blocked
party in:

| Where | How |
|---|---|
| Companies and top companies, company picker | `CompanyFilters.excludeBlocked` → `is_blocked_for_me = false` |
| Solo and top guards, search, a company's guards, My Guards | `BodyguardFilters.excludeBlocked`, same field. A company's guard follows the company's block |
| Guard selection while booking (slot search) | inside `bodyguards_available_for_slots` |
| Home ad slider | inside `get_random_live_promotions` |

- `excludeBlocked` is set by the `customerDefault` and `myGuards` presets. A new
  customer listing should start from a preset.
- This is a listing filter, not row level security: bookings, chats and detail
  screens reached from them still load the other party.
- Saved records are kept, so an unblocked guard returns to My Guards.
- Blocking or unblocking reloads open listings on that device
  (`UserBlockRepository.changes`). The other side sees it on its next load.

## No new bookings

`supabase/migrations/20261210000012_blocked_booking_rule_and_list.sql`

`trg_bookings_not_blocked` refuses a new booking while the customer and the
company, or one of the guards (or that guard's company), have a block between
them. This covers "Book Again" and screens that were open before the block. The
app shows the database message.

## Blocked users screen

Profile → **Blocked Users** (`BlockedUsersScreen`, all roles) lists the accounts
the signed-in user has blocked, with an Unblock button. It is the way back when
the chat can no longer be opened. `BlockedUsersCubit` reads
`get_my_blocked_users()`, which returns the name and photo because `users` is
not readable by the other side. Blocks made against the user are not listed.

## Using blocks elsewhere

- App: provide `UserBlockCubit` (`sl<UserBlockCubit>(param1: userId)`) and call `open(otherId)`, or use the repository from another state holder.
- Database: `is_blocked_between(a, b)`, for use inside security definer functions.
