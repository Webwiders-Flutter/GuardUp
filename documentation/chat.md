# Chat

A one-to-one chat between a customer and a provider about one **reference** (`reference_type` + `reference_id`). The only reference type is `BOOKING`.

Status: text, images and push are built in the mobile app. The admin lock has no control yet.

Migrations: `20261210000000_create_chat.sql`, `20261210000003_chat_images.sql`, `20261210000004_chat_push.sql`, `20261210000005_chat_message_delete.sql`.

## Parties

| Side | Who |
|---|---|
| `customer_id` | `bookings.customer_id` |
| `provider_id` | The company's account when `bookings.company_id` is set, otherwise the guard's account |

There is no participants table, because there are no group chats. Each booking has at most one conversation.

## Schema

| Object | Notes |
|---|---|
| `public.conversations` | Reference, both parties, `last_message*`, an unread count and `last_read_at` per side. Unique on (`reference_type`, `reference_id`). |
| `public.messages` | `conversation_id`, `sender_id`, `message_type`, `message`, `attachment_url`. `TEXT` needs `message`; `IMAGE` needs `attachment_url` (`message` is an optional caption). Up to 4000 characters. |
| `conversation_reference_type` | `BOOKING` |
| `message_type` | `TEXT`, `IMAGE` |
| `bookings.chat_read_only` | Admin override, see below. |

Computed fields on `conversations` (select them by name):

| Field | Returns |
|---|---|
| `booking` | The booking row (bookings RLS applies). Embed it like a relation. |
| `peer_name` | The other party's name (company name for a company). Can be filtered for search. |
| `peer_image_url` | The other party's photo. |
| `is_read_only` | `true` when the caller cannot send messages. |

RPC `mark_conversation_read(p_conversation_id)` clears the caller's unread count and sets their `last_read_at`. A message is read when the other side's `last_read_at` is at or after its `created_at`.

## When a chat is open

| `bookings.chat_read_only` | Chat |
|---|---|
| `NULL` (default) | Open while the booking is `CONFIRMED` and not completed, otherwise read-only |
| `TRUE` | Read-only |
| `FALSE` | Open, whatever the booking status is |

A chat is also read-only when either account is `BLOCKED` or `DELETED`, or when one party has [blocked](user_blocks.md) the other. A conversation can only be created while its chat is open. History stays readable when it is read-only.

## Access

| Who | Can |
|---|---|
| The two parties | Read the conversation and messages, create the conversation, send while open, delete their own messages while open |
| Admin | Read the chat of a [reported](user_reports.md) booking only. Can set `bookings.chat_read_only` |
| Anyone else | Nothing |

The app inserts rows itself. `can_start_conversation` and `can_send_message` check every insert, and insert is limited to the basic columns, so counters, last message and timestamps come from the database. Nothing can be updated by a client, and only messages can be deleted (see below). Deleting a booking deletes its conversation.

Only admins can change `chat_read_only` (trigger `trg_bookings_chat_read_only`); booking parties can update their bookings but not this column.

## Deleting messages

A sender can delete their own message while the chat is open. It is removed permanently for both parties, together with its image. A [reported](user_reports.md) chat keeps its own copy. A read-only chat keeps its history. Conversations cannot be deleted.

- Trigger `trg_messages_deleted` recalculates `last_message*` and both unread counts. A conversation with no messages left drops out of the chat list.
- In the app: long press the message, choose **Delete** and confirm (`ChatCubit.delete`). A message that failed to send can be discarded the same way.
- Realtime cannot filter delete events or apply row level security to them: every open chat receives the deleted message id (nothing else) and ignores ids it does not show.
- A push already sent for the message is not withdrawn.

## Admin lock (not built yet)

The admin panel has no control for this yet. To add it, update `bookings.chat_read_only` from the booking details panel (`null`, `true` or `false`). The panel's `BookingRepository` blocks general writes, so it needs one dedicated method for this column.

`bookings` is in realtime, so an open chat can reload `is_read_only` when its booking changes.

## Mobile app (`guardup/lib/features/chat/`)

| Piece | Does |
|---|---|
| `ConversationRepository` | Paginated list (search by `peer_name`), `getDetails`, `getOrCreate`, `markRead`, `getUnreadCount`, change streams |
| `MessageRepository` | `getHistory` (older than a time), `send`, `deleteMessage`, new and deleted message streams |
| `ConversationsBloc` | Chat list, updated in place when a conversation changes |
| `ChatCubit` | One open chat: history, send, retry, delete, live messages, read state, read-only state |
| `UnreadMessageCountCubit` | Total unread messages, for the Chat tab badge |

- Open a chat with `ChatArgs.reference(booking.conversationRequest)` (`core/extensions/booking.extension.dart`) or `ChatArgs.conversation(id)`. The request is `null` when the booking's company or guard account is not loaded.
- A new conversation is read back with a second query: computed fields cannot see a row from inside its own insert.
- The app generates each message id, so a retry or the realtime echo never duplicates a message.
- Realtime streams emit `null` when the channel (re)connects, and the state holders then fetch what they missed.

### Screens

| Screen | Notes |
|---|---|
| `ConversationsScreen` (`/chat`) | One list for every role: search by name, unread count, booking number. Conversations appear once they have a message. |
| `ChatScreen` (`/chat-detail`) | Takes `ChatArgs`. Tapping the name or photo opens the booking. Older messages load on scroll, failed messages retry on tap, and a read-only chat shows a notice instead of the input. |

The **Chat** buttons on booking cards and details call `BookingActionHelper.openChat`. The Chat tab badge is `UnreadMessageCountCubit`, started and stopped by `SessionListener`.

Not built yet: the admin lock control, and image captions.

## Images

| | |
|---|---|
| Bucket | `chat`, private, 10 MB, JPEG / PNG / WebP |
| Path (`messages.attachment_url`) | `<conversation_id>/<message_id>.<ext>` |
| Read | The two parties, through a signed link valid for one day |
| Upload | The two parties while the chat is open. No overwrite. The uploader can delete a file no message points at, while the chat is open. |

The app resizes photos to 1600 px wide before uploading, uploads first and then saves the message. Images are cached by path, so a new link does not download them again.

Deleting a booking removes the conversation and messages but **not** the files: storage cannot be cleared from SQL. They are unreadable afterwards (no conversation grants access).

## Push

Trigger `trg_messages_push` calls the `send-notification` Edge Function with `save_to_db = false`: title is the sender's name, body the text (or "Photo"), data `conversation_id`. Nothing is added to the notifications list, and users who turned push off get none. It needs the same Vault secret as other pushes (`internal_function_secret`). A failed push never blocks the message.

In the app, a tapped chat push opens that chat. A chat already on screen (`ActiveChats`) shows no banner, and chat pushes do not change the notification badge.

## Adding a reference type

1. Add the value to `conversation_reference_type`.
2. Add its branch to `is_chat_open` and `can_start_conversation`.
3. Add a computed relationship like `booking(conversations)`.
