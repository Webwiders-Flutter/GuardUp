// The cards Ask GuardUp can show under a reply. The admin app parses these in
// guardup_admin/lib/features/ask_guardup/data/models/assistant_block.model.dart;
// keep the two in step.
//
// Blocks are built from query results in tools.ts, never written by the model,
// so their numbers and links are always real. They can only open a page: there
// is no block that performs an action.

export type Page =
  | 'dashboard'
  | 'user'
  | 'company_bodyguard'
  | 'booking'
  | 'customers'
  | 'bodyguards'
  | 'companies'
  | 'company_bodyguards'
  | 'bookings'
  | 'reports'
  | 'report'
  | 'transactions'
  | 'withdrawals'
  | 'ads'
  | 'help_support'
  | 'notifications'
  | 'settings'
  | 'services'
  | 'document_types'
  | 'membership_plans'
  | 'content'
  | 'admin_roles'
  | 'sub_admins'
  | 'profile'
  | 'assistant_settings';

export interface Destination {
  page: Page;
  /** Record to open, for `user`, `company_bodyguard`, `booking` and `report`. */
  id?: string;
  /** Database value to preselect: a listing's status, or the policy page. */
  status?: string;
  /** `transaction_reason` to preselect on the transactions page. */
  reason?: string;
}

export interface Badge {
  kind:
    | 'user_status'
    | 'booking_status'
    | 'document_status'
    | 'support_status'
    | 'report_status'
    | 'transaction_status'
    | 'withdrawal_status';
  value: string;
}

export interface Stat {
  label: string;
  value: string;
  destination?: Destination;
}

export interface RecordItem {
  title: string;
  subtitle?: string;
  badge?: Badge;
  destination?: Destination;
}

export type Block =
  | { type: 'stats'; title: string; items: Stat[] }
  | {
      type: 'records';
      title: string;
      items: RecordItem[];
      /** All matches, which can be more than `items`. */
      total: number;
      destination?: Destination;
    }
  | {
      type: 'details';
      title: string;
      subtitle?: string;
      badge?: Badge;
      fields: { label: string; value: string }[];
      destination?: Destination;
    }
  | { type: 'link'; title: string; description?: string; destination: Destination }
  /** A warning, e.g. that Gemini is not set up. */
  | { type: 'notice'; title: string; description: string; destination?: Destination };
