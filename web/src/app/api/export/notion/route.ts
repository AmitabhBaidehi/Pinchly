import { NextResponse } from 'next/server';
import { requireAuthenticatedUser } from '@/lib/auth-server';
import { buildNotionBlocks, getCategoryEmoji } from '@/lib/notion-blocks';
import type { NoteRecord } from '@/lib/types';

function extractNotionDatabaseId(raw: string): string | null {
  const trimmed = raw.trim();
  const cleaned = trimmed.replace(/-/g, '');
  if (/^[0-9a-f]{32}$/i.test(cleaned)) return cleaned;
  const match =
    trimmed.match(/([0-9a-f]{32})/i) || cleaned.match(/([0-9a-f]{32})/i);
  return match?.[1] || null;
}

function isHttpUrl(raw?: string | null): boolean {
  return Boolean(raw && /^https?:\/\//i.test(raw.trim()));
}

const NOTION_VERSION = '2022-06-28';

interface NotionDbSchema {
  properties?: Record<string, { type?: string }>;
}

/**
 * Ensures the target Notion database has Pinchly's recommended columns
 * (`Source`, `Category`, `Tags`, `Status`) when possible, and returns
 * only the properties that match the database schema so page creation never fails.
 */
async function resolveProperties(
  token: string,
  databaseId: string,
  note: NoteRecord
): Promise<Record<string, unknown>> {
  const headers = {
    Authorization: `Bearer ${token}`,
    'Notion-Version': NOTION_VERSION,
    'Content-Type': 'application/json',
  };

  let existingProps: Record<string, { type?: string }> = {};
  try {
    const dbRes = await fetch(`https://api.notion.com/v1/databases/${databaseId}`, {
      headers,
      cache: 'no-store',
    });
    if (dbRes.ok) {
      const dbData = (await dbRes.json()) as NotionDbSchema;
      existingProps = dbData.properties || {};
    }
  } catch {
    // proceed with safe defaults
  }

  // Find the database's title column (usually "Name")
  const titleKey =
    Object.entries(existingProps).find(([, def]) => def.type === 'title')?.[0] || 'Name';

  const properties: Record<string, unknown> = {
    [titleKey]: {
      title: [{ type: 'text', text: { content: note.title.slice(0, 200) } }],
    },
  };

  // Try to auto-add missing Pinchly properties if the integration has permission
  const toCreate: Record<string, unknown> = {};
  if (!existingProps.Source && !existingProps.URL) {
    toCreate.Source = { url: {} };
  }
  if (!existingProps.Category) {
    toCreate.Category = { select: {} };
  }
  if (!existingProps.Tags) {
    toCreate.Tags = { multi_select: {} };
  }
  if (!existingProps.Status) {
    toCreate.Status = {
      select: {
        options: [
          { name: 'To Try', color: 'blue' },
          { name: 'Done', color: 'green' },
        ],
      },
    };
  }

  if (Object.keys(toCreate).length > 0 && Object.keys(existingProps).length > 0) {
    try {
      const patchRes = await fetch(`https://api.notion.com/v1/databases/${databaseId}`, {
        method: 'PATCH',
        headers,
        body: JSON.stringify({ properties: toCreate }),
      });
      if (patchRes.ok) {
        const updated = (await patchRes.json()) as NotionDbSchema;
        existingProps = updated.properties || existingProps;
      }
    } catch {
      // non-fatal: fall back to existing properties only
    }
  }

  if (isHttpUrl(note.source_url)) {
    if (existingProps.Source?.type === 'url') {
      properties.Source = { url: note.source_url };
    } else if (existingProps.URL?.type === 'url') {
      properties.URL = { url: note.source_url };
    }
  }

  if (existingProps.Category?.type === 'select' && note.category) {
    properties.Category = { select: { name: note.category.slice(0, 100) } };
  }

  if (existingProps.Tags?.type === 'multi_select' && note.tags?.length > 0) {
    properties.Tags = {
      multi_select: note.tags
        .slice(0, 10)
        .map((t) => ({ name: t.replace(/,/g, ' ').trim().slice(0, 100) }))
        .filter((t) => t.name.length > 0),
    };
  }

  if (existingProps.Status?.type === 'select') {
    properties.Status = { select: { name: 'To Try' } };
  }

  return properties;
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

    const properties = await resolveProperties(token, databaseId, note);
    const children = buildNotionBlocks(note);

    const payload: Record<string, unknown> = {
      parent: { database_id: databaseId },
      icon: { type: 'emoji', emoji: getCategoryEmoji(note.category) },
      properties,
      children,
    };

    if (isHttpUrl(note.thumbnail_url)) {
      payload.cover = {
        type: 'external',
        external: { url: note.thumbnail_url },
      };
    }

    const headers = {
      Authorization: `Bearer ${token}`,
      'Notion-Version': NOTION_VERSION,
      'Content-Type': 'application/json',
    };

    let res = await fetch('https://api.notion.com/v1/pages', {
      method: 'POST',
      headers,
      body: JSON.stringify(payload),
    });
    let data = (await res.json()) as { url?: string; message?: string; code?: string };

    // Retry without external cover if Notion rejects a hotlink-blocked image URL
    if (!res.ok && payload.cover && data.code === 'validation_error') {
      delete payload.cover;
      res = await fetch('https://api.notion.com/v1/pages', {
        method: 'POST',
        headers,
        body: JSON.stringify(payload),
      });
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
