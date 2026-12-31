export type SourcePlatform = 'YouTube' | 'Instagram' | 'Facebook' | 'Web' | 'Manual';

export type NoteCategory =
  | 'General'
  | 'Recipe'
  | 'Directory'
  | 'Tutorial'
  | 'Educational'
  | 'Comparison'
  | 'Travel'
  | 'Productivity'
  | 'Business';

export const NOTE_CATEGORIES: NoteCategory[] = [
  'General',
  'Recipe',
  'Directory',
  'Tutorial',
  'Educational',
  'Comparison',
  'Travel',
  'Productivity',
  'Business',
];

export const LIBRARY_FILTERS = [
  'All',
  'Recipes',
  'Trips',
  'Tech & Tools',
  'Productivity',
  'Tutorials',
  'Other',
] as const;

export type LibraryFilter = (typeof LIBRARY_FILTERS)[number];

export interface NoteSection {
  heading: string;
  items: string[];
}

export interface NotePrompt {
  title: string;
  content: string;
}

export interface NoteResource {
  name: string;
  url: string;
  type?: string;
  note?: string;
}

export interface NoteSchema {
  title: string;
  category: NoteCategory;
  summary: string;
  keyTakeaways: string[];
  sections: NoteSection[];
  prompts?: NotePrompt[];
  resources?: NoteResource[];
  tags: string[];
  actionableNextStep?: string;
  actionableUrl?: string;
}

export interface NoteRecord {
  id: string;
  user_id?: string;
  title: string;
  category: string;
  summary: string;
  content_json: NoteSchema | Record<string, unknown>;
  content_markdown: string;
  source_url: string;
  source_platform: string;
  extraction_status: string;
  ai_provider: string;
  thumbnail_url: string;
  is_favourite: boolean;
  tags: string[];
  created_at: string;
  updated_at: string;
}

export interface ExtractedLink {
  label: string;
  url: string;
}

export interface ExtractedContent {
  sourceUrl: string;
  canonicalUrl: string;
  platform: SourcePlatform;
  title: string;
  status: 'full' | 'partial' | 'metadataOnly' | 'loginRequired' | 'failed';
  author?: string;
  description?: string;
  bodyText?: string;
  transcriptText?: string;
  thumbnailUrl?: string;
  links?: ExtractedLink[];
  warnings: string[];
}

export type AiProviderMode = 'smartAuto' | 'gemini' | 'groq' | 'offline';

export interface PinchlySettings {
  aiMode: AiProviderMode;
  geminiApiKey: string;
  geminiModelId: string;
  groqApiKey: string;
  groqModelId: string;
  notionToken: string;
  notionDatabaseId: string;
  metaAccessToken: string;
  language: string;
}

export const DEFAULT_GEMINI_MODEL = '';
export const DEFAULT_GROQ_MODEL = '';
export const SMART_AUTO_LENGTH_THRESHOLD = 10_000;
