# JumpSkip MPV

A lightweight Lua script for **MPV** that detects and skips media segments (intros, recaps, outros/credits, and previews) using chapter titles and crowdsourced timestamp data from **TheIntroDB**, **IntroDB**, **SkipDB**, and **AniSkip**.

OSC by [ModernZ](https://github.com/Samillion/ModernZ)

<img width="1920" height="1080" alt="Screenshot (123)" src="https://github.com/user-attachments/assets/56985e56-e17a-4786-a118-e9de9c653bee" />
<img width="1920" height="1080" alt="Screenshot (127)" src="https://github.com/user-attachments/assets/409d74c4-fcfe-4b03-8c02-0f42351268c1" />

> [!IMPORTANT]
> **Colored Segments work only using a modified ModernZ or uosc**
> 
> [Guide](https://github.com/JumpSkip/mpv-jumpskip/wiki/Colored-Segments)
 
<img width="24" height="24" alt="output-onlinepngtools" src="https://github.com/user-attachments/assets/7455cd12-811c-4446-b1d9-640f4ef13a61" /> Intro

<img width="24" height="24" alt="output-onlinepngtools (1)" src="https://github.com/user-attachments/assets/3b07a45b-72b1-488e-8510-b062d23b442b" /> Recap

<img width="24" height="24" alt="output-onlinepngtools (2)" src="https://github.com/user-attachments/assets/423b4958-3686-4795-b721-a6bcc3c322b9" /> Outro/Credits

<img width="24" height="24" alt="output-onlinepngtools (3)" src="https://github.com/user-attachments/assets/8e9ba2fd-bceb-4426-a26c-b0c3bbe367bc" /> Preview/Post-Credits

All colors are changeable in **`modernz.conf`** or **`uosc.conf`**

-------
**:white_check_mark: Works with [ani-cli](https://github.com/pystardust/ani-cli) and [Jellyfin MPV Shim](https://github.com/jellyfin/jellyfin-mpv-shim)**
------

> [!NOTE]
> ### You can check quarried segments in **Console**.
> ### If the movie/TV show is not found, open an [Issue](https://github.com/JumpSkip/mpv-jumpskip/issues) to help improve detection.

------
### Checkout my [MPV Config](https://github.com/JumpSkip/mpv-jumpskip/wiki/MPV-Config)

---

## Features

- **Multi Provider Integration**:
  - **TheIntroDB** TV and movies.
  - **IntroDB** TV and movies.
  - **SkipDB** TV and movies.
  - **AniSkip** Anime. (disabled by default, check .conf)
- **Intelligent Fallback & Merging**:
  - Configurable provider priority (`introdb,theintrodb,skipdb,aniskip` or in any order).
  - Seamless fallback: if the primary provider has no match or encounters a network error, the script automatically queries the next provider.
  - **Segment Merging**: If the primary provider has an intro but lacks an outro or recap, the script queries subsequent providers to fill in missing segment types.
- **Colored Segments**:
  - Show skippable segments types directly in the seekbar with diffrent customizable colors `script-opts/modernz.conf` or `script-opts/uosc.conf`.
  - Requires modified [ModernZ](https://github.com/JumpSkip/mpv-jumpskip/wiki/Colored-Segments) or [uosc](https://github.com/JumpSkip/mpv-jumpskip/wiki/Colored-Segments)
- **Interactive On-Screen Clickable Button**:
  - Semi-transparent customisable vector card (ASS overlay) (`Skip Intro ▶`, `Skip Outro ▶`, etc.).
- **Interactive On-Screen Clickable Timestamps Submission Interface**:
  - An interactive interface letting you submit timestamps directly from within mpv, eliminating the need for manual data entry (default: `Ctrl+q`). [Preview](https://github.com/user-attachments/assets/bd35cd66-1388-40ff-aea6-eedd2dd0e963)
  - Requires a provider API key.
- **Chapter-based skipping**:
  - Automatically skips chapters based on title (eg. "OP" or "Outro", "Recap" etc.).
  - Works without configured providers and when media identification fails.
- **Keyboard Shortcuts**:
  - Instant skipping via configurable keybind (default: `Tab`).
  - Enable/disable JumpSkip with `Ctrl+j`.
  - Cycle between providers with `Ctrl+p`
- **Configurable Auto-Skip**:
  - Option to automatically skip segments when playback enters them (enabled in jumpskip.conf).
  - Optional countdown timer before auto-skipping, with on-screen visual feedback.
- **Smart Media Identification**:
  - Title-to-ID fallback lookup via Cinemeta or optional TMDb API
  - Reads embedded file metadata tags and parses filenames and folder paths for IMDb IDs.
- **Playlist Prefetching**:
  - Resolves titles and fetches segments for the whole playlist after the current file is ready.
- **Offline Cache**:
  - Stores provider results on disk (`~~/cache/jumpskip` by default) and answers from the local cache first.
  - Works without an internet connection: fresh entries need no request at all, stale entries are used as a fallback when a provider fails.
  - Configurable TTL, size/age limits and a strict `cache_offline_only` mode.
  - **Alle Intros laden**: `Shift+a` (or the menu entry) downloads intro/outro/recap data for every file in the playlist.
  - **Fully Configurable**:
  - Fine-tune timing offsets, segment toggles, provider priorities, timeouts, colors, and button positions via `script-opts/jumpskip.conf`.
---

## Media Identification

1. **TMDB API** — used first, if a key is configured (Recommended)

- If `tmdb_api_key` is set in user options, it searches `api.themoviedb.org/3/search/movie` or `/search/tv` by parsed title (+ year for movies).
- Matches the displayed and original titles, and checks TMDb alternative titles when needed for translated or romanized names.
- On a hit, it stores the **TMDB ID**, then makes a second call to `/external_ids` to resolve an **IMDb ID**.

2. **Cinemeta** — fallback when no TMDb key

- Queries `v3-cinemeta.strem.io/catalog/movie|series/top/search=<title>.json` (no API key needed).
- Scores every returned candidate, penalising lower-ranked results by −0.5 per rank position, the accepts the best match only if its score ≥ 300, storing its **IMDb ID**.

## Dependencies

- **mpv**: v0.29.0 or newer (tested with mpv v0.41.0).
- **curl**: Used for asynchronous HTTP requests.
  - **Windows 10/11**: Built-in system tool (preinstalled in `System32`).
  - **Linux / macOS**: Standard package (`sudo apt install curl` or `brew install curl`).

---

## Installation

1. Download [jumpskip.lua](https://github.com/JumpSkip/mpv-jumpskip/releases/latest/download/jumpskip.lua) and [jumpskip.conf](https://github.com/JumpSkip/mpv-jumpskip/releases/latest/download/jumpskip.conf)

2. Copy `jumpskip.lua` and `jumpskip.conf` into your mpv config directory

 - For Portable mpv:
  
   `mpv/portable_config/scripts/jumpskip.lua`

   `mpv/portable_config/script-opts/jumpskip.conf`
   
 - For Standard System mpv:
   - **Windows**: `%APPDATA%\mpv\scripts\jumpskip.lua`
    - **Linux / macOS**: `~/.config/mpv/scripts/jumpskip.lua`

---

## Offline cache

JumpSkip keeps provider results on disk, one small JSON file per episode or
movie. Lookup order is always:

1. session prefetch cache (in memory, if `playlist_prefetch=yes`)
2. offline cache on disk, if the entry is fresh
3. the configured providers

A fresh entry is used without any network request, so replays work offline and
instantly. An expired entry is still used when the provider request fails (no
connection, API down, timeout), and AniSkip entries are only reused for the
exact same file duration.

```ini
# Enable the persistent cache
cache_enabled=yes
# Empty = ~~/cache/jumpskip
cache_dir=
# Days a stored entry stays fresh (0 = never expires)
cache_ttl_days=30
# Shorter lifetime for "no segments found" entries
cache_empty_ttl_days=3
# Remove entries older than this (0 = keep forever)
cache_max_age_days=180
# Keep at most this many entries (oldest are removed first)
cache_max_entries=2000
# Duration difference in seconds that still counts as the same file
cache_duration_tolerance=5
# Never contact providers, use cache + chapters only
cache_offline_only=no
# Download the whole playlist into the cache (empty = no key)
cache_prefetch_keybind=Shift+a
```

Entries are keyed by IMDb/TMDb/TVDB/MAL ID plus season/episode when available
and fall back to title, year and episode, so the cache still hits when the
filename has no IDs. The providers can be triggered manually with
`script-message reload-segments`; `script-message jumpskip-cache-stats` prints
the cache location and hit/miss counters, `script-message jumpskip-cache-clear`
deletes all cached files.

**Download all intros:** press `Shift+a`, pick the menu entry
**Alle Intros laden**, or run `script-message jumpskip-cache-prefetch`. Every
file in the current playlist is resolved once and written to the cache; files
that already have a fresh entry are skipped, and progress is shown on screen.
`script-message jumpskip-cache-prefetch-stop` cancels a running download. The
download stops automatically when the played file changes.

---

## Configuration (`jumpskip.conf`)

Create or edit `~~/script-opts/jumpskip.conf`:

```ini
# Master toggle for the script
enabled=yes
# Playlist prefetching
playlist_prefetch=no

# Directory filter (inclusion & exclusion)
filter_directories=
# Auto-skip segments
auto_skip=no
# Countdown to auto-skip triggering
auto_skip_countdown=0
# Segment types to auto-skip(intro, outro, recap, preview, post_credits)
autoskip_types=
# Countdown to Skip button hiding
skip_button_timeout=3
# Minimum segment duration to consider valid:
min_segment_duration=3.0

# Keyboard shortcuts:
# Toggle script on/off
toggle_keybind=Ctrl+j
# Trigger skip:
keybind=Tab
# Cycle providers
provider_keybind=Ctrl+p

# Segment types to detect and allow skipping:
skip_intro=yes
skip_recap=yes
skip_outro=yes
skip_preview=yes
skip_post_credits=yes

# Timestamps Submission (Provider API key required):
# Master toggle
enable_submission=yes
# Keybinding to open/close the submission overlay.
submission_keybind=Ctrl+q
# Per-provider submission toggles
theintrodb_submit_enabled=yes
introdb_submit_enabled=yes
skipdb_submit_enabled=yes

# Provider options:
# Per-media-type provider priority
provider_priority_tvshow=introdb,theintrodb,skipdb
provider_priority_movie=introdb,theintrodb,skipdb
provider_priority_anime=aniskip,introdb,theintrodb,skipdb

# Per-provider, per-segment-type toggles
# TheIntroDB
theintrodb_intro_segment=yes
theintrodb_recap_segment=yes
theintrodb_outro_segment=yes
theintrodb_preview_segment=yes
# IntroDB
introdb_intro_segment=yes
introdb_recap_segment=yes
introdb_outro_segment=yes
introdb_preview_segment=yes
introdb_post_credits_segment=yes
# SkipDB
skipdb_intro_segment=yes
skipdb_recap_segment=yes
skipdb_outro_segment=yes
skipdb_preview_segment=yes
# AniSkip
aniskip_intro_segment=yes
aniskip_outro_segment=yes
aniskip_recap_segment=yes

# Anime numbering
anime_episode_numbering=tvdb
aniskip_duration_tolerance=15

# Timing offsets (in seconds):
start_offset=0.0
end_offset=0.0
# Extend outro to fill a empty gap.
outro_end_gap=5.0
# Merge providers:
merge_providers=yes

# Optional API Keys:
# TheIntroDB API key
theintrodb_api_key=
# IntroDB API key
introdb_api_key=
# SkipDB API key 
skipdb_api_key=
# TMDb API key:
tmdb_api_key=

# OSD Button Settings:
# Button Position:
button_position=bottom-right
# Button Margins:
button_margin_x=60
button_margin_y=120
# Button Dimensions & Font:
button_width=220
button_height=56
button_font_size=24
button_font=mpv-osd
# Button Visual Colors:
accent_color=5ba3f0
bg_color=0A0A0A
text_color=FFFFFF
hint_color=AAAAAA
button_color_by_segment=yes

# OSD message upon skipping:
show_osd_message=yes
osd_message_duration=2.0

# Colored segments:
# Master toggle for coloured seekbar segment markers
show_colored_segments=yes
# Per-type marker toggles
show_colored_intro_segments=yes
show_colored_recap_segments=yes
show_colored_outro_segments=yes
show_colored_preview_segments=yes
show_colored_post_credits_segments=yes

# Insert segment type as a chapter:
mark_chapters=yes
# Name for chapter created:
default_chapter_title=Chapter

# Chapter-based skipping:
# Master toggle 
chapter_skip_enabled=yes
# Per-category toggles
chapter_skip_intro=yes
chapter_skip_outro=yes
chapter_skip_recap=yes
chapter_skip_preview=yes
# Keyword lists
# Short keywords (<=3 chars) match entire labels, optionally numbered (OP, ED2, ED 2).
# Longer keywords match whole words/phrases; punctuation is treated as spaces.
chapter_skip_keywords_intro=intro,introduction,opening,op,theme,title sequence
chapter_skip_keywords_outro=ed,ending,outro,credits,end credits,closing
chapter_skip_keywords_recap=recap,previously
chapter_skip_keywords_preview=preview,next episode
# Sanity bounds for chapter duration
chapter_skip_min_duration=10.0
chapter_skip_max_duration=600.0
# Overlap threshold
chapter_skip_overlap_threshold=0.5

# HTTP network request timeout:
request_timeout=8
# Enable debug logging in mpv terminal:
debug_mode=no
```
---

## TO-DO
- [x] Add IntroDB movies.
- [x] Add Per-media type, provider priority.
- [x] Add Timestamps Submission.
- [x] Add Colored segments support to other osc.
  - [x] uosc
- [x] Add ani-cli support.
- [x] Add AniSkip.

## Changelog

Click [Here](https://github.com/JumpSkip/mpv-jumpskip/wiki/Changelog)

## Contributing

Suggestions and contributions are welcome. Feel free to open an [issue](https://github.com/JumpSkip/mpv-jumpskip/issues) or submit a [pull request](https://github.com/JumpSkip/mpv-jumpskip/pulls).
