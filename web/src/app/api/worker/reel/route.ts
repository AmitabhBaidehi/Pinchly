import { NextResponse } from 'next/server';
import { requireAuthenticatedUser } from '@/lib/auth-server';
import { isValidWebUrl } from '@/lib/url-utils';

export async function POST(req: Request) {
  const auth = await requireAuthenticatedUser(req);
  if ('errorResponse' in auth) return auth.errorResponse;

  const token = process.env.GITHUB_TOKEN?.trim();
  const repo = process.env.GITHUB_REPO?.trim();
  const workflowFile = process.env.GITHUB_WORKFLOW_FILE?.trim() || 'reel-extractor.yml';
  const ref = process.env.GITHUB_REF?.trim() || 'main';

  if (!token || !repo) {
    return NextResponse.json(
      {
        error:
          'GitHub Worker not configured yet. Add GITHUB_TOKEN and GITHUB_REPO in Vercel env vars.',
      },
      { status: 503 }
    );
  }

  try {
    const body = (await req.json()) as {
      noteId?: string;
      url?: string;
      language?: string;
    };
    const noteId = body.noteId?.trim() || '';
    const url = body.url?.trim() || '';
    const language = body.language?.trim() || 'English';

    if (!noteId || !isValidWebUrl(url)) {
      return NextResponse.json(
        { error: 'Valid noteId and HTTP/HTTPS URL are required.' },
        { status: 400 }
      );
    }

    const res = await fetch(
      `https://api.github.com/repos/${repo}/actions/workflows/${encodeURIComponent(
        workflowFile
      )}/dispatches`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          Accept: 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          ref,
          inputs: {
            note_id: noteId,
            url,
            language,
          },
        }),
      }
    );

    if (!res.ok) {
      const errText = await res.text();
      return NextResponse.json(
        { error: `GitHub dispatch failed (${res.status}): ${errText.slice(0, 180)}` },
        { status: res.status }
      );
    }

    return NextResponse.json({ ok: true, queued: true });
  } catch (err) {
    return NextResponse.json(
      { error: err instanceof Error ? err.message : 'Could not dispatch GitHub worker.' },
      { status: 500 }
    );
  }
}
