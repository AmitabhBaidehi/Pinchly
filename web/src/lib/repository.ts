import { getSupabaseClient } from './supabase';
import type { NoteRecord } from './types';

const LOCAL_STORAGE_KEY = 'pinchly_notes_v1';

function readLocalNotes(): NoteRecord[] {
  if (typeof window === 'undefined') return [];
  try {
    const raw = window.localStorage.getItem(LOCAL_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? (parsed as NoteRecord[]) : [];
  } catch {
    return [];
  }
}

function writeLocalNotes(notes: NoteRecord[]): void {
  if (typeof window === 'undefined') return;
  window.localStorage.setItem(LOCAL_STORAGE_KEY, JSON.stringify(notes));
}

export async function listNotes(): Promise<NoteRecord[]> {
  const client = getSupabaseClient();
  if (client) {
    const { data, error } = await client
      .from('notes')
      .select('*')
      .order('updated_at', { ascending: false });
    if (!error && data) {
      return data as NoteRecord[];
    }
    throw new Error(error?.message || 'Failed to load notes from Supabase.');
  }
  return readLocalNotes().sort(
    (a, b) => new Date(b.updated_at).getTime() - new Date(a.updated_at).getTime()
  );
}

export async function getNoteById(id: string): Promise<NoteRecord | null> {
  const client = getSupabaseClient();
  if (client) {
    const { data, error } = await client
      .from('notes')
      .select('*')
      .eq('id', id)
      .maybeSingle();
    if (error) throw new Error(error.message);
    return (data as NoteRecord | null) ?? null;
  }
  return readLocalNotes().find((n) => n.id === id) ?? null;
}

export async function findNoteByNormalizedUrl(url: string): Promise<NoteRecord | null> {
  const client = getSupabaseClient();
  if (client) {
    const { data, error } = await client
      .from('notes')
      .select('*')
      .eq('source_url', url)
      .limit(1)
      .maybeSingle();
    if (error) return null;
    return (data as NoteRecord | null) ?? null;
  }
  return readLocalNotes().find((n) => n.source_url === url) ?? null;
}

export async function upsertNote(note: NoteRecord): Promise<NoteRecord> {
  const now = new Date().toISOString();
  const payload: NoteRecord = { ...note, updated_at: now };

  const client = getSupabaseClient();
  if (client) {
    const { data: userData } = await client.auth.getUser();
    const userId = userData.user?.id;
    if (!userId) {
      throw new Error('Please sign in to save notes.');
    }
    const { data, error } = await client
      .from('notes')
      .upsert({ ...payload, user_id: userId }, { onConflict: 'id' })
      .select('*')
      .single();
    if (error) throw new Error(error.message);
    return data as NoteRecord;
  }

  const existing = readLocalNotes();
  const idx = existing.findIndex((n) => n.id === payload.id);
  if (idx >= 0) existing[idx] = payload;
  else existing.unshift(payload);
  writeLocalNotes(existing);
  return payload;
}

export async function deleteNote(id: string): Promise<void> {
  const client = getSupabaseClient();
  if (client) {
    const { error } = await client.from('notes').delete().eq('id', id);
    if (error) throw new Error(error.message);
    return;
  }
  writeLocalNotes(readLocalNotes().filter((n) => n.id !== id));
}
