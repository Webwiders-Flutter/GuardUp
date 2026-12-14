// How the admin panel works, for "how do I …" and "what happens if …"
// questions. Every line describes behaviour the app or database already has:
// check the feature doc before changing one.

import type { Page } from './blocks.ts';

export interface GuideTopic {
  title: string;
  /** Page where the admin does it. */
  page?: Page;
  text: string;
}

export const GUIDE = {
  approve: {
    title: 'Approving an application',
    text:
      'Open the application and approve **every document** first. Then approve the profile. ' +
      'The profile cannot be approved while any document is not approved.',
  },
  reject: {
    title: 'Rejecting an application or document',
    text:
      'Open the application, then reject the document or the profile. A **reason is required**. ' +
      'Rejecting a document of a pending application also rejects the application. Nothing is ' +
      'deleted, and the user can resubmit.',
  },
  block: {
    title: 'Blocking an account',
    text:
      'Open an approved customer, bodyguard or company and choose **Block User**. The user is ' +
      'told the account is suspended. **Unblock User** restores it. Bodyguards managed by a ' +
      'company cannot be blocked: reject or delete them, or the company can switch them off.',
  },
  delete_account: {
    title: 'Deleting an account',
    text:
      'Users can delete their own account in the app. On an approved or blocked account you ' +
      'can choose **Delete User**; admin accounts cannot be deleted.\n' +
      '- Approved or blocked accounts are kept as **Deleted** with their history and files. ' +
      'The login is removed.\n' +
      '- Accounts never approved are removed completely, with their files.\n' +
      '- The email and phone number become free, so the person can register again.',
  },
  featured: {
    title: 'Featured bodyguards and companies',
    text:
      'Open a bodyguard or company and choose **Mark as Featured** or **Remove Featured**. ' +
      'Featured ones are listed first for customers under "recommended".',
  },
  ads: {
    title: 'Company advertisements',
    page: 'ads',
    text:
      'Companies create advertisements in the app. On the Advertisements page you can **Suspend** one, with a ' +
      'reason, or **Restore** it. The company is notified. The advertisement fee per day is in ' +
      'Settings → Fees & Taxes. Advertisement payments are not checked by a payment gateway yet.',
  },
  bookings: {
    title: 'Bookings',
    page: 'bookings',
    text:
      'The admin panel only **views** bookings. Customers, bodyguards and companies create, ' +
      'confirm, reject and cancel them in the app. A confirmed booking whose times have all ' +
      'ended shows as completed. Confirming one rejects other pending bookings that overlap ' +
      'for the same bodyguard.',
  },
  reports: {
    title: 'User reports',
    page: 'reports',
    text:
      'A customer, bodyguard or company can report the other side of a booking from its chat. ' +
      'Open the report to read the statement and the chat. Move it from **Pending** to **In ' +
      'Review**, then **Action Taken** or **Dismissed**; closing needs a note, and a closed ' +
      'report can be reopened. Action Taken only records the outcome: block the account from ' +
      'its own details. The reported person is not told about the report.',
  },
  statuses: {
    title: 'Account statuses',
    text:
      '- **Incomplete:** onboarding is not finished\n' +
      '- **Pending Approval:** waiting for your review\n' +
      '- **Approved:** active on GuardUp\n' +
      '- **Rejected:** needs correction and resubmission\n' +
      '- **Blocked:** suspended by an admin\n' +
      '- **Deleted:** account removed',
  },
  policies: {
    title: 'Policy pages',
    page: 'content',
    text:
      'Terms & Conditions, Privacy Policy, Delete Account, About Us and Support are edited ' +
      'in **Policies & Content**, separately for customers, bodyguards and companies.',
  },
  transactions: {
    title: 'Transactions, payouts & refunds',
    page: 'transactions',
    text:
      'Customers pay via Stripe when creating a booking (held as PAYMENT_PENDING until payment ' +
      'succeeds, then PENDING). If a PENDING booking is rejected or cancelled, Stripe automatically ' +
      'refunds the customer and records a booking_refund credit. When a confirmed booking completes, ' +
      'the guard or company is credited (booking_payout) and the platform receives its commission ' +
      '(booking_commission). Guards and companies also pay a one-time registration_payment via Stripe.',
  },
  location_sharing: {
    title: 'Live location sharing',
    page: 'bookings',
    text:
      'For confirmed bookings, customers can request live location sharing. Guards (or their ' +
      'company) can approve, pause or reject sharing; coordinates are stored per booking until ' +
      'the last slot ends.',
  },
} satisfies Record<string, GuideTopic>;
