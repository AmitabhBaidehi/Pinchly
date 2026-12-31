#!/usr/bin/env python3
"""
Pinchly GitHub Actions Reel Worker
Downloads a public Facebook/Instagram Reel with yt-dlp, sends audio+video to
Gemini Multimodal (free tier) to extract ALL relevant on-screen text, speech,
verbatim prompts, commands, and mentioned tools/repos, searches & verifies
official GitHub/web links, and updates the note in Supabase.
"""

from __future__ import annotations

import ipaddress
import json
import os
import re
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

import requests

NOTE_CATEGORIES = [
    "General",
    "Recipe",
    "Directory",
    "Tutorial",
    "Educational",
    "Comparison",
    "Travel",
    "Productivity",
    "Business",
]

SOCIAL_HOSTS = {
    "facebook.com",
    "m.facebook.com",
    "fb.watch",
    "instagram.com",
    "tiktok.com",
    "x.com",
    "twitter.com",
}


def env_required(name: str) -> str:
    val = os.environ.get(name, "").strip()
    if not val:
        raise RuntimeError(f"Missing required environment variable: {name}")
    return val


def is_safe_public_url(url: str) -> bool:
    try:
        parsed = urlparse(url.strip())
        if parsed.scheme not in ("http", "https") or not parsed.hostname:
            return False
        host = parsed.hostname.lower()
        if host in ("localhost", "127.0.0.1", "0.0.0.0", "::1"):
            return False
        try:
            ip = ipaddress.ip_address(host)
            if ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_reserved:
                return False
        except ValueError:
            # Resolve hostname to ensure it doesn't point to a private IP
            infos = socket.getaddrinfo(host, None)
            for info in infos:
                ip = ipaddress.ip_address(info[4][0])
                if ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_reserved:
                    return False
        return True
    except Exception:
        return False


def is_social_host(url: str) -> bool:
    try:
        host = urlparse(url).hostname or ""
        return host.lower().removeprefix("www.") in SOCIAL_HOSTS
    except Exception:
        return False


def discover_gemini_models(api_key: str) -> list[str]:
    resp = requests.get(
        f"https://generativelanguage.googleapis.com/v1beta/models?key={api_key}",
        timeout=15,
    )
    resp.raise_for_status()
    models = resp.json().get("models", [])
    candidates: list[tuple[int, str]] = []
    skip_tokens = (
        "embedding",
        "imagen",
        "veo",
        "aqa",
        "tts",
        "image",
        "robotics",
        "computer-use",
        "gemma",
        "native-audio",
        "live",
    )
    for m in models:
        methods = m.get("supportedGenerationMethods", [])
        if "generateContent" not in methods:
            continue
        mid = m.get("name", "").replace("models/", "")
        low = mid.lower()
        if not mid.startswith("gemini-") or any(x in low for x in skip_tokens):
            continue

        # Purely dynamic scoring — zero hardcoded model names:
        # 1. Newer numeric versions rank higher automatically
        ver_match = re.search(r"gemini-(\d+(?:\.\d+)?)", low)
        version = float(ver_match.group(1)) if ver_match else 0.0

        score = version * 10.0
        if "flash" in low:
            score += 40
        elif "pro" in low:
            score += 20
        if low.endswith("-latest"):
            score += 15

        # Penalize specialized/preview models that often have tight or zero free-tier quota
        if "omni" in low:
            score -= 80
        if "preview" in low or "-exp" in low:
            score -= 30
        if "lite" in low:
            score -= 5
        if "thinking" in low:
            score -= 20

        candidates.append((score, mid))
    if not candidates:
        raise RuntimeError("No usable Gemini models discovered for this API key.")
    candidates.sort(key=lambda x: (x[0], x[1]), reverse=True)
    return [mid for _, mid in candidates]


def download_reel(url: str, out_dir: Path) -> Path:
    raw_path = out_dir / "reel.mp4"
    cmd = [
        "yt-dlp",
        "--no-playlist",
        "--max-filesize",
        "40M",
        "-f",
        "bv*[height<=720][ext=mp4]+ba[ext=m4a]/b[height<=720][ext=mp4]/b[ext=mp4]/b",
        "--merge-output-format",
        "mp4",
        "-o",
        str(raw_path),
        url,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
    if res.returncode != 0 or not raw_path.exists():
        # Locate whatever yt-dlp wrote
        mp4s = list(out_dir.glob("reel.*"))
        if not mp4s:
            err = (res.stderr or res.stdout or "yt-dlp failed").strip()
            raise RuntimeError(f"Could not download reel: {err[:300]}")
        raw_path = mp4s[0]

    # Compress if larger than ~18 MB so Gemini upload is fast
    if raw_path.stat().st_size > 18 * 1024 * 1024:
        small_path = out_dir / "reel_small.mp4"
        ff = subprocess.run(
            [
                "ffmpeg",
                "-y",
                "-i",
                str(raw_path),
                "-vf",
                "scale='min(480,iw)':-2",
                "-c:v",
                "libx264",
                "-crf",
                "32",
                "-preset",
                "veryfast",
                "-c:a",
                "aac",
                "-b:a",
                "64k",
                str(small_path),
            ],
            capture_output=True,
            text=True,
            timeout=180,
        )
        if ff.returncode == 0 and small_path.exists():
            return small_path
    return raw_path


def upload_to_gemini_files(video_path: Path, api_key: str) -> tuple[str, str]:
    size = video_path.stat().st_size
    start_resp = requests.post(
        f"https://generativelanguage.googleapis.com/upload/v1beta/files?key={api_key}",
        headers={
            "X-Goog-Upload-Protocol": "resumable",
            "X-Goog-Upload-Command": "start",
            "X-Goog-Upload-Header-Content-Length": str(size),
            "X-Goog-Upload-Header-Content-Type": "video/mp4",
            "Content-Type": "application/json",
        },
        json={"file": {"display_name": video_path.name}},
        timeout=30,
    )
    start_resp.raise_for_status()
    upload_url = start_resp.headers.get("X-Goog-Upload-URL")
    if not upload_url:
        raise RuntimeError("Gemini Files API did not return upload URL.")

    with video_path.open("rb") as fh:
        up_resp = requests.post(
            upload_url,
            headers={
                "Content-Length": str(size),
                "X-Goog-Upload-Offset": "0",
                "X-Goog-Upload-Command": "upload, finalize",
            },
            data=fh,
            timeout=180,
        )
    up_resp.raise_for_status()
    file_info = up_resp.json().get("file", {})
    file_name = file_info.get("name", "")
    file_uri = file_info.get("uri", "")
    if not file_name or not file_uri:
        raise RuntimeError("Gemini Files API response missing name/uri.")

    # Poll until ACTIVE
    for _ in range(30):
        st = requests.get(
            f"https://generativelanguage.googleapis.com/v1beta/{file_name}?key={api_key}",
            timeout=20,
        )
        st.raise_for_status()
        state = st.json().get("state")
        if state == "ACTIVE":
            return file_name, file_uri
        if state == "FAILED":
            raise RuntimeError("Gemini failed to process the uploaded video.")
        time.sleep(3)

    raise RuntimeError("Timed out waiting for Gemini video processing.")


def delete_gemini_file(file_name: str, api_key: str) -> None:
    try:
        requests.delete(
            f"https://generativelanguage.googleapis.com/v1beta/{file_name}?key={api_key}",
            timeout=15,
        )
    except Exception:
        pass


def analyze_video_with_gemini(
    file_uri: str, api_key: str, model: str, source_url: str, language: str
) -> dict[str, Any]:
    system_prompt = f"""You are Pinchly, an expert video knowledge extractor.
Watch the entire video AND listen to the entire audio carefully. Convert EVERYTHING relevant into a rich, specific, grounded JSON note in {language}.

CRITICAL QUALITY RULES:
1. Extract ALL relevant on-screen text (slides, captions, code, settings, numbers, steps, warnings) AND spoken content (Hindi, Hinglish, or English).
2. NO GENERIC FLUFF. Preserve exact concrete details.
3. VERBATIM PROMPTS, COMMANDS & CODE: If the video shows or speaks ANY prompt, system prompt, instruction template, CLI command, script, or code snippet, copy it **word-for-word** into "prompts". Never summarize a prompt away.
4. ALL MENTIONED TOOLS, REPOS & LINKS: List every GitHub repo, app, tool, API, library, framework, or website mentioned visually or verbally inside "resources" (even if no URL is shown in the video — set "url": "" if not shown).
5. Do NOT include generic Facebook/Instagram share links inside "resources".

Return ONLY valid JSON:
{{
  "title": "concise clear title",
  "category": "one of: {' | '.join(NOTE_CATEGORIES)}",
  "summary": "2-3 sentence specific summary",
  "keyTakeaways": ["specific takeaway 1", "specific takeaway 2"],
  "sections": [
    {{ "heading": "e.g. Workflow Steps / On-Screen Details / Configuration", "items": ["concrete item 1"] }}
  ],
  "prompts": [
    {{ "title": "short label", "content": "exact verbatim prompt, command, or code shown/spoken" }}
  ],
  "resources": [
    {{ "name": "Tool / GitHub Repo / API name", "url": "exact URL shown or empty string", "type": "github | tool | api | docs | app | website", "note": "short reason mentioned" }}
  ],
  "tags": ["short-tag-1", "short-tag-2"],
  "actionableNextStep": "one short practical next step",
  "actionableUrl": ""
}}"""

    resp = requests.post(
        f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}",
        json={
            "systemInstruction": {"parts": [{"text": system_prompt}]},
            "contents": [
                {
                    "role": "user",
                    "parts": [
                        {"file_data": {"mime_type": "video/mp4", "file_uri": file_uri}},
                        {
                            "text": f"Source URL: {source_url}\nExtract the complete structured JSON note now, preserving all relevant on-screen text, prompts, commands, and tool names."
                        },
                    ],
                }
            ],
            "generationConfig": {
                "temperature": 0.15,
                "responseMimeType": "application/json",
            },
        },
        timeout=180,
    )
    if not resp.ok:
        err = RuntimeError(
            f"Gemini {model} failed ({resp.status_code}): {resp.text[:220]}"
        )
        setattr(err, "status_code", resp.status_code)
        raise err
    raw = (
        resp.json()
        .get("candidates", [{}])[0]
        .get("content", {})
        .get("parts", [{}])[0]
        .get("text", "")
    )
    cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", raw.strip(), flags=re.I)
    data = json.loads(cleaned)
    if data.get("category") not in NOTE_CATEGORIES:
        data["category"] = "General"
    return data


def verify_url(url: str) -> str | None:
    if not url or not is_safe_public_url(url):
        return None
    try:
        r = requests.head(
            url,
            allow_redirects=True,
            timeout=5,
            headers={"User-Agent": "PinchlyLinkCheck/1.0"},
        )
        if r.status_code in (400, 403, 405):
            r = requests.get(
                url,
                allow_redirects=True,
                timeout=5,
                stream=True,
                headers={"User-Agent": "PinchlyLinkCheck/1.0"},
            )
        if r.ok and is_safe_public_url(r.url):
            return r.url
    except Exception:
        return None
    return None


def search_github_repo(query: str) -> str | None:
    try:
        r = requests.get(
            "https://api.github.com/search/repositories",
            params={"q": query, "per_page": 1},
            headers={
                "Accept": "application/vnd.github+json",
                "User-Agent": "PinchlyLinkFinder/1.0",
            },
            timeout=6,
        )
        if r.ok:
            items = r.json().get("items", [])
            if items and items[0].get("html_url"):
                return items[0]["html_url"]
    except Exception:
        pass
    return None


def lookup_urls_with_gemini_search(
    items: list[dict[str, Any]], api_key: str, model: str
) -> dict[str, str]:
    if not items:
        return {}
    list_text = "\n".join(
        f"{i+1}. {it['name']}"
        + (f" ({it.get('type')})" if it.get("type") else "")
        + (f" — {it.get('note')}" if it.get("note") else "")
        for i, it in enumerate(items[:8])
    )
    prompt = (
        "Search the web and find the official homepage, documentation, or GitHub repo URL "
        "for each item below. Return ONLY a JSON object mapping the exact item name to its HTTPS URL.\n\n"
        f"Items:\n{list_text}"
    )
    for tool_payload in ({"google_search": {}}, {"googleSearch": {}}):
        try:
            r = requests.post(
                f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}",
                json={
                    "contents": [{"role": "user", "parts": [{"text": prompt}]}],
                    "tools": [tool_payload],
                    "generationConfig": {"temperature": 0.0},
                },
                timeout=20,
            )
            if not r.ok:
                continue
            raw = (
                r.json()
                .get("candidates", [{}])[0]
                .get("content", {})
                .get("parts", [{}])[0]
                .get("text", "")
            )
            match = re.search(r"\{[\s\S]*\}", raw)
            if match:
                return json.loads(match.group(0))
        except Exception:
            continue
    return {}


def enrich_schema_links(schema: dict[str, Any], api_key: str, model: str) -> dict[str, Any]:
    resources = [r for r in (schema.get("resources") or []) if r.get("name")][:12]
    for r in resources:
        url = (r.get("url") or "").strip()
        if url and not is_social_host(url):
            r["url"] = verify_url(url) or ""
        else:
            r["url"] = ""

    for r in resources:
        if r["url"]:
            continue
        blob = f"{r.get('name', '')} {r.get('type', '')} {r.get('note', '')}"
        if (r.get("type") or "").lower() == "github" or re.search(
            r"github|repo|open[- ]?source", blob, re.I
        ):
            found = search_github_repo(r["name"])
            if found:
                r["url"] = found
                r["type"] = r.get("type") or "github"

    missing = [r for r in resources if not r["url"]]
    if missing:
        found_map = lookup_urls_with_gemini_search(missing, api_key, model)
        lower_map = {k.strip().lower(): v for k, v in found_map.items() if isinstance(v, str)}
        for r in missing:
            candidate = lower_map.get(r["name"].strip().lower())
            if candidate and not is_social_host(candidate):
                r["url"] = verify_url(candidate) or ""

    seen: set[str] = set()
    deduped: list[dict[str, Any]] = []
    for r in resources:
        if r["url"]:
            key = r["url"].lower().rstrip("/")
            if key in seen:
                continue
            seen.add(key)
        deduped.append(r)

    schema["resources"] = deduped
    schema["prompts"] = [
        p for p in (schema.get("prompts") or []) if (p.get("content") or "").strip()
    ]

    act_url = (schema.get("actionableUrl") or "").strip()
    verified_act = verify_url(act_url) if act_url and not is_social_host(act_url) else None
    if not verified_act:
        first_real = next((r["url"] for r in deduped if r.get("url")), None)
        verified_act = first_real
    schema["actionableUrl"] = verified_act or ""
    return schema


def schema_to_markdown(schema: dict[str, Any], source_url: str) -> str:
    lines: list[str] = [f"# {schema.get('title', 'Saved Video')}", ""]
    lines.append(f"**Category:** {schema.get('category', 'General')}")
    if source_url:
        lines.append(f"**Source:** {source_url}")
    tags = schema.get("tags") or []
    if tags:
        lines.append(f"**Tags:** {' '.join(f'#{t}' for t in tags)}")
    lines.append("")

    if schema.get("summary"):
        lines += ["## Summary", schema["summary"], ""]

    takeaways = schema.get("keyTakeaways") or []
    if takeaways:
        lines.append("## Key Takeaways")
        lines += [f"- {t}" for t in takeaways]
        lines.append("")

    for sec in schema.get("sections") or []:
        lines.append(f"## {sec.get('heading', 'Details')}")
        lines += [f"- {it}" for it in (sec.get("items") or [])]
        lines.append("")

    prompts = schema.get("prompts") or []
    if prompts:
        lines.append("## Prompts & Templates")
        for p in prompts:
            lines += [f"### {p.get('title', 'Prompt')}", "```", p.get("content", "").strip(), "```", ""]

    resources = schema.get("resources") or []
    if resources:
        lines.append("## Tools, Repos & Links")
        for r in resources:
            name = r.get("name", "Link")
            url = r.get("url", "")
            label = f"[{name}]({url})" if url else name
            meta = f" — {r['note']}" if r.get("note") else (f" ({r['type']})" if r.get("type") else "")
            lines.append(f"- {label}{meta}")
        lines.append("")

    if schema.get("actionableNextStep"):
        lines += ["## Next Step", schema["actionableNextStep"]]
        if schema.get("actionableUrl"):
            lines.append(schema["actionableUrl"])
        lines.append("")

    return "\n".join(lines).strip()


def update_supabase_note(note_id: str, payload: dict[str, Any]) -> None:
    sb_url = env_required("SUPABASE_URL").rstrip("/")
    sb_key = env_required("SUPABASE_SERVICE_ROLE_KEY")

    # Log key format only (never the secret value!) for instant diagnostics
    if sb_key.startswith("sb_secret_"):
        key_kind = "sb_secret"
        headers = {
            "apikey": sb_key,
            "Content-Type": "application/json",
            "Prefer": "return=minimal",
        }
    elif sb_key.startswith("sb_publishable_"):
        key_kind = "sb_publishable (WRONG - use sb_secret_ or service_role!)"
        headers = {
            "apikey": sb_key,
            "Content-Type": "application/json",
            "Prefer": "return=minimal",
        }
    else:
        key_kind = "jwt"
        headers = {
            "apikey": sb_key,
            "Authorization": f"Bearer {sb_key}",
            "Content-Type": "application/json",
            "Prefer": "return=minimal",
        }

    resp = requests.patch(
        f"{sb_url}/rest/v1/notes",
        params={"id": f"eq.{note_id}"},
        headers=headers,
        json=payload,
        timeout=20,
    )
    if not resp.ok:
        raise RuntimeError(
            f"Supabase PATCH failed ({resp.status_code}, key_type={key_kind}): {resp.text[:300]}"
        )


def main() -> int:
    note_id = env_required("NOTE_ID")
    url = env_required("SOURCE_URL")
    language = os.environ.get("NOTE_LANGUAGE", "English").strip() or "English"
    gemini_key = env_required("GEMINI_API_KEY")

    file_name = ""
    download_failed = False
    try:
        models = discover_gemini_models(gemini_key)
        print(f"Candidate Gemini models: {models[:6]}", flush=True)

        with tempfile.TemporaryDirectory() as tmp:
            print(f"Downloading reel: {url}", flush=True)
            try:
                video_path = download_reel(url, Path(tmp))
            except Exception:
                download_failed = True
                raise
            print(f"Downloaded {video_path.stat().st_size // 1024} KB", flush=True)

            print("Uploading to Gemini Files API...", flush=True)
            file_name, file_uri = upload_to_gemini_files(video_path, gemini_key)

            schema: dict[str, Any] | None = None
            used_model = models[0]
            last_err: Exception | None = None
            for candidate in models[:5]:
                print(f"Analyzing video + audio with {candidate}...", flush=True)
                try:
                    schema = analyze_video_with_gemini(
                        file_uri, gemini_key, candidate, url, language
                    )
                    used_model = candidate
                    break
                except Exception as exc:
                    last_err = exc
                    code = getattr(exc, "status_code", None)
                    print(f"Model {candidate} failed: {exc}", flush=True)
                    if code in (400, 404, 429, 500, 503):
                        continue
                    raise

            if schema is None:
                raise RuntimeError(f"All Gemini models failed. Last error: {last_err}")

            print(f"Searching & verifying resource links using {used_model}...", flush=True)
            schema = enrich_schema_links(schema, gemini_key, used_model)

        md = schema_to_markdown(schema, url)
        update_supabase_note(
            note_id,
            {
                "title": schema.get("title") or "Saved Reel",
                "category": schema.get("category") or "General",
                "summary": schema.get("summary") or "",
                "content_json": schema,
                "content_markdown": md,
                "tags": schema.get("tags") or [],
                "extraction_status": "full",
                "ai_provider": "gemini-video-worker",
            },
        )
        print(f"Updated note {note_id} successfully with {used_model}!", flush=True)
        return 0
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr, flush=True)
        if download_failed:
            try:
                update_supabase_note(
                    note_id,
                    {"extraction_status": "loginRequired"},
                )
            except Exception:
                pass
        return 1
    finally:
        if file_name:
            delete_gemini_file(file_name, gemini_key)


if __name__ == "__main__":
    raise SystemExit(main())
