import { FinishReason, GoogleGenAI, ThinkingLevel } from '@google/genai';
import { GENRES, type CandidateEvent, type Genre } from './types.ts';

// 本文がこれより長いページは抽出しない。切り詰めると会期などを取りこぼすため、記録して運営に任せる。
export const MAX_PAGE_CHARS = 100_000;

const SYSTEM_PROMPT = `あなたは施設の公式サイトから、週末に出かける先として提案できるイベントを取り出す担当です。
取り出した内容は運営が確認し、ユーザーへの提案に使います。間違った日付は「行ったら終わっていた」につながるので、確かでない項目は推測で埋めずに null にしてください。

- 会期が決まっていて、一般の人が訪れられる展示・催し・ワークショップ・ライブ・公演・試合などだけを取り出す。常設展、会期未定のもの、終わったもの、関係者向けのものは含めない
- 日付は YYYY-MM-DD。年が書かれていなければ、今日の日付から最も自然な年を選ぶ
- 1日だけの催しは、開始日と終了日を同じ日にする
- closed_dates には会期中の休館日・休演日を、日付が特定できる分だけ入れる
- hours_text と price_text はページの表記をそのまま写す
- price_yen は大人1人の代表的な料金。無料なら 0、分からなければ null
- genre は次から最も近いものを1つ: cafe（カフェ）, food（食・ご飯）, art（アート・展示）, nature（自然・公園）, shopping（買い物）, workshop（体験・ワークショップ）, music（ライブ・コンサート）, stage（観劇: 演劇・ミュージカル・バレエ・オペラ・歌舞伎・能・落語・お笑い）, festival（祭り・マルシェ: 広場の催し・縁日・マーケット・フェス）, sports（スポーツ観戦）
- cancelled は、中止・延期の告知があるときだけ true
- evidence には、タイトルと会期の根拠にした部分を、ページの本文からそのまま（言い換えずに）短く引用する
- 該当するイベントがなければ events を空にする`;

const nullable = (type: string) => ({ type: [type, 'null'] });

const OUTPUT_SCHEMA = {
  type: 'object',
  properties: {
    events: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          title: { type: 'string' },
          starts_on: { type: 'string' },
          ends_on: { type: 'string' },
          closed_dates: { type: 'array', items: { type: 'string' } },
          hours_text: nullable('string'),
          price_text: nullable('string'),
          price_yen: nullable('integer'),
          genre: { type: 'string', enum: [...GENRES] },
          requires_reservation: nullable('boolean'),
          ticket_url: nullable('string'),
          cancelled: { type: 'boolean' },
          evidence: {
            type: 'object',
            properties: {
              title: { type: 'string' },
              period: { type: 'string' },
            },
            required: ['title', 'period'],
            additionalProperties: false,
          },
        },
        required: [
          'title',
          'starts_on',
          'ends_on',
          'closed_dates',
          'hours_text',
          'price_text',
          'price_yen',
          'genre',
          'requires_reservation',
          'ticket_url',
          'cancelled',
          'evidence',
        ],
        additionalProperties: false,
      },
    },
  },
  required: ['events'],
  additionalProperties: false,
} as const;

interface ExtractedEvent {
  title: string;
  starts_on: string;
  ends_on: string;
  closed_dates: string[];
  hours_text: string | null;
  price_text: string | null;
  price_yen: number | null;
  genre: Genre;
  requires_reservation: boolean | null;
  ticket_url: string | null;
  cancelled: boolean;
  evidence: { title: string; period: string };
}

export class ExtractionError extends Error {}

/** Gemini の呼び出しのうち、使うところだけ (テストで差し替える)。 */
export interface GenerateClient {
  models: Pick<GoogleGenAI['models'], 'generateContent'>;
}

/**
 * JSON-LD のないページから、Vertex AI の Gemini でイベントを取り出す。
 * 認証は Firestore と同じサービスアカウント (GOOGLE_APPLICATION_CREDENTIALS)。ロール「Agent Platform ユーザー」(roles/aiplatform.user) が要る。
 */
export class EventExtractor {
  private readonly client: GenerateClient;
  private readonly model: string;

  constructor(model: string, client: GenerateClient) {
    this.client = client;
    this.model = model;
  }

  /** Vertex AI につなぐ。location の global は、混んでいないリージョンに回してくれる。 */
  static vertex(model: string, project: string, location = 'global'): EventExtractor {
    return new EventExtractor(model, new GoogleGenAI({ vertexai: true, project, location }));
  }

  async extract(page: { url: string; text: string; venueName: string; today: string }): Promise<CandidateEvent[]> {
    if (page.text.length > MAX_PAGE_CHARS) {
      throw new ExtractionError(`本文が長すぎる（${page.text.length} 文字）`);
    }

    const response = await this.client.models.generateContent({
      model: this.model,
      contents: `今日の日付: ${page.today}\n会場: ${page.venueName}\nURL: ${page.url}\n\n<page>\n${page.text}\n</page>`,
      config: {
        systemInstruction: SYSTEM_PROMPT,
        responseMimeType: 'application/json',
        responseJsonSchema: OUTPUT_SCHEMA,
        maxOutputTokens: 16000,
        temperature: 0,
        // 考える量は少なめ (出力の料金の多くが考える途中の分だった。書き写して形をそろえる仕事なので、深く考えなくてよい。2026-12-10)
        thinkingConfig: { thinkingLevel: ThinkingLevel.LOW },
      },
    });

    if (response.promptFeedback?.blockReason) {
      throw new ExtractionError(`抽出を断られた（${response.promptFeedback.blockReason}）`);
    }
    const finish = response.candidates?.[0]?.finishReason;
    if (finish === FinishReason.MAX_TOKENS) {
      throw new ExtractionError('出力が上限で切れた');
    }
    if (finish !== undefined && finish !== FinishReason.STOP) {
      throw new ExtractionError(`抽出を断られた（${finish}）`);
    }
    const text = response.text ?? '';
    let parsed: { events: ExtractedEvent[] };
    try {
      parsed = JSON.parse(text) as { events: ExtractedEvent[] };
    } catch {
      throw new ExtractionError('出力が JSON として読めない');
    }

    return parsed.events.map((e) => ({
      title: e.title.trim(),
      startsOn: e.starts_on,
      endsOn: e.ends_on,
      closedDates: e.closed_dates,
      hoursText: e.hours_text,
      priceText: e.price_text,
      priceYen: e.price_yen,
      genre: e.genre,
      requiresReservation: e.requires_reservation,
      ticketUrl: e.ticket_url,
      cancelled: e.cancelled,
      evidence: e.evidence,
      via: 'ai',
    }));
  }
}
