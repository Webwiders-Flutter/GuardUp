# Hourly rate limits

The admin sets the lowest and highest hourly rate a bodyguard can charge.

## Data

`public.admin_settings` (migration `20261207000000_add_hourly_rate_limits_to_admin_settings.sql`):

| Column | Type | Meaning |
|---|---|---|
| `minimum_hourly_rate` | `NUMERIC(10,2)`, default `0` | Lowest allowed rate. `0` = no minimum. |
| `maximum_hourly_rate` | `NUMERIC(10,2)`, default `0` | Highest allowed rate. `0` = no maximum. |

A check constraint keeps both non-negative and, when a maximum is set, `maximum >= minimum`.

## Where it is set

Admin panel → Settings → Fees & Taxes → Hourly Rate Limits.

## Where it applies

The mobile app validates the rate (`AdminSettingsModelX.validateHourlyRate`) when:

- a bodyguard completes or edits their profile,
- a company adds or edits one of its bodyguards,
- either of them changes the rate in the "Edit key details" sheet.

The allowed range is shown under the field.

## Limits

- Validation is in the app only. The database does not reject an out-of-range `bodyguards.hourly_rate`, so older app builds can still save one.
- Changing the limits does not change saved rates. An out-of-range rate has to be corrected the next time that profile form is saved.
