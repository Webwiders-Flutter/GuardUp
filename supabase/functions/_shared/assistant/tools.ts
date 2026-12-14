// Tools the Ask GuardUp model may call. Every tool is read-only: it runs one
// `assistant_*` database function (or none) and returns the data for the model
// plus the cards for the admin. See documentation/ask_guardup.md.

import type { Block, Destination, Page, RecordItem } from './blocks.ts';
import { GUIDE, type GuideTopic } from './guide.ts';

/**
 * The part of a Supabase client the tools need. Pass a client created with the
 * signed-in admin's access token, never the service role key, so row level
 * security applies.
 */
export interface RpcClient {
  rpc(
    fn: string,
    args?: Record<string, unknown>,
  ): PromiseLike<{ data: any; error: { message: string } | null }>;
}

export interface ToolResult {
  /** Sent back to the model. */
  data: unknown;
  /** Shown to the admin. */
  blocks: Block[];
}

type Args = Record<string, unknown>;

interface Tool {
  description: string;
  properties?: Record<string, unknown>;
  required?: string[];
  run(client: RpcClient, args: Args): Promise<ToolResult>;
}

// ── Arguments ───────────────────────────────────────────────────────────────

const text = (description: string) => ({ type: 'string', description });
const choice = (values: string[], description: string) => ({
  type: 'string',
  enum: values,
  description,
});
const limit = { type: 'integer', description: 'How many records to return (1-20, default 5).' };
const from = text('First day to include, YYYY-MM-DD. Omit for all time.');
const to = text('Last day to include, YYYY-MM-DD. Omit for today.');
const flag = (description: string) => ({ type: 'boolean', description });

const BOOKING_STATUSES = ['PENDING', 'CONFIRMED', 'CANCELLED', 'REJECTED', 'EXPIRED'];
const PENDING_KINDS = ['GUARD', 'COMPANY', 'COMPANY_GUARD'];
const DOCUMENT_ISSUES = ['EXPIRED', 'EXPIRING', 'RESUBMITTED', 'REJECTED'];
const ACCOUNT_KINDS = ['CUSTOMER', 'GUARD', 'COMPANY', 'COMPANY_GUARD'];
const ACCOUNT_STATUSES = [
  'INCOMPLETE',
  'PENDING_APPROVAL',
  'ACTIVE',
  'REJECTED',
  'BLOCKED',
  'DELETED',
];
const REPORT_STATUSES: Record<string, string> = {
  PENDING: 'Pending',
  IN_REVIEW: 'In review',
  ACTION_TAKEN: 'Action taken',
  DISMISSED: 'Dismissed',
};
const REPORT_REASONS: Record<string, string> = {
  HARASSMENT: 'Harassment or abuse',
  FRAUD: 'Fraud or scam',
  NO_SHOW: 'Did not show up',
  UNPROFESSIONAL: 'Unprofessional behaviour',
  OTHER: 'Something else',
};
const AD_STATES: Record<string, string> = {
  ACTIVE: 'Active',
  DEACTIVE: 'Deactivated',
  BLOCKED: 'Suspended',
  EXPIRED: 'Expired',
};

/** Policy pages by `legal_content.content_type`. */
export const POLICIES: Record<string, string> = {
  TERMS: 'Terms & Conditions',
  PRIVACY_POLICY: 'Privacy Policy',
  DELETE_ACCOUNT: 'Delete Account Policy',
  ABOUT_US: 'About Us',
  SUPPORT: 'Support Page',
};
const POLICY_ROLES = ['CUSTOMER', 'GUARD', 'COMPANY'];
/** Longest policy text sent to the model, per audience. */
const POLICY_TEXT_LIMIT = 20_000;

/** Pages `open_page` can point to (record pages need an id and are not here). */
const PAGES: Record<string, string> = {
  dashboard: 'Dashboard',
  customers: 'Customers',
  bodyguards: 'Bodyguards',
  companies: 'Companies',
  company_bodyguards: 'Company Bodyguards',
  bookings: 'Bookings',
  transactions: 'Transactions',
  reports: 'Reports',
  ads: 'Advertisements',
  help_support: 'Help & Support',
  settings: 'Settings',
  services: 'Services',
  document_types: 'Document Types',
  membership_plans: 'Membership Plans',
  content: 'Policies & Content',
  profile: 'My Account',
};

// ── Formatting ──────────────────────────────────────────────────────────────

const KINDS: Record<string, string> = {
  CUSTOMER: 'Customer',
  GUARD: 'Bodyguard',
  COMPANY: 'Company',
  COMPANY_GUARD: 'Company bodyguard',
};

const LIST_PAGES: Record<string, Page> = {
  CUSTOMER: 'customers',
  GUARD: 'bodyguards',
  COMPANY: 'companies',
  COMPANY_GUARD: 'company_bodyguards',
};

const label = (value: string) =>
  value.charAt(0) + value.slice(1).toLowerCase().replaceAll('_', ' ');

// US dollars, written like the rest of the panel: $43 or $451.50.
const money = (value: unknown) => {
  const amount = Number(value ?? 0);
  const digits = Number.isInteger(amount) ? 0 : 2;
  return `$${amount.toLocaleString('en-US', {
    minimumFractionDigits: digits,
    maximumFractionDigits: digits,
  })}`;
};

const day = (value: string) => value.slice(0, 10);

const account = (kind: string, id: string): Destination => ({
  page: kind === 'COMPANY_GUARD' ? 'company_bodyguard' : 'user',
  id,
});

const records = (
  title: string,
  items: RecordItem[],
  total: number,
  destination?: Destination,
): Block[] => (items.length === 0 ? [] : [{ type: 'records', title, items, total, destination }]);

const plainText = (html: string) =>
  html
    .replace(/<(br|\/p|\/li|\/h[1-6]|\/div|\/tr)\b[^>]*>/gi, '\n')
    .replace(/<[^>]*>/g, '')
    .replace(/&nbsp;/g, ' ')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&amp;/g, '&')
    .replace(/[ \t]+/g, ' ')
    .replace(/\s*\n\s*/g, '\n')
    .trim();

const accountRecord = (row: any, subtitle: string): RecordItem => ({
  title: row.name,
  subtitle,
  badge: { kind: 'user_status', value: row.status },
  destination: account(row.kind, row.id),
});

const bookingRecord = (row: any, date: string): RecordItem => ({
  title: row.booking_number,
  subtitle: [row.customer_name, row.company_name, money(row.total_amount), date]
    .filter(Boolean)
    .join(' · '),
  badge: { kind: 'booking_status', value: row.status },
  destination: { page: 'booking', id: row.id },
});

const countOf = (counts: { status: string; total: number }[], status: string) =>
  counts.find((c) => c.status === status)?.total ?? 0;

async function query(client: RpcClient, fn: string, args: Args = {}): Promise<any> {
  const { data, error } = await client.rpc(fn, args);
  // Never fall back to zeros or empty lists: the model would report them.
  if (error) throw new Error(error.message);
  return data;
}

// ── Tools ───────────────────────────────────────────────────────────────────

const tools: Record<string, Tool> = {
  get_user_counts: {
    description:
      'Number of customers, bodyguards, companies and company bodyguards by account status. ' +
      'Dates filter by registration date.',
    properties: { from, to },
    async run(client, args) {
      const data = await query(client, 'assistant_user_counts', {
        p_from: args.from ?? null,
        p_to: args.to ?? null,
      });
      const items = Object.entries(LIST_PAGES).map(([kind, page]) => ({
        label: `${KINDS[kind]}s`.replace('Companys', 'Companies'),
        // Same totals as the dashboard: unfinished and deleted accounts are out.
        value: String(
          data.counts
            .filter((c: any) => c.kind === kind && !['INCOMPLETE', 'DELETED'].includes(c.status))
            .reduce((sum: number, c: any) => sum + c.total, 0),
        ),
        destination: { page },
      }));
      return { data, blocks: [{ type: 'stats', title: 'Accounts', items }] };
    },
  },

  list_pending_approvals: {
    description:
      'Applications waiting for admin approval, longest registered first. ' +
      'Use for "who is waiting" and "how many are pending approval".',
    properties: { kind: choice(PENDING_KINDS, 'Only this kind of applicant.'), limit },
    async run(client, args) {
      const data = await query(client, 'assistant_pending_approvals', {
        p_kind: args.kind ?? null,
        p_limit: args.limit ?? 5,
      });
      const items = data.items.map((row: any) => ({
        title: row.name,
        subtitle: `${KINDS[row.kind]} · registered ${day(row.created_at)}`,
        badge: { kind: 'user_status', value: 'PENDING_APPROVAL' },
        destination: account(row.kind, row.id),
      }));
      const page = args.kind ? LIST_PAGES[args.kind as string] : undefined;
      return {
        data,
        blocks: records(
          'Waiting for approval',
          items,
          data.total,
          page && { page, status: 'PENDING_APPROVAL' },
        ),
      };
    },
  },

  list_document_issues: {
    description:
      'Verification documents that need attention: expired, expiring soon, resubmitted ' +
      '(waiting for review) or rejected.',
    properties: {
      issue: choice(DOCUMENT_ISSUES, 'Which problem to look for.'),
      days: { type: 'integer', description: 'For EXPIRING: days ahead (default 30).' },
      limit,
    },
    required: ['issue'],
    async run(client, args) {
      const data = await query(client, 'assistant_document_issues', {
        p_issue: args.issue,
        p_days: args.days ?? 30,
        p_limit: args.limit ?? 5,
      });
      const items = data.items.map((row: any) => ({
        title: row.name,
        subtitle:
          `${KINDS[row.kind]} · ${row.document}` +
          (row.valid_till ? ` · valid till ${row.valid_till}` : ''),
        badge: { kind: 'document_status', value: row.document_status },
        destination: account(row.kind, row.id),
      }));
      return {
        data,
        blocks: records(`${label(args.issue as string)} documents`, items, data.total),
      };
    },
  },

  search_accounts: {
    description:
      'Find customers, bodyguards or companies by name, company name or email. ' +
      'Returns ids for get_account_summary.',
    properties: { query: text('At least 2 characters.'), limit },
    required: ['query'],
    async run(client, args) {
      const data = await query(client, 'assistant_search_accounts', {
        p_query: args.query,
        p_limit: args.limit ?? 5,
      });
      const items = data.items.map((row: any) => ({
        title: row.name,
        subtitle: `${KINDS[row.kind]} · registered ${day(row.created_at)}`,
        badge: { kind: 'user_status', value: row.status },
        destination: account(row.kind, row.id),
      }));
      return { data, blocks: records('Matching accounts', items, data.total) };
    },
  },

  get_account_summary: {
    description:
      'One account: status, rejection reason, documents, missing required documents, ' +
      'booking count, rating, hourly rate, services, featured and company. Use to explain ' +
      'why someone cannot be approved yet.',
    properties: { id: text('Account id from another tool.') },
    required: ['id'],
    async run(client, args) {
      const data = await query(client, 'assistant_account_summary', { p_id: args.id });
      if (!data) return { data: { error: 'Account not found' }, blocks: [] };

      const approved = data.documents.filter((d: any) => d.status === 'APPROVED').length;
      const fields = [
        { label: 'Type', value: KINDS[data.kind] },
        { label: 'Registered', value: day(data.created_at) },
        { label: 'Company', value: data.company_name ?? '' },
        { label: 'Bodyguards', value: String(data.bodyguard_count ?? '') },
        { label: 'Services', value: (data.services ?? []).join(', ') },
        { label: 'Hourly rate', value: data.hourly_rate ? money(data.hourly_rate) : '' },
        { label: 'Rating', value: Number(data.rating) > 0 ? String(data.rating) : '' },
        { label: 'Featured', value: data.is_featured ? 'Yes' : '' },
        { label: 'Documents approved', value: `${approved} of ${data.documents.length}` },
        { label: 'Missing documents', value: data.missing_documents.join(', ') },
        { label: 'Rejection reason', value: data.rejection_reason ?? '' },
        { label: 'Bookings', value: String(data.booking_count) },
      ].filter((field) => field.value !== '');

      return {
        data,
        blocks: [
          {
            type: 'details',
            title: data.name,
            badge: { kind: 'user_status', value: data.status },
            fields,
            destination: account(data.kind, data.id),
          },
        ],
      };
    },
  },

  get_booking_stats: {
    description:
      'Bookings by status, plus the value and platform commission of confirmed bookings. ' +
      'Dates filter by the day the booking was made.',
    properties: { from, to },
    async run(client, args) {
      const data = await query(client, 'assistant_booking_stats', {
        p_from: args.from ?? null,
        p_to: args.to ?? null,
      });
      const items = BOOKING_STATUSES.map((status) => ({
        label: label(status),
        value: String(countOf(data.counts, status)),
        destination: { page: 'bookings' as Page, status },
      }));
      return {
        data,
        blocks: [
          {
            type: 'stats',
            title: 'Bookings',
            items: [
              ...items,
              { label: 'Confirmed value', value: money(data.confirmed_amount) },
              { label: 'Commission', value: money(data.confirmed_commission) },
            ],
          },
        ],
      };
    },
  },

  list_bookings: {
    description:
      'Latest bookings, optionally by status, booking number or account. For the bookings ' +
      'of a person or company, find the account id with search_accounts first. Dates filter ' +
      'by the day the booking was made.',
    properties: {
      status: choice(BOOKING_STATUSES, 'Only bookings with this status.'),
      booking_number: text('Full or partial booking number.'),
      account_id: text('Customer, bodyguard or company account id.'),
      from,
      to,
      limit,
    },
    async run(client, args) {
      const data = await query(client, 'assistant_bookings', {
        p_status: args.status ?? null,
        p_booking_number: args.booking_number ?? null,
        p_limit: args.limit ?? 5,
        p_account_id: args.account_id ?? null,
        p_from: args.from ?? null,
        p_to: args.to ?? null,
      });
      const items = data.items.map((row: any) => bookingRecord(row, day(row.created_at)));
      return {
        data,
        blocks: records(
          'Bookings',
          items,
          data.total,
          // The listing cannot be filtered by account or date, so no "see all" then.
          args.account_id || args.from || args.to
            ? undefined
            : { page: 'bookings', status: args.status as string },
        ),
      };
    },
  },

  get_report_stats: {
    description:
      'User reports (complaints one side of a booking files against the other): counts by ' +
      'status and reason, and the most reported accounts. Use for "are there any reports" ' +
      'and "who is reported most". Dates filter by the day the report was filed.',
    properties: { from, to },
    async run(client, args) {
      const data = await query(client, 'assistant_report_stats', {
        p_from: args.from ?? null,
        p_to: args.to ?? null,
      });
      const stats: Block = {
        type: 'stats',
        title: 'Reports',
        items: Object.entries(REPORT_STATUSES).map(([status, name]) => ({
          label: name,
          value: String(countOf(data.counts, status)),
          destination: { page: 'reports', status },
        })),
      };
      const reported = data.most_reported.map((row: any) =>
        accountRecord(
          row,
          `${KINDS[row.kind]} · ${row.total} ${row.total === 1 ? 'report' : 'reports'}` +
            (row.open > 0 ? ` · ${row.open} open` : ''),
        )
      );
      return {
        data,
        blocks: [stats, ...records('Most reported', reported, reported.length)],
      };
    },
  },

  list_reports: {
    description:
      'User reports, newest first, with who reported whom, the reason and the booking. Can ' +
      'be limited by status, reason, booking number, date or account (find the account id ' +
      'with search_accounts). For a bodyguard of a company, the company is what gets reported.',
    properties: {
      status: choice(
        ['OPEN', ...Object.keys(REPORT_STATUSES)],
        'OPEN means pending or in review.',
      ),
      reason: choice(Object.keys(REPORT_REASONS), 'Only this reason.'),
      account_id: text('Only reports involving this account.'),
      side: choice(
        ['REPORTED', 'REPORTER'],
        'With account_id: REPORTED is against it, REPORTER is filed by it. Omit for both.',
      ),
      booking_number: text('Full or partial booking number.'),
      from,
      to,
      limit,
    },
    async run(client, args) {
      const data = await query(client, 'assistant_reports', {
        p_status: args.status ?? null,
        p_reason: args.reason ?? null,
        p_account_id: args.account_id ?? null,
        p_side: args.side ?? null,
        p_booking_number: args.booking_number ?? null,
        p_from: args.from ?? null,
        p_to: args.to ?? null,
        p_limit: args.limit ?? 5,
      });
      const items = data.items.map((row: any) => ({
        title: `${row.reporter_name ?? 'Deleted account'} reported ` +
          `${row.reported_name ?? 'a deleted account'}`,
        subtitle: [REPORT_REASONS[row.reason], row.booking_number, day(row.created_at)]
          .filter(Boolean)
          .join(' · '),
        badge: { kind: 'report_status', value: row.status },
        destination: { page: 'report' as Page, id: row.id },
      }));
      // "See all" only when the listing page can show the same set.
      const narrowed = args.reason || args.account_id || args.booking_number || args.from ||
        args.to || args.status === 'OPEN';
      return {
        data,
        blocks: records(
          'Reports',
          items,
          data.total,
          narrowed ? undefined : { page: 'reports', status: args.status as string | undefined },
        ),
      };
    },
  },

  get_report_details: {
    description:
      'One report: both accounts, reason, status, booking, the admin note and how many other ' +
      'reports the reported account has. The written description is shown on the card only, ' +
      'so show the card when the admin wants to know what was said.',
    properties: { id: text('Report id from list_reports.') },
    required: ['id'],
    async run(client, args) {
      const data = await query(client, 'assistant_report_details', { p_id: args.id });
      if (!data) return { data: { error: 'Report not found' }, blocks: [] };
      // Free text about an incident stays out of what the model provider receives.
      const { description, ...shared } = data;

      const fields = [
        { label: 'Reported by', value: data.reporter?.name ?? 'Deleted account' },
        { label: 'Reported account', value: data.reported?.name ?? 'Deleted account' },
        { label: 'Reason', value: REPORT_REASONS[data.reason] },
        { label: 'Description', value: description ?? '' },
        { label: 'Booking', value: data.booking_number ?? '' },
        { label: 'Filed on', value: day(data.created_at) },
        { label: 'Other reports against account', value: String(data.other_reports_against) },
        { label: 'Admin note', value: data.admin_note ?? '' },
      ].filter((field) => field.value !== '');

      return {
        data: { ...shared, has_description: Boolean(description) },
        blocks: [
          {
            type: 'details',
            title: 'Report',
            badge: { kind: 'report_status', value: data.status },
            fields,
            destination: { page: 'report', id: data.id },
          },
        ],
      };
    },
  },

  get_booking_trend: {
    description:
      'Bookings made per day, week or month, with confirmed count, value and commission. Use ' +
      'for trends and comparing periods. Periods without bookings are not listed (they are ' +
      'zero). Without "from" it covers the last 6 months.',
    properties: {
      group: choice(['DAY', 'WEEK', 'MONTH'], 'Size of each period (default MONTH).'),
      from,
      to,
    },
    async run(client, args) {
      const data = await query(client, 'assistant_booking_trend', {
        p_group: args.group ?? 'MONTH',
        p_from: args.from ?? null,
        p_to: args.to ?? null,
      });
      const items = data.items.map((row: any) => ({
        title: args.group === 'DAY' || args.group === 'WEEK'
          ? `${args.group === 'WEEK' ? 'Week of ' : ''}${row.period}`
          : row.period.slice(0, 7),
        subtitle: `${row.bookings} booked · ${row.confirmed} confirmed · ` +
          `${money(row.confirmed_amount)} · ${money(row.commission)} commission`,
      }));
      return { data, blocks: records('Booking trend', items, items.length) };
    },
  },

  get_revenue_summary: {
    description:
      'Money in a period: confirmed booking value, platform commission, tax, discounts and ' +
      'advertisement fees. Advertisement fees are not verified by a payment gateway yet, and registration fees ' +
      'and membership payments are not recorded.',
    properties: { from, to },
    async run(client, args) {
      const data = await query(client, 'assistant_revenue', {
        p_from: args.from ?? null,
        p_to: args.to ?? null,
      });
      const items = [
        { label: 'Confirmed bookings', value: String(data.confirmed_bookings) },
        { label: 'Booking value', value: money(data.booking_value) },
        { label: 'Commission', value: money(data.commission) },
        { label: 'Tax', value: money(data.tax) },
        { label: 'Discounts', value: money(data.discount) },
        { label: `Advertisement fees (${data.ads})`, value: money(data.ad_fees) },
      ];
      return {
        data: { currency: 'USD', ...data },
        blocks: [{ type: 'stats', title: 'Revenue', items }],
      };
    },
  },

  get_service_coverage: {
    description:
      'How many approved bodyguards and companies offer each service. Use for "which service ' +
      'is most offered" and "how many guards do X".',
    async run(client) {
      const data = await query(client, 'assistant_service_coverage');
      const items = data.items.map((row: any) => ({
        title: row.name,
        subtitle: `${row.bodyguards} bodyguards · ${row.companies} companies` +
          (row.is_active ? '' : ' · inactive'),
        destination: { page: 'services' as Page },
      }));
      return { data, blocks: records('Services offered', items, items.length) };
    },
  },

  get_ad_overview: {
    description:
      'Advertisements of the whole platform: counts by state and the live advertisements ending within 7 days. ' +
      'For one company use list_ads with company_id.',
    async run(client) {
      const data = await query(client, 'assistant_ad_overview');
      const stats: Block = {
        type: 'stats',
        title: 'Advertisements',
        items: [
          ['ACTIVE', 'Active'],
          ['DEACTIVE', 'Deactivated'],
          ['BLOCKED', 'Suspended'],
          ['EXPIRED', 'Expired'],
        ].map(([status, name]) => ({
          label: name,
          value: String(countOf(data.counts, status)),
          destination: { page: 'ads', status },
        })),
      };
      const ending = data.ending_soon.map((row: any) => ({
        title: row.title,
        subtitle: `${row.company_name} · ends ${row.end_date}`,
        destination: { page: 'ads' as Page },
      }));
      return { data, blocks: [stats, ...records('Ending soon', ending, ending.length)] };
    },
  },

  get_support_requests: {
    description: 'Contact requests: counts by status and the oldest unresolved ones.',
    async run(client) {
      const data = await query(client, 'assistant_support_requests');
      const items = data.oldest_open.map((row: any) => ({
        title: row.full_name,
        subtitle: `${label(row.role)} · received ${day(row.created_at)}`,
        badge: { kind: 'support_status', value: row.status },
        destination: { page: 'help_support' as Page },
      }));
      const open = countOf(data.counts, 'PENDING') + countOf(data.counts, 'IN_PROGRESS');
      return {
        data,
        blocks: records('Open support requests', items, open, { page: 'help_support' }),
      };
    },
  },

  get_platform_settings: {
    description:
      'Current commission, tax, onboarding fees, booking hour and hourly rate limits, ' +
      'advertisement pricing and maintenance mode.',
    async run(client) {
      const data = await query(client, 'assistant_platform_settings');
      if (!data) return { data: { error: 'Settings have not been saved yet' }, blocks: [] };
      const fields = [
        { label: 'Platform commission', value: `${data.admin_commission_percentage}%` },
        { label: 'Tax', value: `${data.tax_percentage}%` },
        { label: 'Bodyguard fee', value: money(data.bodyguard_fee) },
        { label: 'Company fee', value: money(data.company_fee) },
        { label: 'Minimum booking hours', value: String(data.minimum_booking_hours) },
        { label: 'Advertisement fee', value: `${money(data.ad_fee)} per day` },
        { label: 'Maintenance mode', value: data.is_under_maintenance ? 'On' : 'Off' },
      ];
      return {
        data,
        blocks: [
          {
            type: 'details',
            title: 'Platform settings',
            fields,
            destination: { page: 'settings' },
          },
        ],
      };
    },
  },

  get_catalog: {
    description: 'Configured services, verification document types and membership plans.',
    async run(client) {
      const data = await query(client, 'assistant_catalog');
      const items = [
        { label: 'Services', rows: data.services, page: 'services' as Page },
        { label: 'Document types', rows: data.document_types, page: 'document_types' as Page },
        { label: 'Membership plans', rows: data.membership_plans, page: 'membership_plans' as Page },
      ].map(({ label, rows, page }) => ({
        label,
        value: `${rows.filter((row: any) => row.is_active).length} active`,
        destination: { page },
      }));
      return { data, blocks: [{ type: 'stats', title: 'Catalog', items }] };
    },
  },

  list_accounts: {
    description:
      'List customers, bodyguards, companies or company bodyguards, newest first, filtered ' +
      'by status, featured, registration date or managing company. Use for "show blocked ' +
      'customers", "featured companies", "new sign-ups" and "guards of a company".',
    properties: {
      kind: choice(ACCOUNT_KINDS, 'Only this kind of account.'),
      status: choice(ACCOUNT_STATUSES, 'Only this status. Deleted accounts need DELETED.'),
      featured: flag('Only featured (true) or not featured (false).'),
      company_id: text('Company account id: only the bodyguards it manages.'),
      from,
      to,
      limit,
    },
    async run(client, args) {
      const data = await query(client, 'assistant_list_accounts', {
        p_kind: args.kind ?? null,
        p_status: args.status ?? null,
        p_company_id: args.company_id ?? null,
        p_featured: args.featured ?? null,
        p_from: args.from ?? null,
        p_to: args.to ?? null,
        p_limit: args.limit ?? 5,
      });
      const items = data.items.map((row: any) =>
        accountRecord(row, `${KINDS[row.kind]} · registered ${day(row.created_at)}`)
      );
      // "See all" only when the listing page can show the same set.
      const narrowed = args.featured !== undefined || args.company_id || args.from || args.to;
      const page = args.kind && !narrowed ? LIST_PAGES[args.kind as string] : undefined;
      return {
        data,
        blocks: records(
          'Accounts',
          items,
          data.total,
          page && { page, status: args.status as string | undefined },
        ),
      };
    },
  },

  get_top_accounts: {
    description:
      'Companies, bodyguards or customers with the most confirmed bookings, optionally in a ' +
      'period. Companies and customers also have the booking value.',
    properties: {
      kind: choice(['CUSTOMER', 'GUARD', 'COMPANY'], 'Who to rank.'),
      from,
      to,
      limit,
    },
    required: ['kind'],
    async run(client, args) {
      const data = await query(client, 'assistant_top_accounts', {
        p_kind: args.kind,
        p_from: args.from ?? null,
        p_to: args.to ?? null,
        p_limit: args.limit ?? 5,
      });
      const items = data.items.map((row: any) =>
        accountRecord(
          row,
          [
            KINDS[row.kind],
            `${row.bookings} confirmed ${row.bookings === 1 ? 'booking' : 'bookings'}`,
            row.amount === null ? '' : money(row.amount),
          ].filter(Boolean).join(' · '),
        )
      );
      return { data, blocks: records('Most bookings', items, items.length) };
    },
  },

  get_booking_details: {
    description:
      'Everything about one booking: parties, bodyguards, times, amounts and why it was ' +
      'rejected or cancelled. Needs the full booking number.',
    properties: { booking_number: text('Full booking number.') },
    required: ['booking_number'],
    async run(client, args) {
      const data = await query(client, 'assistant_booking_details', {
        p_booking_number: args.booking_number,
      });
      if (!data) return { data: { error: 'Booking not found' }, blocks: [] };

      const fields = [
        { label: 'Customer', value: data.customer ?? '' },
        { label: 'Company', value: data.company ?? '' },
        { label: 'Bodyguards', value: data.bodyguards.join(', ') },
        {
          label: 'Times',
          value: data.slots
            .map((s: any) =>
              `${s.start_date}${s.end_date === s.start_date ? '' : ` to ${s.end_date}`} ` +
              `${s.start_time.slice(0, 5)}–${s.end_time.slice(0, 5)}`
            )
            .sort()
            .join(', '),
        },
        { label: 'Total', value: money(data.total_amount) },
        { label: 'Commission', value: money(data.platform_commission_amount) },
        { label: 'Booked on', value: day(data.created_at) },
        { label: 'Completed', value: data.is_completed ? 'Yes' : '' },
        { label: 'Rejection reason', value: data.rejection_reason ?? '' },
        { label: 'Cancelled by', value: data.cancelled_by ?? '' },
        { label: 'Cancellation reason', value: data.cancellation_reason ?? '' },
      ].filter((field) => field.value !== '');

      return {
        data,
        blocks: [
          {
            type: 'details',
            title: data.booking_number,
            badge: { kind: 'booking_status', value: data.status },
            fields,
            destination: { page: 'booking', id: data.id },
          },
        ],
      };
    },
  },

  list_upcoming_bookings: {
    description:
      'Pending and confirmed bookings with work scheduled from today. Use days 0 for "today". ' +
      'get_booking_stats and list_bookings are by the day a booking was made, not worked.',
    properties: {
      days: { type: 'integer', description: 'Days ahead to include (0-90, default 7).' },
      limit,
    },
    async run(client, args) {
      const data = await query(client, 'assistant_upcoming_bookings', {
        p_days: args.days ?? 7,
        p_limit: args.limit ?? 5,
      });
      const items = data.items.map((row: any) => bookingRecord(row, `on ${row.next_date}`));
      return { data, blocks: records('Upcoming bookings', items, data.total) };
    },
  },

  list_ads: {
    description:
      'Company advertisements by state (ACTIVE includes scheduled, DEACTIVE is switched off by the ' +
      'company, BLOCKED is suspended by an admin), with the suspension reason. Can be ' +
      'limited to one company.',
    properties: {
      state: choice(Object.keys(AD_STATES), 'Only advertisements in this state.'),
      company_id: text('Company account id: only its advertisements.'),
      limit,
    },
    async run(client, args) {
      const data = await query(client, 'assistant_ads', {
        p_state: args.state ?? null,
        p_limit: args.limit ?? 5,
        p_company_id: args.company_id ?? null,
      });
      const items = data.items.map((row: any) => ({
        title: row.title,
        subtitle: [
          row.company_name,
          AD_STATES[row.state],
          `${row.start_date} to ${row.end_date}`,
          row.suspension_reason,
        ].filter(Boolean).join(' · '),
        destination: { page: 'ads' as Page, status: row.state },
      }));
      return {
        data,
        blocks: records(
          'Advertisements',
          items,
          data.total,
          // The listing cannot be filtered by company, so no "see all" for one.
          args.company_id ? undefined : { page: 'ads', status: args.state as string },
        ),
      };
    },
  },

  get_policy_content: {
    description:
      'The published text of a policy page, as customers, bodyguards and companies read it. ' +
      'Always use this before saying what a policy contains or does not contain.',
    properties: {
      page: choice(Object.keys(POLICIES), 'Which policy page.'),
      role: choice(POLICY_ROLES, 'Only this audience. Omit for all three.'),
    },
    required: ['page'],
    async run(client, args) {
      const page = args.page as string;
      const data = await query(client, 'assistant_policy_content', {
        p_page: page,
        p_role: args.role ?? null,
      });
      const roles = args.role ? [args.role as string] : POLICY_ROLES;
      const published = new Map<string, any>(
        data.items
          .map((row: any) => [row.role, { ...row, text: plainText(row.content_html ?? '') }])
          .filter(([, row]: [string, any]) => row.text !== ''),
      );

      // Audiences often share one text; send it once.
      const texts = new Map<string, string[]>();
      for (const [role, row] of published) {
        texts.set(row.text, [...(texts.get(row.text) ?? []), role]);
      }

      return {
        data: {
          page: POLICIES[page],
          versions: [...texts].map(([content, audiences]) => ({
            audiences,
            text: content.slice(0, POLICY_TEXT_LIMIT),
            truncated: content.length > POLICY_TEXT_LIMIT,
          })),
          not_published_for: roles.filter((role) => !published.has(role)),
        },
        blocks: records(
          POLICIES[page],
          roles.map((role) => {
            const row = published.get(role);
            return {
              title: KINDS[role],
              subtitle: !row
                ? 'Not published'
                : row.last_published_at
                ? `Updated ${day(row.last_published_at)}`
                : 'Published',
              destination: { page: 'content' as Page, status: page },
            };
          }),
          roles.length,
        ),
      };
    },
  },

  get_admin_guide: {
    description:
      'How the admin panel works: how to do something and what happens then. Use for "how ' +
      'do I" and "what happens if" questions instead of answering from general knowledge.',
    properties: { topic: choice(Object.keys(GUIDE), 'Subject.') },
    required: ['topic'],
    async run(_client, args) {
      const topic: GuideTopic = GUIDE[args.topic as keyof typeof GUIDE];
      return {
        data: topic,
        blocks: topic.page
          ? [{ type: 'link', title: PAGES[topic.page], destination: { page: topic.page } }]
          : [],
      };
    },
  },

  open_page: {
    description:
      'Offer a button that opens an admin page. Use when the admin asks where something is ' +
      'or has to do something themselves (approve, reject, block, edit, delete).',
    properties: {
      page: choice(Object.keys(PAGES), 'Page to offer.'),
      reason: text('One short line saying what to do there.'),
      policy: choice(Object.keys(POLICIES), 'With page "content": which policy page to open.'),
    },
    required: ['page'],
    async run(_client, args) {
      const page = args.page as Page;
      const policy = page === 'content' ? (args.policy as string | undefined) : undefined;
      const title = policy ? POLICIES[policy] : PAGES[page];
      return {
        data: { offered: title },
        blocks: [
          {
            type: 'link',
            title,
            description: args.reason as string | undefined,
            destination: { page, status: policy },
          },
        ],
      };
    },
  },

  get_transaction_stats: {
    description:
      'Platform transaction totals and admin earnings (commissions + registration fees) ' +
      'grouped by status and reason, optionally within a date range.',
    properties: { from, to },
    async run(client, args) {
      const data = await rpc(client, 'assistant_transaction_stats', {
        p_from: args.from ?? null,
        p_to: args.to ?? null,
      });
      const volume = (data?.volume_by_reason ?? {}) as Record<string, unknown>;
      const byStatus = (data?.by_status ?? {}) as Record<string, unknown>;
      return {
        data,
        blocks: [
          {
            type: 'stats',
            title: 'Transaction statistics',
            items: [
              {
                label: 'Admin earnings',
                value: money(data?.admin_earnings),
                destination: { page: 'transactions' },
              },
              {
                label: 'Booking payments',
                value: money(volume.booking_payment),
                destination: { page: 'transactions' },
              },
              {
                label: 'Booking refunds',
                value: money(volume.booking_refund),
                destination: { page: 'transactions' },
              },
              {
                label: 'Provider earnings',
                value: money(volume.booking_payout),
                destination: { page: 'transactions' },
              },
              {
                label: 'Registration fees',
                value: money(volume.registration_payment),
                destination: { page: 'transactions' },
              },
              {
                label: 'Completed / Failed',
                value: `${byStatus.completed ?? 0} / ${byStatus.failed ?? 0}`,
                destination: { page: 'transactions' },
              },
            ],
          },
        ],
      };
    },
  },

  list_transactions: {
    description:
      'List recent transactions, filtered by status, reason, user_id, booking_id, or date range.',
    properties: {
      status: choice(['completed', 'pending', 'failed', 'refunded'], 'Transaction status.'),
      reason: choice(
        [
          'booking_payment',
          'booking_refund',
          'booking_payout',
          'booking_commission',
          'promotion_payment',
          'promotion_refund',
          'membership_payment',
          'registration_payment',
          'withdrawal',
          'other',
        ],
        'Transaction reason.',
      ),
      user_id: text('Filter by user UUID.'),
      booking_id: text('Filter by booking UUID.'),
      from,
      to,
      limit,
    },
    async run(client, args) {
      const data = await rpc(client, 'assistant_transactions', {
        p_status: args.status ?? null,
        p_reason: args.reason ?? null,
        p_user_id: args.user_id ?? null,
        p_booking_id: args.booking_id ?? null,
        p_from: args.from ?? null,
        p_to: args.to ?? null,
        p_limit: args.limit ?? 5,
      });
      const rows = (data?.items ?? []) as Record<string, unknown>[];
      const items: RecordItem[] = rows.map((row) => {
        const sign = row.type === 'credit' ? '+' : '-';
        const refType = row.reference_type as string | undefined;
        const refId = row.reference_id as string | undefined;
        const dest: Destination =
          refType === 'booking' && refId
            ? { page: 'booking', id: refId }
            : { page: 'user', id: String(refType === 'registration' && refId ? refId : row.user_id) };
        return {
          title: `${sign}${money(row.amount)} · ${row.title}`,
          subtitle: `${row.user_name} · ${label(String(row.reason ?? 'other'))} · ${day(String(row.created_at))}`,
          badge: { kind: 'transaction_status', value: String(row.status) },
          destination: dest,
        };
      });
      return {
        data,
        blocks: records('Transactions', items, Number(data?.total ?? items.length), {
          page: 'transactions',
        }),
      };
    },
  },

  list_location_shares: {
    description:
      'Check live location sharing status and latest guard coordinates for bookings.',
    properties: {
      booking_id: text('Optional booking UUID.'),
      active_only: flag('When true (default), only approved and unexpired location shares.'),
      limit,
    },
    async run(client, args) {
      const data = await rpc(client, 'assistant_location_shares', {
        p_booking_id: args.booking_id ?? null,
        p_active_only: args.active_only ?? true,
        p_limit: args.limit ?? 5,
      });
      const rows = (data?.items ?? []) as Record<string, unknown>[];
      const items: RecordItem[] = rows.map((row) => {
        const coords =
          row.lat != null && row.lng != null
            ? `${Number(row.lat).toFixed(4)}, ${Number(row.lng).toFixed(4)}`
            : 'No coordinates yet';
        return {
          title: `${row.guard_name} · ${row.booking_number}`,
          subtitle: `${label(String(row.status))} · ${coords}`,
          destination: { page: 'booking', id: String(row.booking_id) },
        };
      });
      return {
        data,
        blocks: records('Live location shares', items, Number(data?.total ?? items.length), {
          page: 'bookings',
        }),
      };
    },
  },
};

/** Function declarations for the model request (JSON Schema parameters). */
export const toolDeclarations = Object.entries(tools).map(([name, tool]) => ({
  name,
  description: tool.description,
  parameters: {
    type: 'object',
    properties: tool.properties ?? {},
    required: tool.required ?? [],
  },
}));

/** Rejects arguments the declaration does not allow: the model can be wrong. */
function check(tool: Tool, args: Args): string | null {
  for (const name of tool.required ?? []) {
    if (args[name] === undefined || args[name] === null) return `Missing argument: ${name}`;
  }
  for (const [name, value] of Object.entries(args)) {
    const spec = (tool.properties ?? {})[name] as { type: string; enum?: string[] } | undefined;
    if (!spec) return `Unknown argument: ${name}`;
    if (value === null || value === undefined) continue;
    const valid = spec.type === 'integer' ? Number.isInteger(value) : typeof value === spec.type;
    if (!valid || (spec.enum && !spec.enum.includes(value as string))) {
      return `Invalid value for ${name}`;
    }
  }
  return null;
}

/**
 * Runs the tool the model asked for. A failure comes back as `data.error` so the
 * model can say it could not look something up instead of guessing.
 */
export async function runTool(client: RpcClient, name: string, args: Args = {}): Promise<ToolResult> {
  const tool = Object.hasOwn(tools, name) ? tools[name] : undefined;
  const problem = tool ? check(tool, args) : `Unknown tool: ${name}`;
  if (problem) return { data: { error: problem }, blocks: [] };

  try {
    return await tool!.run(client, args);
  } catch (error) {
    console.error(`[ask-guardup] ${name} failed`, error);
    return { data: { error: 'The lookup failed. No data is available.' }, blocks: [] };
  }
}
