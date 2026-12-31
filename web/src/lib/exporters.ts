import type { NoteRecord, NoteSchema } from './types';

export function schemaToMarkdown(schema: NoteSchema, sourceUrl?: string): string {
  const lines: string[] = [];
  lines.push(`# ${schema.title}`);
  lines.push('');
  lines.push(`**Category:** ${schema.category}`);
  if (sourceUrl) lines.push(`**Source:** ${sourceUrl}`);
  if (schema.tags.length > 0) lines.push(`**Tags:** ${schema.tags.map((t) => `#${t}`).join(' ')}`);
  lines.push('');

  if (schema.summary) {
    lines.push('## Summary');
    lines.push(schema.summary);
    lines.push('');
  }

  if (schema.keyTakeaways.length > 0) {
    lines.push('## Key Takeaways');
    schema.keyTakeaways.forEach((item) => lines.push(`- ${item}`));
    lines.push('');
  }

  for (const section of schema.sections) {
    lines.push(`## ${section.heading}`);
    section.items.forEach((item) => lines.push(`- ${item}`));
    lines.push('');
  }

  if (schema.prompts && schema.prompts.length > 0) {
    lines.push('## Prompts & Templates');
    for (const p of schema.prompts) {
      lines.push(`### ${p.title}`);
      lines.push('```');
      lines.push(p.content.trim());
      lines.push('```');
      lines.push('');
    }
  }

  if (schema.resources && schema.resources.length > 0) {
    lines.push('## Tools, Repos & Links');
    for (const r of schema.resources) {
      const label = r.url ? `[${r.name}](${r.url})` : r.name;
      const meta = r.note ? ` — ${r.note}` : r.type ? ` (${r.type})` : '';
      lines.push(`- ${label}${meta}`);
    }
    lines.push('');
  }

  if (schema.actionableNextStep) {
    lines.push('## Next Step');
    lines.push(schema.actionableNextStep);
    if (schema.actionableUrl) lines.push(schema.actionableUrl);
    lines.push('');
  }

  return lines.join('\n').trim();
}

export function formatForNotebookLM(note: NoteRecord): string {
  const header = [
    `# ${note.title}`,
    `Category: ${note.category}`,
    note.source_platform ? `Platform: ${note.source_platform}` : '',
    note.source_url ? `Source URL: ${note.source_url}` : '',
    note.tags.length ? `Tags: ${note.tags.join(', ')}` : '',
    `Saved: ${new Date(note.created_at).toLocaleDateString()}`,
    '',
    '---',
    '',
  ]
    .filter((l, i, arr) => !(l === '' && arr[i - 1] === ''))
    .join('\n');

  return `${header}${note.content_markdown || note.summary}\n`;
}

export function downloadTextFile(filename: string, content: string, mime = 'text/markdown;charset=utf-8'): void {
  const blob = new Blob([content], { type: mime });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  URL.revokeObjectURL(url);
}

/**
 * Copies rich HTML + plain text so pasting into Microsoft OneNote / Google Docs preserves formatting.
 * Includes fallbacks for Safari/iOS and restricted clipboard contexts.
 */
export async function copyForOneNote(note: NoteRecord): Promise<void> {
  const safe = (s: string) =>
    s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

  const mdLines = (note.content_markdown || note.summary || '').split('\n');
  const htmlBody = mdLines
    .map((line) => {
      if (line.startsWith('## ')) return `<h2>${safe(line.slice(3))}</h2>`;
      if (line.startsWith('# ')) return `<h1>${safe(line.slice(2))}</h1>`;
      if (line.startsWith('- ')) return `<p>• ${safe(line.slice(2))}</p>`;
      if (!line.trim()) return '';
      return `<p>${safe(line)}</p>`;
    })
    .join('');

  const html = `<div><h1>${safe(note.title)}</h1><p><strong>Category:</strong> ${safe(
    note.category
  )}${note.source_url ? ` · <a href="${safe(note.source_url)}">${safe(note.source_url)}</a>` : ''}</p>${htmlBody}</div>`;
  const plain = `${note.title}\n${note.source_url ? `${note.source_url}\n` : ''}\n${note.content_markdown || note.summary || ''}`;

  try {
    if (typeof ClipboardItem !== 'undefined' && navigator.clipboard?.write) {
      await navigator.clipboard.write([
        new ClipboardItem({
          'text/html': new Blob([html], { type: 'text/html' }),
          'text/plain': new Blob([plain], { type: 'text/plain' }),
        }),
      ]);
      return;
    }
  } catch {
    // Fall through to plain-text clipboard API
  }

  try {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(plain);
      return;
    }
  } catch {
    // Fall through to legacy execCommand copy
  }

  // Legacy fallback (works inside iOS/WebView/non-HTTPS contexts)
  const textarea = document.createElement('textarea');
  textarea.value = plain;
  textarea.style.position = 'fixed';
  textarea.style.opacity = '0';
  document.body.appendChild(textarea);
  textarea.focus();
  textarea.select();
  const ok = document.execCommand('copy');
  document.body.removeChild(textarea);
  if (!ok) {
    throw new Error('Clipboard copy was blocked by your browser.');
  }
}

export function slugifyFilename(title: string): string {
  return (
    title
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '')
      .slice(0, 60) || 'pinchly-note'
  );
}
