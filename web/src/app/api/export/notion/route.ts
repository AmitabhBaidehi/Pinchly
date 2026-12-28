import { NextResponse } from 'next/server';
import { requireAuthenticatedUser } from '@/lib/auth-server';
import type { NoteRecord } from '@/lib/types';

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
    const databaseId = body.databaseId?.trim().replace(/-/g, '');
    const note = body.note;

    if (!token || !databaseId || !note) {
      return NextResponse.json(
        { error: 'Notion token, database ID, and note are required.' },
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

    const payload = {
      parent: { database_id: databaseId },
      properties: {
        Name: {
          title: [{ text: { content: note.title.slice(0, 200) } }],
        },
        ...(note.source_url ? { URL: { url: note.source_url } } : {}),
      },
      children,
    };

    const res = await fetch('https://api.notion.com/v1/pages', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Notion-Version': '2022-06-28',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });

    const data = await res.json();
    if (!res.ok) {
      return NextResponse.json(
        { error: (data as { message?: string }).message || 'Notion API rejected the request.' },
        { status: res.status }
      );
    }

    return NextResponse.json({
      ok: true,
      url: (data as { url?: string }).url,
    });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Failed to export to Notion.' },
      { status: 500 }
    );
  }
}
