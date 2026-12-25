# GuardUp

> On-demand personal security and bodyguard booking platform for iOS, Android, and Web.

---

## 📁 Repository Structure

```
GuardUp/
├── documentation/                   # Architecture, requirements & workflows
│   ├── initial/                     # Original specifications & architecture analysis
│   └── updates/                     # Dated client updates
├── guardup/                         # Flutter Mobile App (Customer, Bodyguard & Company)
├── guardup_admin/                   # Super Admin Web Panel (Flutter web)
├── supabase/                        # Migrations and Edge Functions
├── .gitignore
└── README.md
```

---

## 🚀 Quick Start

### Mobile App (Flutter)
```bash
cd guardup
flutter pub get
flutter run --flavor dev -t lib/main_dev.dart
```

### Admin Panel (Flutter web)
```bash
cd guardup_admin
flutter pub get
flutter run -d chrome -t lib/main_dev.dart
```

### Documentation
Refer to [system_analysis_and_architecture.md](documentation/initial/system_analysis_and_architecture.md) for the original specification. It is not kept up to date; the docs below describe what is built.

For user status changes, push notifications, emails and the related database triggers, see [notifications_and_user_lifecycle.md](documentation/notifications_and_user_lifecycle.md).

For deleting users (what is removed, who can do it, security guards), see [user_deletion.md](documentation/user_deletion.md).

For reviewing applications (approve / reject documents and profiles, rejection reasons), see [user_review_and_rejection.md](documentation/user_review_and_rejection.md).

For user profile data (users, availability, bank accounts, documents) and what the admin User Details screen shows, see [user_profile_data.md](documentation/user_profile_data.md).

For the admin assistant Ask GuardUp (read-only tools, database functions, cards), see [ask_guardup.md](documentation/ask_guardup.md).

For database performance rules (RLS policies, indexes, Supabase Performance Advisor), see [database_performance.md](documentation/database_performance.md).

For sub-admins, roles and permissions (schema, RLS, Edge Function, admin app), see [admin_roles_and_permissions.md](documentation/admin_roles_and_permissions.md).

For database security rules (function access, storage, Supabase Security Advisor), see [database_security.md](documentation/database_security.md).

For contact / support requests (statuses, RLS, admin Help & Support screen), see [contact_us.md](documentation/contact_us.md).

For the minimum and maximum hourly rate set by the admin, see [hourly_rate_limits.md](documentation/hourly_rate_limits.md).

For the withdrawal amount limits and open request limit set by the admin, see [withdrawal_settings.md](documentation/withdrawal_settings.md).

For the withdrawal flow (request, accept / reject, wallet balance, notifications), see [withdrawals.md](documentation/withdrawals.md).

For company ads and promotions, see [promotions.md](documentation/promotions.md).

For bookings (time range, status and payment, refunds, pricing and payouts, live location), see [bookings.md](documentation/bookings.md).

For chat between customers and providers (tables, access rules, read-only state, admin lock), see [chat.md](documentation/chat.md).

For reporting a booking party (tables, chat evidence, admin access), see [user_reports.md](documentation/user_reports.md).

For blocking another account (table, access, effect on chat), see [user_blocks.md](documentation/user_blocks.md).

For ratings and reviews (table, rules, how rating and review count are kept up to date), see [reviews.md](documentation/reviews.md).

For customer membership plans (pricing, booking discount rules, admin management), see [membership_plans.md](documentation/membership_plans.md).

For how payments work (Stripe, who confirms them, refunds, unpaid checkouts), see [payments.md](documentation/payments.md).

For the notification every transaction sends to its party (customer, guard / company, admin), see [transaction_notifications.md](documentation/transaction_notifications.md).

For the customer company and bodyguard listings (filters, solo vs company-managed guards, the `account_status` / `listing_*` computed fields), see [user_profiles.md → Listings and filters](documentation/user_profiles.md#listings-and-filters-mobile-app).

For customers saving bodyguards to My Guards (the `saved` table, the `is_saved` computed field, the heart toggle), see [saved_guards.md](documentation/saved_guards.md).

For the protection services catalogue (table, RLS, service icons and the `admin` storage bucket), see [services.md](documentation/services.md).

For device location in the mobile app (GPS and permission checks, always-on permission, current location, live tracking, speed / heading, platform setup), see [location_service.md](documentation/location_service.md).

For how the mobile app is structured (layers, Bloc vs Cubit, DI, routing, errors, how to add a feature), see [app_architecture.md](documentation/app_architecture.md).

For building, signing and uploading the iOS app with GitHub Actions (secrets, signing files, common errors), see [ios_deployment.md](documentation/ios_deployment.md).

Coding rules for both apps are in [rules.md](rules.md); the reusable tokens, extensions and shared widgets are listed in [ui_toolkit.md](documentation/ui_toolkit.md). Agents start with [AGENTS.md](AGENTS.md).

