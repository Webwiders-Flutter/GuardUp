# Ratings and reviews

A customer reviews a **completed** booking once. Every guard on the booking, and the company if there is one, gets the same rating and text, and their averages update by themselves.

Migrations: `20261216000000_add_review_notification_type.sql` (the `REVIEW` value of `notification_type`, in its own file because Postgres needs it committed before use) and `20261216000001_create_reviews_table.sql`.

## Schema

`public.reviews`: `id`, `booking_id` (unique), `customer_id`, `customer_name`, `customer_image_url`, `bodyguard_ids`, `company_id`, `rating` (1 to 5), `review_text` (optional, up to 1000 characters), `created_at`, `updated_at`.

New on `public.bodyguards` and `public.companies`: `review_count` (integer, default 0). `rating` already existed there.

The client sends only `booking_id`, `customer_id`, `rating` and `review_text`. `bodyguard_ids` and `company_id` are copied from the booking, and `customer_name` / `customer_image_url` from the customer's profile, by the trigger `trg_reviews_prepare`; any value sent is overwritten. The name and photo are a snapshot (customers cannot read `public.users`, and a review should not change if the customer renames), so a review list needs no join.

## Rules

| Rule | Enforced by |
|---|---|
| Only the customer of the booking can review it | `prepare_review()` and the insert policy |
| The booking must be `COMPLETED`, or `CONFIRMED` with every slot ended (`is_completed()`; the app already shows that as completed until the hourly job updates the status) | `prepare_review()` |
| One review per booking | unique `booking_id` |
| The booking, customer, snapshot and recipients never change | `freeze_review_identity()` |
| A review is read-only for everyone once created (customers cannot edit or delete) | no client update/delete policy |
| Admins can edit or delete any review (moderation) | admin policy |

## Rating and count

After every insert, rating edit or delete, `refresh_review_aggregates()` recomputes each affected guard and the company from the reviews:

- `review_count` = number of reviews that include the guard (or the company).
- `rating` = average, rounded to one decimal. `0` when there are no reviews.

It recomputes instead of adjusting a running average, so edits and deletes cannot make it drift. The profile rows are locked first so two reviews at once cannot overwrite each other. Clients cannot write `rating` or `review_count` on either table (`guard_review_aggregates`, forced to `0` on insert); the functions are `SECURITY DEFINER`, and `refresh_review_aggregates` is not callable through the API.

A company-managed booking updates both its guards and the company. A booking of independent guards has `company_id` null, so only the guards change.

## Reading reviews

Any signed-in user can read all reviews.

| Reviews of | Request |
|---|---|
| A guard | `reviews?bodyguard_ids=cs.{<bodyguard_id>}&order=created_at.desc` (GIN index) |
| A company | `reviews?company_id=eq.<company_id>&order=created_at.desc` |
| A booking | `reviews?booking_id=eq.<booking_id>` |

The admin panel has no reviews page. The super admin asks Ask GuardUp instead (`get_review_stats`, `list_reviews`, and `get_top_accounts` by rating).

## Notification

On insert, `notify_review_received()` (trigger `trg_reviews_notify`) notifies the guards on the booking who have a login and the company owner: type `REVIEW`, title "New review received", body "`<name> rated booking <number> <rating>/5.`". `data` has `event` (`REVIEW_RECEIVED`), `review_id`, `booking_id` and `rating`. Company-managed guards have no login, so only the company is told. A failure never blocks the review (logged as a warning).

## Mobile app (`guardup/lib/features/rating_and_reviews/`)

| Piece | Has |
|---|---|
| `ReviewModel` | Mirrors `public.reviews` |
| `ReviewRequest` | The insert payload: `booking_id`, `customer_id`, `rating`, `review_text` (an empty text is left out) |
| `ReviewFilters` | `bodyguardId`, `companyId`, `bookingId`, `customerId` |
| `ReviewRepository` | A `BaseSupabaseRepository`. `create(request)`; `getPaginated(filters:)`, newest first, with the exact total |
| `ReviewFormBloc` | One popup: `ReviewRatingChanged(1-5)`, `ReviewSubmitted(text)`. State: `rating`, `submitStatus`, `canSubmit` (needs a rating and no submit in flight) |
| `RateExperienceWidget` | The popup (`showDialog(context:, booking:)`). Names the company, or the guards, being rated. Closes with the saved `ReviewModel`, or `null` |
| `RatingStars` | Read-only or tappable stars |
| `ReviewsBloc` | A `PaginatedBloc` over `ReviewRepository.getPaginated`: one guard's or company's reviews, set by `ReviewFilters`. Events: `PaginationLoadRequested`, `PaginationNextPageRequested` |
| `ReviewsTab` | The Reviews tab: the profile's rating and count on top, then the reviews in an `AppPagination` driven by `ReviewsBloc` |

`BookingModel.review` is the booking's review (`null` until reviewed). `BookingRepository` embeds it with `review:reviews(*)` (one object, because `booking_id` is unique), so the list and the details need no second request.

- **Booking details:** a reviewed booking shows a **Your Review** card (stars, when, text) to everyone who can open it. A completed booking without a review shows **Rate & Review** to the customer. A reviewed one shows only **Book Again**.
- **Booking list:** the card hides **Rate & Review** once reviewed.
- After a review is saved, the details screen reloads the booking and the list refreshes when the screen is closed.
- A failed submit shows the message inside the popup and keeps the rating, so the customer can retry.
- The notification type `REVIEW` opens the booking.

## Admin panel

Read-only, through `ReviewRepository` (`features/users`): a guard's, company's or customer's reviews open in a dialog from their details (`user_reviews_dialog.dart`), and a booking's details show its review.

## Where ratings and counts show

Every rating and count comes from the profile row, never from a constant: `BodyGuardModel.rating` / `reviewCount` (`bodyguards`) and `CompanyModel.rating` / `reviewCount` (`companies`). Both are read-only in the app (`review_count` is not sent back). A guard or company with no reviews shows `0.0` and `0`.

| Where | Shows |
|---|---|
| Guard card (list, home) | rating, review count |
| Booking card and booking details | the guards' rating (and count on the card) |
| Guard details, Reviews tab (customer) | `ReviewsTab`: rating, "Based on N reviews", the list |
| Guard's own profile, Reviews tab | the same, for the signed-in guard |
| Company card, company home | rating |
| Company details | rating on the card, **Reviews (N)** tab title, `ReviewsTab` |
| Guard home | the **Rating** card (their own rating) |
| Company guard overview | `4.5 ★ (N Reviews)` |

The number on a screen is the one loaded with the profile, so a new review shows after the profile is reloaded (pull to refresh or reopen).

## Not done yet

- Admin panel: a page that lists all reviews, any way to edit or delete one (the admin policy already allows it), and the `REVIEW` notification type.
