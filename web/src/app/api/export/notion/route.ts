import { NextResponse } from 'next/server';
import { requireAuthenticatedUser } from '@/lib/auth-server';
import type { NoteRecord } from '@/lib/types';

function extractNotionDatabaseId(raw: string): string | null {
  const trimmed = raw.trim();
  // Accept raw 32-char hex (with or without dashes) OR full Notion URL
  const cleaned = trimmed.replace(/-/g, '');
  if (/^[0-9a-f]{32}$/i.test(cleaned)) return cleaned;
  const match = trimmed.match(/([0-9a-f]{32})/i) || trimmed.replace(/-/g, '').match(/([0-9a-f]{32})/i);
  return match?.[1] || null;
}

export async function POST(req: Request) {
  const auth = await requireAuthenticatedUser(req);
  if ('errorResponse' in auth) return auth.errorResponse;

  try {
    const body = (await req.json()) as {
      notionToken?: string;
      databaseId?: string;
      note?: NoteRecord;
    };

    const token = body.notionToken?.trim();
    const databaseId = extractNotionDatabaseId(body.databaseId || '');
    const note = body.note;

    if (!token || !note) {
      return NextResponse.json(
        { error: 'Notion token and note are required.' },
        { status: 400 }
      );
    }

    if (!databaseId) {
      return NextResponse.json(
        {
          error:
            'Invalid Notion Database ID. Paste the 32-character ID (or full database URL) in Settings.',
        },
        { status: 400 }
      );
    }

    const lines = (note.content_markdown || note.summary || '').split('\n').slice(0, 80);
    const children = lines
      .filter((line) => line.trim().length > 0)
      .map((line) => {
        if (line.startsWith('## ')) {
          return {
            object: 'block',
            type: 'heading_2',
            heading_2: { rich_text: [{ type: 'text', text: { content: line.slice(3).slice(0, 2000) } }] },
          };
        }
        if (line.startsWith('- ')) {
          return {
            object: 'block',
            type: 'bulleted_list_item',
            bulleted_list_item: { rich_text: [{ type: 'text', text: { content: line.slice(2).slice(0, 2000) } }] },
          };
        }
        return {
          object: 'block',
          type: 'paragraph',
          paragraph: { rich_text: [{ type: 'text', text: { content: line.slice(0, 2000) } }] },
        };
      });

    const isHttpUrl = /^https?:\/\//i.test(note.source_url || '');

    const sendPage = async (includeUrl: boolean) => {
      const payload = {
        parent: { database_id: databaseId },
        properties: {
          Name: {
            title: [{ text: { content: note.title.slice(0, 200) } }],
          },
          ...(includeUrl && isHttpUrl ? { URL: { url: note.source_url } } : {}),
        },
        children,
      };
      return fetch('https://api.notion.com/v1/pages', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Notion-Version': '2022-06-28',
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(payload),
      });
    };

    let res = await sendPage(true);
    let data = (await res.json()) as { url?: string; message?: string; code?: string };

    // If the database doesn't have a matching "URL" property, retry with just "Name"
    if (!res.ok && data.code === 'validation_error' && isHttpUrl) {
      res = await sendPage(false);
      data = (await res.json()) as { url?: string; message?: string; code?: string };
    }

    if (!res.ok) {
      return NextResponse.json(
        { error: data.message || `Notion API error (${res.status}).` },
        { status: res.status }
      );
    }

    return NextResponse.json({
      ok: true,
      url: data.url,
    });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Failed to export to Notion.' },
      { status: 500 }
    );
  }
}
