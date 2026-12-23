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
      'Settings → Fees & Taxes; the company pays it by card in the app. **Add Ad** publishes one ' +
      'for a company without payment.',
  },
  bookings: {
    title: 'Bookings',
    page: 'bookings',
    text:
      'The admin panel only **views** bookings. Customers, bodyguards and companies create, ' +
      'confirm, reject and cancel them in the app.\n' +
      '- **Payment pending:** the customer has not paid; the provider does not see it\n' +
      '- **Pending:** paid, waiting for the provider\n' +
      '- **Confirmed:** accepted. Other pending bookings that overlap for the same bodyguard are ' +
      'rejected\n' +
      '- **Completed:** all its times have ended. The provider is paid into the wallet, and the ' +
      'customer can write a review\n' +
      '- **Rejected, Cancelled or Expired** (not answered before it starts): the customer is ' +
      'refunded automatically',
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
    title: 'Transactions and earnings',
    page: 'transactions',
    text:
      'Every payment is on the Transactions page, with its status and reason.\n' +
      '- **Bookings:** the customer pays by card when booking. When the booking is completed, ' +
      'the bodyguard or company gets its earnings in the wallet, and the platform gets the ' +
      'commission, less any membership discount\n' +
      '- **Fees:** registration, advertisement and membership payments go to the platform\n' +
      '- **Total Earnings** counts completed transactions only',
  },
  refunds: {
    title: 'Refunds',
    page: 'transactions',
    text:
      'Refunds are automatic. When a paid booking is **rejected**, **cancelled** or **expires** ' +
      'without an answer, the whole payment goes back to the customer\'s card and a Booking ' +
      'Refund is recorded. There is no refund button in the admin panel. To check that none is ' +
      'missing, ask me for missing refunds.',
  },
  withdrawals: {
    title: 'Withdrawals',
    page: 'withdrawals',
    text:
      'Bodyguards and companies ask to withdraw their **whole** wallet balance; one request can ' +
      'be pending at a time. On the Withdrawals page:\n' +
      '- **Accept:** pay the amount to the bank account shown yourself, then accept. The amount ' +
      'is deducted from the wallet\n' +
      '- **Reject:** a reason is required and shown to the user. The wallet does not change\n' +
      'The minimum amount is in Settings → Withdrawals.',
  },
  registration_fee: {
    title: 'Registration fee',
    page: 'settings',
    text:
      'Bodyguards and companies pay a one-time fee by card at the end of their registration. ' +
      'After the payment the application is **Pending Approval**. Change both amounts in ' +
      'Settings → Fees & Taxes.',
  },
  memberships: {
    title: 'Memberships',
    page: 'membership_plans',
    text:
      'A customer buys a plan for one month and gets its discount on every booking in that time; ' +
      'the platform pays for the discount. It does not renew by itself. A customer with a plan ' +
      'can only buy a more expensive one, which replaces it at once.\n' +
      'Add, edit and order plans in **Membership Plans**. Turning a plan off hides it but keeps ' +
      'current memberships. A user\'s membership is in their details.',
  },
  reviews: {
    title: 'Ratings and reviews',
    text:
      'A customer can review a completed booking once, with 1 to 5 stars and an optional text. ' +
      'It counts for every bodyguard of the booking and for the company, and cannot be changed ' +
      'by the customer. The admin panel has no reviews page: ask me for reviews or ratings.',
  },
  admin_team: {
    title: 'Sub-admins and roles',
    page: 'sub_admins',
    text:
      'First create a role in **Admin Roles** and choose what it may view, add, edit and ' +
      'delete. Then add the person in **Sub Admins** with that role and a password; they get an ' +
      'email. You can change the role, deactivate, reactivate or delete a sub-admin there. A ' +
      'role in use cannot be deleted. Only the super admin can do this.',
  },
  location_sharing: {
    title: 'Live location sharing',
    page: 'bookings',
    text:
      'For confirmed bookings, customers can request live location sharing. Guards (or their ' +
      'company) can approve, pause or reject sharing; coordinates are stored per booking until ' +
      'the last slot ends. Once approved, the customer can send family a link that shows the ' +
      'guards on a map in any browser until the booking ends or the customer stops the link.',
  },
} satisfies Record<string, GuideTopic>;
