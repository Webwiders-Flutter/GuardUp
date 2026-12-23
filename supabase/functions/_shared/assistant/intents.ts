// Preset answers: questions Ask GuardUp can answer without calling Gemini.
//
// The matcher is deliberately strict. A preset only matches when it understands
// every word of the question; one unknown word ("why", "not", a name, ...) sends
// the question to Gemini instead. A wrong preset answer is worse than a slower
// one. See documentation/ask_guardup.md for how to add one.

import type { Block, Page } from './blocks.ts';
import { GUIDE } from './guide.ts';
import { POLICIES, type RpcClient, runTool } from './tools.ts';

export interface Reply {
  text: string;
  blocks: Block[];
}

interface Question {
  words: Set<string>;
  /** Set when the question names a period ("this week"). */
  from?: string;
  to?: string;
}

interface Intent {
  /** Each group needs at least one of its words in the question. */
  need: string[][];
  /** Other words the question may contain. */
  allow?: string[];
  /** Whether a period such as "today" is understood. */
  dates?: boolean;
  run(question: Question, client: RpcClient): Promise<Reply>;
}

// ── Understanding the question ──────────────────────────────────────────────

/** Words that never change the meaning. Do not add "not", "no" or "why". */
const FILLER = words(
  'a an the please me us of for in on is are was were there all our my you can i we do does ' +
    'show get give tell see view list what which who current right now so far have has with',
);

const SYNONYMS: Record<string, string> = {
  guard: 'bodyguard',
  guards: 'bodyguard',
  bodyguards: 'bodyguard',
  companies: 'company',
  agencies: 'company',
  customers: 'customer',
  clients: 'customer',
  users: 'user',
  accounts: 'account',
  bookings: 'booking',
  documents: 'document',
  docs: 'document',
  ads: 'ad',
  advertisement: 'ad',
  advertisements: 'ad',
  advertizment: 'ad',
  advertizments: 'ad',
  promotions: 'ad',
  promotion: 'ad',
  approvals: 'approval',
  applications: 'application',
  requests: 'request',
  tickets: 'request',
  withdrawals: 'withdrawal',
  withdraw: 'withdrawal',
  reviews: 'review',
  ratings: 'rating',
  refunds: 'refund',
  payments: 'payment',
  transactions: 'transaction',
  wallets: 'wallet',
  balances: 'balance',
  members: 'membership',
  member: 'membership',
  roles: 'role',
  'sub-admin': 'subadmin',
  'sub-admins': 'subadmin',
  subadmins: 'subadmin',
  admins: 'admin',
  earning: 'earnings',
  earned: 'earnings',
  earn: 'earnings',
  income: 'earnings',
  profit: 'earnings',
  notification: 'notifications',
  ticket: 'request',
  services: 'service',
  plans: 'plan',
  memberships: 'membership',
  fees: 'fee',
  settings: 'setting',
  statuses: 'status',
  statistics: 'stats',
  reports: 'report',
  complaint: 'report',
  complaints: 'report',
  types: 'type',
  canceled: 'cancelled',
  policies: 'policy',
  condition: 'conditions',
  term: 'terms',
  suspended: 'blocked',
  approved: 'active',
  deactivated: 'deactive',
  latest: 'recent',
  newest: 'recent',
};

function words(text: string): string[] {
  return text.split(' ');
}

const iso = (date: Date) => date.toISOString().slice(0, 10);

function addDays(date: Date, days: number): Date {
  const next = new Date(date);
  next.setUTCDate(next.getUTCDate() + days);
  return next;
}

/** Periods, longest phrase first. Weeks start on Monday. */
function period(text: string, today: string): { text: string; from?: string; to?: string } {
  const now = new Date(`${today}T00:00:00Z`);
  const monday = addDays(now, -((now.getUTCDay() + 6) % 7));
  const month = (offset: number) =>
    new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + offset, 1));
  const periods: [string, Date, Date][] = [
    ['last 30 days', addDays(now, -29), now],
    ['last 7 days', addDays(now, -6), now],
    ['this month', month(0), now],
    ['last month', month(-1), addDays(month(0), -1)],
    ['this week', monday, now],
    ['last week', addDays(monday, -7), addDays(monday, -1)],
    ['yesterday', addDays(now, -1), addDays(now, -1)],
    ['today', now, now],
  ];
  for (const [phrase, from, to] of periods) {
    const pattern = new RegExp(`\\b${phrase}\\b`);
    if (pattern.test(text)) {
      return { text: text.replace(pattern, ' '), from: iso(from), to: iso(to) };
    }
  }
  return { text };
}

// Letters of every script are kept: a dropped word could not stop a preset matching.
const normalise = (message: string) =>
  message.toLowerCase().replace(/[^\p{L}\p{M}\p{N}\- ]+/gu, ' ').replace(/\s+/g, ' ')
    .replace(/\bsub admin(s?)\b/g, 'sub-admin$1').trim();

function matches(intent: Intent, question: Question): boolean {
  if (question.from && !intent.dates) return false;
  if (!intent.need.every((group) => group.some((word) => question.words.has(word)))) return false;
  const known = new Set([...FILLER, ...intent.need.flat(), ...(intent.allow ?? [])]);
  return [...question.words].every((word) => known.has(word));
}

// ── Answers ─────────────────────────────────────────────────────────────────

/** Runs a tool and words the answer. A failed lookup is thrown, not worded. */
async function lookup(
  client: RpcClient,
  tool: string,
  args: Record<string, unknown>,
  text: (data: any) => string,
): Promise<Reply> {
  const result = await runTool(client, tool, args);
  const error = (result.data as { error?: string } | null)?.error;
  if (error) throw new Error(error);
  return { text: text(result.data), blocks: result.blocks };
}

const fixed = (text: string): Intent['run'] => () => Promise.resolve({ text, blocks: [] });

const guide = (topic: keyof typeof GUIDE): Intent['run'] => async (_question, client) => {
  const { blocks } = await runTool(client, 'get_admin_guide', { topic });
  return { text: GUIDE[topic].text, blocks };
};

const page = (name: Page, text: string): Intent['run'] => async (_question, client) => {
  const { blocks } = await runTool(client, 'open_page', { page: name });
  return { text, blocks };
};

const plural = (count: number, one: string, many = `${one}s`) =>
  `**${count}** ${count === 1 ? one : many}`;

const dollars = (value: number) =>
  `$${Number(value).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

const thereAre = (count: number, one: string) =>
  `There ${count === 1 ? 'is' : 'are'} ${plural(count, one)}`;

const total = (counts: { status: string; total: number }[]) =>
  counts.reduce((sum, c) => sum + c.total, 0);

const KIND_NAMES: Record<string, [string, string]> = {
  CUSTOMER: ['customer', 'customers'],
  GUARD: ['bodyguard', 'bodyguards'],
  COMPANY: ['company', 'companies'],
  COMPANY_GUARD: ['company bodyguard', 'company bodyguards'],
};

function kindOf(question: Question): string | undefined {
  const has = (word: string) => question.words.has(word);
  if (has('company') && has('bodyguard')) return 'COMPANY_GUARD';
  if (has('bodyguard')) return 'GUARD';
  if (has('company')) return 'COMPANY';
  if (has('customer')) return 'CUSTOMER';
  return undefined;
}

const BOOKING_STATUS_WORDS = words('pending confirmed completed cancelled rejected expired');

const bookingStatus = (question: Question) =>
  BOOKING_STATUS_WORDS.find((word) => question.words.has(word))?.toUpperCase();

/** The only one of [options] in the question; NotUnderstood when there are several. */
function oneOf(question: Question, options: string[]): string | undefined {
  const found = options.filter((word) => question.words.has(word));
  if (found.length > 1) throw new NotUnderstood();
  return found[0];
}

/** " from 2026-12-01 to 2026-12-23", or nothing without a period. */
const inPeriod = (question: Question, verb = '') =>
  question.from ? `${verb && ` ${verb}`} from ${question.from} to ${question.to}` : '';

const HOW = words('how when');

// Order matters: the first match wins.
const INTENTS: Intent[] = [
  {
    need: [words('hi hello hey help')],
    allow: words('there help how'),
    run: fixed(
      'I can look up accounts, approvals, documents, bookings, earnings, transactions, refunds, ' +
        'withdrawals, memberships, reviews, user reports, advertisements, support requests, ' +
        'sub-admins, platform settings and policy pages, explain how the admin panel works, and ' +
        'open the right page for you. I cannot change anything.',
    ),
  },
  {
    need: [HOW, words('approve'), words('bodyguard company application profile')],
    allow: words('to'),
    run: guide('approve'),
  },
  {
    need: [HOW, words('reject'), words('bodyguard company application profile document')],
    allow: words('to'),
    run: guide('reject'),
  },
  {
    need: [HOW, words('block unblock'), words('user account customer bodyguard company')],
    allow: words('to'),
    run: guide('block'),
  },
  {
    need: [words('how happens'), words('delete deleting deletion deleted'),
      words('user account customer bodyguard company')],
    allow: words('to when if'),
    run: guide('delete_account'),
  },
  {
    need: [words('how'), words('feature featured'), words('bodyguard company')],
    allow: words('to mark make remove as'),
    run: guide('featured'),
  },
  {
    need: [words('how'), words('block suspend restore'), words('ad')],
    allow: words('to'),
    run: guide('ads'),
  },
  {
    need: [words('how'), words('cancel confirm reject'), words('booking')],
    allow: words('to'),
    run: guide('bookings'),
  },
  {
    need: [words('how'), words('handle review close dismiss resolve reopen'), words('report')],
    allow: words('to user'),
    run: guide('reports'),
  },
  {
    need: [words('how'), words('approve accept reject process handle pay work'), words('withdrawal')],
    allow: words('to request bodyguard company'),
    run: guide('withdrawals'),
  },
  {
    need: [words('how'), words('refund')],
    allow: words('to work happen booking customer payment'),
    run: guide('refunds'),
  },
  {
    need: [words('how'), words('membership'), words('work upgrade renew')],
    allow: words('to plan customer'),
    run: guide('memberships'),
  },
  {
    need: [words('how'), words('review rating'), words('work')],
    allow: words('customer bodyguard company and'),
    run: guide('reviews'),
  },
  {
    need: [words('how'), words('add create invite remove delete deactivate edit change'),
      words('subadmin role')],
    allow: words('to admin new'),
    run: guide('admin_team'),
  },
  {
    need: [words('attention')],
    allow: words('needs need requires require anything'),
    dates: true,
    run: (question, client) => {
      // The counts are as of now, so only "today" fits.
      if (question.from !== question.to) throw new NotUnderstood();
      return lookup(client, 'get_attention_items', {}, (data) => {
        const waiting = data.pending_approvals + data.resubmitted_documents + data.open_reports +
          data.pending_withdrawals + data.open_support_requests + data.missing_refunds;
        return waiting === 0
          ? 'Nothing is waiting for you.'
          : `${plural(waiting, 'item')} waiting for you.`;
      });
    },
  },
  {
    need: [words('withdrawal')],
    // "approved" is read as "active", see SYNONYMS.
    allow: words(
      'how many count number total any recent new request pending completed active rejected waiting',
    ),
    dates: true,
    run: (question, client) => {
      const word = oneOf(question, words('pending waiting completed active rejected'));
      const status = word === 'waiting' ? 'pending' : word === 'active' ? 'completed' : word;
      const args = { status, from: question.from, to: question.to };
      return lookup(client, 'list_withdrawals', args, (data) => {
        const name = status ? `${status} withdrawal request` : 'withdrawal request';
        return data.total === 0
          ? `There are no ${name}s${inPeriod(question)}.`
          : `${thereAre(data.total, name)}${inPeriod(question)}.`;
      });
    },
  },
  {
    need: [words('wallet')],
    allow: words('balance total bodyguard company how much'),
    run: (question, client) => {
      // Bodyguards and companies are listed together, so a kind would be ignored.
      if (kindOf(question)) throw new NotUnderstood();
      return lookup(client, 'get_wallet_balances', {}, (data) =>
        `Bodyguards and companies have **${dollars(data.total_balance)}** in their wallets.`);
    },
  },
  {
    need: [words('missing'), words('refund')],
    allow: words('any booking how many'),
    run: (_q, client) =>
      lookup(client, 'list_missing_refunds', {}, (data) =>
        data.total === 0
          ? 'No refund is missing.'
          : `${plural(data.total, 'booking')} should have been refunded but ` +
            `${data.total === 1 ? 'was' : 'were'} not.`),
  },
  {
    need: [words('refund')],
    allow: words('recent how many count number total any booking'),
    dates: true,
    run: (question, client) => {
      const args = { reason: 'booking_refund', from: question.from, to: question.to };
      return lookup(client, 'list_transactions', args, (data) =>
        data.total === 0
          ? `There are no refunds${inPeriod(question)}.`
          : `${thereAre(data.total, 'refund')}${inPeriod(question)}.`);
    },
  },
  {
    need: [words('transaction payment')],
    allow: words('recent failed any'),
    dates: true,
    run: (question, client) => {
      const status = oneOf(question, ['failed']);
      const args = { status, from: question.from, to: question.to };
      return lookup(client, 'list_transactions', args, (data) =>
        data.total === 0
          ? `There are no ${status ? `${status} ` : ''}transactions${inPeriod(question)}.`
          : `${thereAre(data.total, `${status ? `${status} ` : ''}transaction`)}` +
            `${inPeriod(question)}.`);
    },
  },
  {
    need: [words('transaction payment'), words('stats overview summary total many count number')],
    allow: words('how'),
    dates: true,
    run: (question, client) =>
      lookup(client, 'get_transaction_stats', { from: question.from, to: question.to }, (data) =>
        `${thereAre(data.total_count, 'transaction')}${inPeriod(question)}.`),
  },
  {
    need: [words('revenue earnings')],
    allow: words('total platform admin how much summary stats overview did'),
    dates: true,
    run: (question, client) =>
      lookup(client, 'get_revenue_summary', { from: question.from, to: question.to }, (data) =>
        `The platform earned **${dollars(data.platform_earnings)}**${inPeriod(question)}.`),
  },
  {
    need: [words('rated'), words('bodyguard company')],
    allow: words('top best highest lowest worst'),
    dates: true,
    run: (question, client) => {
      const kind = kindOf(question)!;
      if (kind === 'COMPANY_GUARD') throw new NotUnderstood();
      const order = oneOf(question, words('top best highest lowest worst')) ?? 'best';
      const lowest = order === 'lowest' || order === 'worst';
      const args = {
        kind,
        by: lowest ? 'LOWEST_RATING' : 'RATING',
        from: question.from,
        to: question.to,
      };
      return lookup(client, 'get_top_accounts', args, (data) =>
        data.items.length === 0
          ? 'There are no reviews for that yet.'
          : `The ${lowest ? 'lowest' : 'highest'} rated ${KIND_NAMES[kind][1]}.`);
    },
  },
  {
    need: [words('review rating')],
    allow: words(
      'recent new any bad low negative customer how many count number total average stats overview summary',
    ),
    dates: true,
    run: (question, client) => {
      const range = { from: question.from, to: question.to };
      const bad = ['bad', 'low', 'negative'].some((word) => question.words.has(word));
      if (bad || question.words.has('recent') || question.words.has('new')) {
        const args = { ...range, max_rating: bad ? 2 : undefined };
        return lookup(client, 'list_reviews', args, (data) => {
          const name = bad ? 'review with 1 or 2 stars' : 'review';
          const names = bad ? 'reviews with 1 or 2 stars' : 'reviews';
          return data.total === 0
            ? `There are no ${names}${inPeriod(question)}.`
            : `There ${data.total === 1 ? 'is' : 'are'} ${plural(data.total, name, names)}` +
              `${inPeriod(question)}.`;
        });
      }
      return lookup(client, 'get_review_stats', range, (data) =>
        data.total === 0
          ? `There are no reviews${inPeriod(question)}.`
          : `${thereAre(data.total, 'review')}${inPeriod(question)}, **${data.average}/5** on average.`);
    },
  },
  {
    need: [words('membership'), words('expiring')],
    allow: words('soon customer'),
    run: (_q, client) =>
      lookup(client, 'list_memberships', { state: 'EXPIRING' }, (data) =>
        data.total === 0
          ? 'No membership ends within 7 days.'
          : `${plural(data.total, 'membership')} ending within 7 days.`),
  },
  {
    need: [words('membership')],
    allow: words('active how many count number total stats overview summary customer'),
    run: (_q, client) =>
      lookup(client, 'get_membership_stats', {}, (data) =>
        `${thereAre(data.active, 'active membership')}.`),
  },
  {
    need: [words('subadmin role')],
    allow: words('admin how many count number all'),
    run: (_q, client) =>
      lookup(client, 'get_admin_team', {}, (data) =>
        `${thereAre(data.sub_admins.length, 'sub-admin')} and ` +
        `${plural(data.roles.length, 'admin role')}.`),
  },
  {
    need: [words('report')],
    allow: words(
      'how many count number any exist exists regarding about related booking user pending ' +
        'dismissed recent new',
    ),
    run: (question, client) => {
      const status = ['pending', 'dismissed'].find((word) => question.words.has(word));
      const args = { status: status?.toUpperCase() };
      return lookup(client, 'list_reports', args, (data) => {
        const name = status ? `${status} user report` : 'user report';
        return data.total === 0
          ? `There are no ${name}s.`
          : `${thereAre(data.total, name)}.`;
      });
    },
  },
  {
    need: [words('status'), words('mean meaning explain')],
    allow: words('user account'),
    run: guide('statuses'),
  },
  // Opening a policy page. Questions about what a policy says go to Gemini,
  // which reads the text.
  ...(
    [
      ['TERMS', [words('terms')], 'conditions and'],
      ['PRIVACY_POLICY', [words('privacy')], 'policy'],
      ['DELETE_ACCOUNT', [words('delete deletion'), words('policy page')], 'account'],
      ['ABOUT_US', [words('about'), words('us')], 'page'],
    ] as [string, string[][], string][]
  ).map(([policy, need, allow]): Intent => ({
    need,
    allow: [...words('where open go find to page edit change update'), ...words(allow)],
    run: async (question, client) => {
      // These ask about the content, which a link does not answer.
      if (words('what which does tell have has').some((word) => question.words.has(word))) {
        throw new NotUnderstood();
      }
      const { blocks } = await runTool(client, 'open_page', { page: 'content', policy });
      return {
        text: `Read or edit the **${POLICIES[policy]}** in Policies & Content. ` +
          'Each audience has its own version.',
        blocks,
      };
    },
  })),
  {
    need: [words('where change edit set update'), words('commission tax fee')],
    allow: words('how to platform admin'),
    run: page('settings', 'Change this in **Settings**, under Fees & Taxes.'),
  },
  {
    need: [words('commission tax fee setting')],
    allow: words('platform admin percentage much how rate ad bodyguard company'),
    run: (_q, client) =>
      lookup(client, 'get_platform_settings', {}, () => 'These are the current settings.'),
  },
  {
    need: [words('expired expiring resubmitted rejected'), words('document')],
    allow: words('how many soon bodyguard company need needs review'),
    run: (question, client) => {
      const issue = ['expiring', 'resubmitted', 'rejected', 'expired']
        .find((word) => question.words.has(word))!;
      // The list covers every account type, so a kind in the question would be ignored.
      if (kindOf(question)) throw new NotUnderstood();
      return lookup(client, 'list_document_issues', { issue: issue.toUpperCase() }, (data) =>
        data.total === 0
          ? `There are no ${issue} documents.`
          : `${thereAre(data.total, `${issue} document`)}.`);
    },
  },
  {
    need: [words('upcoming scheduled'), words('booking')],
    allow: words('next days'),
    run: (_q, client) =>
      lookup(client, 'list_upcoming_bookings', {}, (data) =>
        data.total === 0
          ? 'No bookings are scheduled in the next 7 days.'
          : `${plural(data.total, 'booking')} scheduled in the next 7 days.`),
  },
  {
    need: [words('blocked rejected active deleted incomplete'),
      words('user account customer bodyguard company')],
    allow: words('how many count number'),
    run: (question, client) => {
      const status = ['blocked', 'rejected', 'active', 'deleted', 'incomplete']
        .filter((word) => question.words.has(word));
      if (status.length !== 1) throw new NotUnderstood();
      const kind = kindOf(question);
      return lookup(client, 'list_accounts', { kind, status: status[0].toUpperCase() }, (data) => {
        const [one, many] = kind ? KIND_NAMES[kind] : ['account', 'accounts'];
        const name = status[0] === 'active' ? 'approved' : status[0];
        return data.total === 0
          ? `There are no ${name} ${many}.`
          : `${plural(data.total, `${name} ${one}`, `${name} ${many}`)}.`;
      });
    },
  },
  {
    need: [words('featured'), words('bodyguard company')],
    allow: words('how many count number'),
    run: (question, client) => {
      const kind = kindOf(question)!;
      return lookup(client, 'list_accounts', { kind, featured: true }, (data) => {
        const [one, many] = KIND_NAMES[kind];
        return data.total === 0
          ? `There are no featured ${many}.`
          : `${plural(data.total, `featured ${one}`, `featured ${many}`)}.`;
      });
    },
  },
  {
    need: [words('top best'), words('customer bodyguard company')],
    allow: words('booking by most'),
    dates: true,
    run: (question, client) => {
      const kind = kindOf(question)!;
      // Company bodyguards are ranked together with the other bodyguards.
      if (kind === 'COMPANY_GUARD') throw new NotUnderstood();
      const args = { kind, from: question.from, to: question.to };
      return lookup(client, 'get_top_accounts', args, (data) =>
        data.items.length === 0
          ? 'There are no accepted bookings for that yet.'
          : `Ranked by accepted bookings (confirmed or completed): the top ${KIND_NAMES[kind][1]}.`);
    },
  },
  {
    need: [words('blocked deactive expired'), words('ad')],
    allow: words('how many count number'),
    run: (question, client) => {
      const state = question.words.has('blocked')
        ? 'BLOCKED'
        : question.words.has('expired') ? 'EXPIRED' : 'DEACTIVE';
      const name = { BLOCKED: 'suspended', EXPIRED: 'expired', DEACTIVE: 'deactivated' }[state];
      return lookup(client, 'list_ads', { state }, (data) =>
        data.total === 0
          ? `There are no ${name} advertisements.`
          : `${thereAre(data.total, `${name} advertisement`)}.`);
    },
  },
  {
    need: [words('booking'), words('stats overview summary many count number total revenue')],
    allow: [...words('how value'), ...BOOKING_STATUS_WORDS],
    dates: true,
    run: (question, client) => {
      const status = bookingStatus(question);
      const range = { from: question.from, to: question.to };
      return lookup(client, 'get_booking_stats', range, (data) => {
        const counts = status ? data.counts.filter((c: any) => c.status === status) : data.counts;
        const name = status ? `${status.toLowerCase()} booking` : 'booking';
        const when = question.from ? ` made from ${question.from} to ${question.to}` : '';
        return `${plural(total(counts), name)}${when}.`;
      });
    },
  },
  {
    need: [words('booking')],
    allow: [...words('recent'), ...BOOKING_STATUS_WORDS],
    run: (question, client) =>
      lookup(client, 'list_bookings', { status: bookingStatus(question) }, (data) =>
        data.total === 0 ? 'There are no matching bookings.' : 'Here are the latest bookings.'),
  },
  {
    need: [words('pending waiting approval')],
    allow: words('how many count number bodyguard company application review awaiting'),
    run: (question, client) => {
      const kind = kindOf(question);
      return lookup(client, 'list_pending_approvals', { kind }, (data) =>
        data.total === 0
          ? 'Nothing is waiting for approval.'
          : `${plural(data.total, 'application')} waiting for approval.`);
    },
  },
  {
    need: [words('ad')],
    allow: words('stats overview summary how many count active ending soon company'),
    run: (_q, client) =>
      lookup(client, 'get_ad_overview', {}, (data) =>
        `${thereAre(total(data.counts), 'advertisement')} in total.`),
  },
  {
    need: [words('support contact'), words('request open pending unresolved')],
    allow: words('how many count'),
    run: (_q, client) =>
      lookup(client, 'get_support_requests', {}, (data) =>
        data.oldest_open.length === 0
          ? 'There are no open support requests.'
          : 'Here are the oldest open support requests.'),
  },
  {
    need: [words('overview summary stats')],
    allow: words('platform user account dashboard'),
    run: (_q, client) =>
      lookup(client, 'get_user_counts', {}, () => 'Here is the platform at a glance.'),
  },
  {
    need: [words('many count number total'), words('user account customer bodyguard company')],
    allow: words('how registered new'),
    dates: true,
    run: (question, client) => {
      const kind = kindOf(question);
      const range = { from: question.from, to: question.to };
      return lookup(client, 'get_user_counts', range, (data) => {
        const counts = data.counts.filter(
          (c: any) => (!kind || c.kind === kind) && !['INCOMPLETE', 'DELETED'].includes(c.status),
        );
        const [one, many] = kind ? KIND_NAMES[kind] : ['account', 'accounts'];
        const when = question.from ? ` registered from ${question.from} to ${question.to}` : '';
        return `${plural(total(counts), one, many)}${when}.`;
      });
    },
  },
  ...(
    [
      ['sub_admins', 'subadmin', 'Sub Admins'],
      ['admin_roles', 'role', 'Admin Roles'],
      ['withdrawals', 'withdrawal', 'Withdrawals'],
      ['transactions', 'transaction payment refund', 'Transactions'],
      ['bookings', 'booking', 'Bookings'],
      ['ads', 'ad', 'Advertisements'],
      ['notifications', 'notifications', 'Notifications'],
      ['settings', 'setting', 'Settings'],
      ['services', 'service', 'Services'],
      ['reports', 'report', 'Reports'],
      ['document_types', 'type', 'Document Types'],
      ['membership_plans', 'plan membership', 'Membership Plans'],
      ['help_support', 'support', 'Help & Support'],
      ['content', 'policy content', 'Policies & Content'],
      ['dashboard', 'dashboard', 'Dashboard'],
      ['bodyguards', 'bodyguard', 'Bodyguards'],
      ['companies', 'company', 'Companies'],
      ['customers', 'customer', 'Customers'],
    ] as [Page, string, string][]
  ).map(([name, keywords, title]): Intent => ({
    need: [words('where open go find'), words(keywords)],
    allow: words('to page screen manage document membership policy admin'),
    run: page(name, `You'll find it on the **${title}** page.`),
  })),
];

/** Thrown by an intent that matched the words but cannot answer faithfully. */
class NotUnderstood extends Error {}

async function special(message: string, client: RpcClient): Promise<Reply | null> {
  const booking = message.match(/^\s*(?:show |find |open )?(?:booking )?#?(bk-[a-z0-9]{4,})\s*\??$/i);
  if (booking) {
    const found = await runTool(client, 'get_booking_details', { booking_number: booking[1] });
    // Not a full number, or the lookup failed: Gemini can search for it.
    return found.blocks.length > 0
      ? { text: 'Here is that booking.', blocks: found.blocks }
      : null;
  }

  const withdrawal = message.match(
    /^\s*(?:show |find |open )?(?:withdrawal )?#?(wd\d{3,})\s*\??$/i,
  );
  if (withdrawal) {
    const args = { request_number: withdrawal[1] };
    const reply = await lookup(client, 'list_withdrawals', args, () => 'Here is that withdrawal.');
    return reply.blocks.length > 0 ? reply : null;
  }

  // "find <name>" / "search <email>": a short search term only.
  const search = message.match(/^\s*(?:find|search|look ?up)(?: for)?\s+([\p{L}0-9 .'@_-]{2,60}?)\s*\??$/iu);
  if (search && search[1].split(/\s+/).length <= 3 && !/\b(why|how|who|what|all|the)\b/i.test(search[1])) {
    const reply = await lookup(client, 'search_accounts', { query: search[1] }, (data) =>
      `I found ${plural(data.total, 'matching account')}.`);
    // Nothing found may mean it was not a name; let Gemini read the question.
    return reply.blocks.length > 0 ? reply : null;
  }
  return null;
}

/**
 * Answers [message] from the presets, or returns null when none understands it.
 * Throws when a preset matched but its lookup failed.
 */
export async function answerFromPresets(
  message: string,
  today: string,
  client: RpcClient,
): Promise<Reply | null> {
  const range = period(normalise(message), today);
  const question: Question = {
    words: new Set(
      range.text.split(' ').filter(Boolean).map((word) =>
        Object.hasOwn(SYNONYMS, word) ? SYNONYMS[word] : word),
    ),
    from: range.from,
    to: range.to,
  };

  const intent = INTENTS.find((candidate) => matches(candidate, question));
  if (!intent) return special(message, client);

  try {
    return await intent.run(question, client);
  } catch (error) {
    if (error instanceof NotUnderstood) return null;
    throw error;
  }
}
