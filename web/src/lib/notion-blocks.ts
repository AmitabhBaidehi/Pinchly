import type { NoteRecord, NoteSchema } from './types';

type NotionRichText = {
  type: 'text';
  text: { content: string; link?: { url: string } };
  annotations?: { bold?: boolean };
};

export type NotionBlock = Record<string, unknown>;

const MAX_TEXT = 1900;

function isHttpUrl(raw?: string | null): boolean {
  return Boolean(raw && /^https?:\/\//i.test(raw.trim()));
}

/**
 * Parses **bold**, [label](https://...), and bare URLs into native Notion rich_text.
 * Strips stray markdown characters so no raw "**" or "[label](url)" appears in Notion.
 */
export function parseRichText(input: string): NotionRichText[] {
  const text = input.replace(/^#+\s+/, '').trim();
  if (!text) return [{ type: 'text', text: { content: '' } }];

  const tokens: NotionRichText[] = [];
  const pattern = /(\*\*[^*]+\*\*|\[[^\]]+\]\(https?:\/\/[^)]+\)|https?:\/\/[^\s)<>]+)/g;
  let lastIndex = 0;

  for (const match of text.matchAll(pattern)) {
    const idx = match.index ?? 0;
    if (idx > lastIndex) {
      const plain = text.slice(lastIndex, idx);
      tokens.push({ type: 'text', text: { content: plain.slice(0, MAX_TEXT) } });
    }
    const token = match[0];

    if (token.startsWith('**') && token.endsWith('**')) {
      tokens.push({
        type: 'text',
        text: { content: token.slice(2, -2).slice(0, MAX_TEXT) },
        annotations: { bold: true },
      });
    } else if (token.startsWith('[')) {
      const linkMatch = token.match(/^\[([^\]]+)\]\((https?:\/\/[^)]+)\)$/);
      if (linkMatch) {
        tokens.push({
          type: 'text',
          text: { content: linkMatch[1].slice(0, MAX_TEXT), link: { url: linkMatch[2] } },
        });
      }
    } else if (isHttpUrl(token)) {
      const cleanUrl = token.replace(/[.,;:!?]+$/, '');
      tokens.push({
        type: 'text',
        text: { content: cleanUrl.slice(0, MAX_TEXT), link: { url: cleanUrl } },
      });
    }

    lastIndex = idx + token.length;
  }

  if (lastIndex < text.length) {
    tokens.push({ type: 'text', text: { content: text.slice(lastIndex).slice(0, MAX_TEXT) } });
  }

  return tokens.length > 0 ? tokens : [{ type: 'text', text: { content: text.slice(0, MAX_TEXT) } }];
}

function heading(level: 1 | 2 | 3, text: string): NotionBlock {
  const key = `heading_${level}`;
  return {
    object: 'block',
    type: key,
    [key]: { rich_text: parseRichText(text) },
  };
}

function paragraph(text: string): NotionBlock {
  return {
    object: 'block',
    type: 'paragraph',
    paragraph: { rich_text: parseRichText(text) },
  };
}

function bullet(text: string): NotionBlock {
  return {
    object: 'block',
    type: 'bulleted_list_item',
    bulleted_list_item: { rich_text: parseRichText(text) },
  };
}

function numbered(text: string): NotionBlock {
  return {
    object: 'block',
    type: 'numbered_list_item',
    numbered_list_item: { rich_text: parseRichText(text) },
  };
}

function todo(text: string, checked = false): NotionBlock {
  return {
    object: 'block',
    type: 'to_do',
    to_do: { rich_text: parseRichText(text), checked },
  };
}

function callout(richText: NotionRichText[], emoji: string, color: string): NotionBlock {
  return {
    object: 'block',
    type: 'callout',
    callout: {
      icon: { type: 'emoji', emoji },
      color,
      rich_text: richText,
    },
  };
}

function divider(): NotionBlock {
  return { object: 'block', type: 'divider', divider: {} };
}

function codeBlock(content: string, language = 'plain text'): NotionBlock {
  const chunks: NotionRichText[] = [];
  const text = content.trim();
  for (let i = 0; i < text.length; i += MAX_TEXT) {
    chunks.push({ type: 'text', text: { content: text.slice(i, i + MAX_TEXT) } });
  }
  return {
    object: 'block',
    type: 'code',
    code: {
      language,
      rich_text: chunks.length ? chunks : [{ type: 'text', text: { content: '' } }],
    },
  };
}

function buildPromptsAndResourcesBlocks(schema: NoteSchema): NotionBlock[] {
  const extra: NotionBlock[] = [];

  if (schema.prompts && schema.prompts.length > 0) {
    extra.push(divider());
    extra.push(heading(2, 'Prompts & Templates'));
    for (const p of schema.prompts) {
      if (!p.content?.trim()) continue;
      if (p.title?.trim()) extra.push(heading(3, p.title.trim()));
      extra.push(codeBlock(p.content, 'plain text'));
    }
  }

  if (schema.resources && schema.resources.length > 0) {
    extra.push(divider());
    extra.push(heading(2, 'Tools, Repos & Links'));
    for (const r of schema.resources) {
      if (!r.name?.trim()) continue;
      const parts: NotionRichText[] = [];
      if (isHttpUrl(r.url)) {
        parts.push({
          type: 'text',
          text: { content: r.name.slice(0, MAX_TEXT), link: { url: r.url.trim() } },
          annotations: { bold: true },
        });
      } else {
        parts.push({
          type: 'text',
          text: { content: r.name.slice(0, MAX_TEXT) },
          annotations: { bold: true },
        });
      }
      if (r.type?.trim()) {
        parts.push({ type: 'text', text: { content: ` (${r.type.trim()})` } });
      }
      if (r.note?.trim()) {
        parts.push({ type: 'text', text: { content: ` — ${r.note.trim().slice(0, MAX_TEXT)}` } });
      }
      extra.push({
        object: 'block',
        type: 'bulleted_list_item',
        bulleted_list_item: { rich_text: parts },
      });
    }
  }

  return extra;
}

function twoColumns(leftBlocks: NotionBlock[], rightBlocks: NotionBlock[]): NotionBlock {
  return {
    object: 'block',
    type: 'column_list',
    column_list: {
      children: [
        {
          object: 'block',
          type: 'column',
          column: { children: leftBlocks.length ? leftBlocks : [paragraph('—')] },
        },
        {
          object: 'block',
          type: 'column',
          column: { children: rightBlocks.length ? rightBlocks : [paragraph('—')] },
        },
      ],
    },
  };
}

export function getCategoryEmoji(category: string): string {
  const c = category.toLowerCase();
  if (c === 'recipe') return '🍳';
  if (c === 'directory' || c.includes('tech') || c.includes('tool')) return '🛠️';
  if (c === 'travel' || c === 'trip') return '✈️';
  if (c === 'productivity') return '⚡';
  if (c === 'tutorial' || c === 'educational') return '📚';
  if (c === 'business') return '💼';
  if (c === 'comparison') return '⚖️';
  return '📌';
}

export function markdownToNotionBlocks(markdown: string): NotionBlock[] {
  const blocks: NotionBlock[] = [];
  const lines = markdown.split('\n');

  for (const raw of lines) {
    const line = raw.trim();
    if (!line) continue;
    if (/^---+$/.test(line)) {
      blocks.push(divider());
    } else if (line.startsWith('### ')) {
      blocks.push(heading(3, line.slice(4)));
    } else if (line.startsWith('## ')) {
      blocks.push(heading(2, line.slice(3)));
    } else if (line.startsWith('# ')) {
      blocks.push(heading(1, line.slice(2)));
    } else if (/^-\s*\[[ xX]\]\s+/.test(line)) {
      const checked = /^-\s*\[[xX]\]/.test(line);
      blocks.push(todo(line.replace(/^-\s*\[[ xX]\]\s+/, ''), checked));
    } else if (/^[-*•]\s+/.test(line)) {
      blocks.push(bullet(line.replace(/^[-*•]\s+/, '')));
    } else if (/^\d+\.\s+/.test(line)) {
      blocks.push(numbered(line.replace(/^\d+\.\s+/, '')));
    } else {
      blocks.push(paragraph(line));
    }
    if (blocks.length >= 90) break;
  }

  return blocks;
}

function buildActionableRichText(step: string, url?: string): NotionRichText[] {
  const parts = parseRichText(step);
  if (url && isHttpUrl(url) && !step.includes(url)) {
    parts.push({ type: 'text', text: { content: ' — ' } });
    let host = 'Open Link';
    try {
      host = `Open ${new URL(url).hostname.replace(/^www\./, '')}`;
    } catch {
      // keep default
    }
    parts.push({ type: 'text', text: { content: host, link: { url } } });
  }
  return parts;
}

/**
 * Builds rich, category-specific native Notion block layouts.
 */
export function buildNotionBlocks(note: NoteRecord): NotionBlock[] {
  const schema =
    note.content_json && typeof note.content_json === 'object' && 'sections' in note.content_json
      ? (note.content_json as NoteSchema)
      : null;

  if (!schema) {
    const blocks = markdownToNotionBlocks(note.content_markdown || note.summary || '');
    return blocks.length ? blocks : [paragraph(note.title)];
  }

  const cat = note.category.toLowerCase();
  const blocks: NotionBlock[] = [];
  const nextUrl = isHttpUrl(schema.actionableUrl)
    ? schema.actionableUrl
    : isHttpUrl(note.source_url)
    ? note.source_url
    : undefined;

  // 1. RECIPE — Orange accent, 2-column (Ingredients checklist | Cooking Steps), Tips callout
  if (cat === 'recipe') {
    if (schema.summary) {
      blocks.push(callout(parseRichText(schema.summary), '🍳', 'orange_background'));
    }

    const ingSec = schema.sections.find((s) => /ingredient/i.test(s.heading)) || schema.sections[0];
    const stepSec =
      schema.sections.find((s) => /step|method|instruction|direction|how to/i.test(s.heading)) ||
      schema.sections[1];
    const tipSecs = schema.sections.filter((s) => s !== ingSec && s !== stepSec);

    const left: NotionBlock[] = [
      heading(3, ingSec?.heading || 'Ingredients'),
      ...(ingSec?.items?.length ? ingSec.items.map((i) => todo(i)) : [paragraph('No ingredients listed.')]),
    ];
    const right: NotionBlock[] = [
      heading(3, stepSec?.heading || 'Cooking Steps'),
      ...(stepSec?.items?.length ? stepSec.items.map((i) => numbered(i)) : [paragraph('No steps listed.')]),
    ];

    blocks.push(twoColumns(left, right));

    const tipsText = [
      ...tipSecs.flatMap((s) => s.items),
      ...schema.keyTakeaways,
      schema.actionableNextStep || '',
    ]
      .filter(Boolean)
      .join(' · ');

    if (tipsText) {
      blocks.push(
        callout(
          [{ type: 'text', text: { content: 'Tips / Serve With: ' }, annotations: { bold: true } }, ...parseRichText(tipsText)],
          '💡',
          'orange_background'
        )
      );
    }
    return [...blocks, ...buildPromptsAndResourcesBlocks(schema)].slice(0, 95);
  }

  // 2. TECH & TOOLS / DIRECTORY — Blue accent, 2-column (Features | Specs), Quick Start callout
  if (cat === 'directory' || cat.includes('tech') || cat.includes('tool')) {
    if (schema.summary) {
      blocks.push(callout(parseRichText(schema.summary), '🛠️', 'blue_background'));
    }

    const specSec = schema.sections.find((s) => /spec|license|platform|price|install|require/i.test(s.heading));
    const featureSec = schema.sections.find((s) => s !== specSec);
    const otherSecs = schema.sections.filter((s) => s !== specSec && s !== featureSec);

    const left: NotionBlock[] = [
      heading(3, featureSec?.heading || 'Key Features / Use Cases'),
      ...(featureSec?.items?.length
        ? featureSec.items.map((i) => bullet(i))
        : schema.keyTakeaways.map((i) => bullet(i))),
    ];
    const right: NotionBlock[] = [
      heading(3, specSec?.heading || 'Specs / License / Platform'),
      ...(specSec?.items?.length
        ? specSec.items.map((i) => bullet(i))
        : [bullet(`Platform: ${note.source_platform}`), ...(note.tags.length ? [bullet(`Tags: ${note.tags.join(', ')}`)] : [])]),
    ];

    blocks.push(twoColumns(left, right));

    for (const sec of otherSecs) {
      blocks.push(heading(2, sec.heading));
      sec.items.forEach((item) => blocks.push(bullet(item)));
    }

    const quickStart = schema.actionableNextStep || `Open the source to explore ${note.title}.`;
    blocks.push(
      callout(
        [
          { type: 'text', text: { content: 'Quick Start / Next Step: ' }, annotations: { bold: true } },
          ...buildActionableRichText(quickStart, nextUrl),
        ],
        '🚀',
        'blue_background'
      )
    );
    return [...blocks, ...buildPromptsAndResourcesBlocks(schema)].slice(0, 95);
  }

  // 3. TRAVEL / TRIP — Green accent, Highlights list, Budget / Best Time / Tips callout
  if (cat === 'travel' || cat === 'trip') {
    if (schema.summary) {
      blocks.push(callout(parseRichText(schema.summary), '✈️', 'green_background'));
    }

    const tipsSec = schema.sections.find((s) => /budget|cost|tip|best time|when to/i.test(s.heading));
    const placeSecs = schema.sections.filter((s) => s !== tipsSec);

    if (schema.keyTakeaways.length > 0) {
      blocks.push(heading(2, 'Highlights'));
      schema.keyTakeaways.forEach((item) => blocks.push(bullet(item)));
    }

    for (const sec of placeSecs) {
      blocks.push(heading(2, sec.heading));
      sec.items.forEach((item) => blocks.push(bullet(item)));
    }

    const travelTips = [
      ...(tipsSec?.items || []),
      schema.actionableNextStep || '',
    ]
      .filter(Boolean)
      .join(' · ');

    if (travelTips) {
      blocks.push(
        callout(
          [
            { type: 'text', text: { content: 'Budget / Best Time / Tips: ' }, annotations: { bold: true } },
            ...parseRichText(travelTips),
          ],
          '🗺️',
          'green_background'
        )
      );
    }
    return [...blocks, ...buildPromptsAndResourcesBlocks(schema)].slice(0, 95);
  }

  // 4. PRODUCTIVITY — Purple accent, Key Takeaways bullets, Actionable Checklist (to_do)
  if (cat === 'productivity') {
    if (schema.summary) {
      blocks.push(callout(parseRichText(schema.summary), '⚡', 'purple_background'));
    }

    if (schema.keyTakeaways.length > 0) {
      blocks.push(heading(2, 'Key Takeaways'));
      schema.keyTakeaways.forEach((item) => blocks.push(bullet(item)));
    }

    const checklistItems = [
      ...schema.sections.flatMap((s) => s.items),
      ...(schema.actionableNextStep ? [schema.actionableNextStep] : []),
    ];

    if (checklistItems.length > 0) {
      blocks.push(heading(2, 'Actionable Checklist'));
      checklistItems.slice(0, 25).forEach((item) => blocks.push(todo(item)));
    }
    return [...blocks, ...buildPromptsAndResourcesBlocks(schema)].slice(0, 95);
  }

  // 5. DEFAULT CLEAN TEMPLATE
  if (schema.summary) {
    blocks.push(callout(parseRichText(schema.summary), getCategoryEmoji(note.category), 'gray_background'));
  }
  if (schema.keyTakeaways.length > 0) {
    blocks.push(heading(2, 'Key Takeaways'));
    schema.keyTakeaways.forEach((item) => blocks.push(bullet(item)));
  }
  for (const sec of schema.sections) {
    blocks.push(heading(2, sec.heading));
    sec.items.forEach((item) => blocks.push(bullet(item)));
  }
  if (schema.actionableNextStep) {
    blocks.push(
      callout(
        [
          { type: 'text', text: { content: 'Next Step: ' }, annotations: { bold: true } },
          ...buildActionableRichText(schema.actionableNextStep, nextUrl),
        ],
        '👉',
        'blue_background'
      )
    );
  }
  return [...blocks, ...buildPromptsAndResourcesBlocks(schema)].slice(0, 95);
}
