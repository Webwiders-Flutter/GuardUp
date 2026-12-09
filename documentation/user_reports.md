# User reports

A party of a booking can report the other side. Built: the database, the mobile app and the admin panel.

Migrations: `20261210000006_create_user_reports.sql`, `20261210000007_user_reports_search.sql` (computed field `report_search_text`).

## Schema

| Object | Notes |
|---|---|
| `public.user_reports` | `reporter_id`, `reported_user_id`, `booking_id`, `reason`, `description` (up to 1000 characters), `status`, `admin_note`. Kept (with `NULL` ids) if an account or the booking is deleted. |
| `public.user_report_messages` | Copy of the booking's chat, taken by `trg_user_reports_copy_chat` when the report is made. |
| `user_report_reason` | `HARASSMENT`, `FRAUD`, `NO_SHOW`, `UNPROFESSIONAL`, `OTHER` |
| `user_report_status` | `PENDING` (default), `IN_REVIEW`, `ACTION_TAKEN`, `DISMISSED` |

## Access

| Who | Can |
|---|---|
| Booking customer, company or guard | Report the other side (`can_report_user`). One open report per person and booking. |
| Reporter and reported | Not read reports |
| Admin | Read reports and copied messages, change `status` and `admin_note`, read the chat and images of a reported booking |

## Chat evidence

- Messages deleted **after** a report stay in `user_report_messages` (with `attachment_name` for files and the point of shared locations), and their images and files stay in storage. Messages deleted before it are gone.
- Messages sent after the report are only in the live chat.

## Mobile app (`guardup/lib/features/reports/`)

In a chat, the three-dot menu has **Report**, also when the chat is read-only. It opens `ReportUserSheet` (reason and optional details). `ReportUserCubit` submits through `UserReportRepository`.

For a company booking the chat is with the company, so the company account is reported.

## Admin panel (`guardup_admin/lib/features/reports/`)

| Piece | Does |
|---|---|
| `UserReportsManagementScreen` (`/reports`, sidebar **Operations**) | List with status chips; search by either name, booking number or description |
| `UserReportDetailsScreen` | Statement, both accounts, booking, chat when reported, live chat, other reports against the account |
| `UserReportReviewController` | Pending → In Review → Action Taken or Dismissed; a closed report can be reopened. Closing requires a note. |

- A booking's details show **See Reports (n)** when it has reports; it opens the list filtered to that booking.
- **Action Taken** only records the outcome. Blocking an account is done from its user details.
- The live chat shows the newest 200 messages.
- The privacy policy should say that staff can read the chat of a reported booking.
