// The Ask GuardUp flow: preset answer, otherwise Gemini, otherwise a default.

import type { Block } from './blocks.ts';
import { askGemini, type GeminiConfig, GeminiError, type Turn } from './gemini.ts';
import { answerFromPresets } from './intents.ts';
import type { RpcClient } from './tools.ts';

export interface Answer {
  text: string;
  blocks: Block[];
  source: 'preset' | 'gemini' | 'default';
}

const DEFAULT_TEXT =
  "Sorry, I couldn't answer that. Try asking about approvals, bookings, earnings, withdrawals, " +
  'reviews, reports or settings, or use the menu to find the page.';

/** Why there is no Gemini answer, as a warning card. */
const notice = (title: string, description: string, fixInSettings = false): Block => ({
  type: 'notice',
  title,
  description,
  ...(fixInSettings ? { destination: { page: 'assistant_settings' as const } } : {}),
});

const MISSING_KEY = notice(
  'Gemini API key is not set up',
  'Add a key in Settings to get answers to other questions.',
  true,
);

/** Our own lookup failed, so Gemini was never asked. */
const DATA_ERROR = notice("Couldn't load the data", 'Please try again in a moment.');

function noticeFor(error: unknown): Block {
  if (error instanceof GeminiError) {
    const { status, body } = error;
    if (status === 401 || status === 403 || (status === 400 && /api[ _]?key/i.test(body))) {
      return notice(
        'Gemini API key is not working',
        'Google rejected the saved key. Add a valid key in Settings.',
        true,
      );
    }
    if (status === 404) {
      return notice('Gemini model not found', 'Check the model name in Settings.', true);
    }
    // A prepaid balance at zero; waiting does not help.
    if (status === 402) {
      return notice(
        'Gemini credits used up',
        'The prepaid balance of your key is empty. Add credits in Google AI Studio.',
      );
    }
    if (status === 429) {
      return notice('Gemini limit reached', 'Wait a little, or check the quota of your key.');
    }
  }
  return notice('Gemini did not respond', 'Please try again in a moment.');
}

export async function answer(options: {
  client: RpcClient;
  message: string;
  history: Turn[];
  today: string;
  loadConfig: () => Promise<GeminiConfig | null>;
  /** The admin asked to redo a preset answer with Gemini. */
  skipPresets?: boolean;
  fetcher?: typeof fetch;
}): Promise<Answer> {
  const { client, message, today, loadConfig, skipPresets = false } = options;
  const fallback = (reason: Block): Answer => ({
    text: DEFAULT_TEXT,
    blocks: [reason],
    source: 'default',
  });

  const failed = (error: unknown, reason: Block) => {
    console.error('[ask-guardup] answering failed', error);
    return fallback(reason);
  };

  let config: GeminiConfig | null;
  try {
    if (!skipPresets) {
      const preset = await answerFromPresets(message, today, client);
      if (preset) return { ...preset, source: 'preset' };
    }
    config = await loadConfig();
  } catch (error) {
    return failed(error, DATA_ERROR);
  }
  if (!config) return fallback(MISSING_KEY);

  try {
    return { ...(await askGemini({ ...options, config })), source: 'gemini' };
  } catch (error) {
    return failed(error, noticeFor(error));
  }
}
