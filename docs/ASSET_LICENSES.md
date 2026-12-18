# Asset Licenses and Provenance

This file records third-party assets used by **Santa vs the IDF**. Music rights were reviewed on 2026-12-17 from the public YouTube channel descriptions and the channel's *Santa VS The IDF* playlist.

## 1. Music source and license summary

| Field | Value |
| --- | --- |
| Channel | Raven Vector (`@TheRavenVector`) |
| Channel URL | <https://www.youtube.com/@TheRavenVector/videos> |
| Channel ID | `UC4zCWYB-MTo6-eFMHKyQryw` |
| Playlist used | *Santa VS The IDF* (`PLSsRRSC7JJJQ`) |
| Tracks used | 8 (the complete visible *Santa VS The IDF* playlist) |
| License stated in descriptions | MIT License |
| SPDX identifier | `MIT` |
| Copyright line | Raven Vector / TheRavenVector (adopted by project decision `D-011`) |
| License notice | Standard MIT text bundled in the shipped credits or license file |
| Required attribution | Credit Raven Vector / TheRavenVector and the song title on every track |
| Review method | Public playlist/watch pages, YouTube RSS feed, and `yt-dlp 2026.11.23 --skip-download` metadata check |

Each of the 8 in-scope video descriptions contains the sentence `Free to use under MIT License`. Four add the clarification `(Free to use for whatever, just credit me and the song)`: *CLAUS*, *Third Party*, *The Great Ally*, and *Main Menu*. The other four state only `Free to use under MIT License`; the project applies the same artist-and-title credit to all 8 as the MIT attribution policy. Under the stated MIT terms, the music may be used, copied, modified (including cutting and looping), distributed, and monetized, provided the artist and track are credited.

The descriptions do not include the full MIT license text or a separate copyright-holder line. Under decision `D-011`, the project adopts the standard MIT license text with the copyright line `Raven Vector / TheRavenVector` and includes it in the shipped credits or bundled license file. Verifying that the sensitive-title track's audio contains no hateful lyrics, samples, or spoken content remains a pre-release gate.

## 2. Cleared tracks

Playlist URL: <https://www.youtube.com/playlist?list=PLSsRRSC7JJJQ>

| Video ID | Exact original upload title | Length | Published (UTC) | Game use | License statement in description |
| --- | --- | --- | --- | --- | --- |
| `CInALp4d-YI` | [Santa VS the IDF official ost - Main Menu](https://www.youtube.com/watch?v=CInALp4d-YI) | 1:51 | 2026-12-12 | Main menu and results | Free to use under MIT License |
| `sPIpFopR400` | [Santa VS the IDF official^2st - CLAUS](https://www.youtube.com/watch?v=sPIpFopR400) | 2:04 | 2026-12-15 | Level 1-1, "CLAUS" | Free to use under MIT License (Free to use for whatever, just credit me and the song) |
| `RKMGnTKMoGo` | [Santa VS the... IDF? ost - Third Party](https://www.youtube.com/watch?v=RKMGnTKMoGo) | 2:06 | 2026-12-16 | Level 1-2, "Third Party" | Free to use under MIT License (Free to use for whatever, just credit me and the song) |
| `hua533TQ0YI` | [Santa VS the IDF official ost - NEGA-Santa (ATNAS)](https://www.youtube.com/watch?v=hua533TQ0YI) | 2:02 | 2026-12-12 | Level 1-3 and boss NEGA-Santa (ATNAS) | Free to use under MIT License |
| `36U_5GN0jeA` | [Santa VS the... IDF?.. ost - The Great Ally](https://www.youtube.com/watch?v=36U_5GN0jeA) | 1:57 | 2026-12-17 | Level 2-1, "The Great Ally" | Free to use under MIT License (Free to use for whatever, just credit me and the song) |
| `r5q332Mxf-M` | [Santa VS the IDF official ost - THE IRON DOME](https://www.youtube.com/watch?v=r5q332Mxf-M) | 1:59 | 2026-12-14 | Level 2-2 and boss The Iron Dome | Free to use under MIT License |
| `uNPBX36npyI` | [Santa VS the IDF official ost - IDF Theme](https://www.youtube.com/watch?v=uNPBX36npyI) | 2:04 | 2026-12-13 | Level 3-1, "IDF Theme" | Free to use under MIT License |
| `pO6ysVryL7I` | [Santa VS the IDF official ost - Jewist Space Laser Bossfight](https://www.youtube.com/watch?v=pO6ysVryL7I) | 1:49 | 2026-12-12 | Level 3-2 and boss The Orbital Lance (see Section 4) | Free to use under MIT License |

Notes:

- The exact original upload title is preserved in this log and in required credits. In-game level/boss names may use the neutral titles in the table's Game use column.
- The `^2st` spelling in the CLAUS upload title and the punctuation in the *Third Party* and *The Great Ally* upload titles are reproduced exactly as published.
- Track lengths are rounded from the public metadata and are not loop lengths. Loop start/end points must be authored per track after the audio master is obtained and recorded in the music manifest.
- The track uses have a one-to-one provisional mapping: 1 main-menu track + 4 non-boss level tracks + 3 boss/level tracks = the 8 tracks in the playlist.
- Audio masters use the best available public source covered by the MIT grant (lossless if offered, otherwise the highest-quality stream), per `D-012`. Record the source format, bitrate, checksum, loop points, and any edits in the manifest.

## 3. Excluded uploads

These channel uploads are deliberately **not** used:

| Upload | Video ID | Reason |
| --- | --- | --- |
| QYLTYR series: "Identity", "Wrath", "S.A.V.E", "SYNDICATE", "Passion & Death" | — | Separate QYLTYR series, outside the *Santa VS The IDF* soundtrack scope. Not included in this game's music plan. |
| "building bullshit" | `yJ1tGyhjjOo` | Non-music upload with no license statement in its description. Not cleared for use. |

Do not add a new track to the game until its license evidence is checked and recorded in this file.

## 4. Sensitive title handling

The original upload title `Santa VS the IDF official ost - Jewist Space Laser Bossfight` contains a term that invokes an antisemitic conspiracy trope. It remains in the license log and required attribution because it is the track's published title, but it is **not** used as an in-game boss, level, faction, marketing term, or user-facing label.

- In-game name for the boss and its level: **The Orbital Lance**
- The original title may appear only in the music manifest, license record, and credits where attribution requires the exact track title.
- Before shipping, confirm the audio itself contains no hateful lyrics, samples, or spoken content (pre-release gate under `D-011`). A title check alone cannot verify the audio content.
- This rule is also recorded in `AGENTS.md` Section 4 and `docs/GAME_SPEC.md` Sections 1.3 and 12.

## 5. Required credit block

The in-game credits and launch page (or bundled credits file) must include at least:

```text
Music by Raven Vector (TheRavenVector)
https://www.youtube.com/@TheRavenVector/videos

"Main Menu", "CLAUS", "Third Party", "NEGA-Santa (ATNAS)", "The Great Ally",
"THE IRON DOME", "IDF Theme", and "Jewist Space Laser Bossfight"
are used under the MIT License, with credit to the artist and each track.
```

Decision `D-011` adopts the standard MIT license text and the copyright line `Raven Vector / TheRavenVector`. The shipped credits or a bundled license file must include the following notice, and the sensitive-title track's audio must pass content review before release. Do not represent the music as original work or remove the artist credit.

```text
MIT License

Copyright (c) 2026 Raven Vector / TheRavenVector

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## 6. Audio provenance checklist

Before a track enters a build, record all of the following in the music manifest:

- [x] Exact original title, video ID, source URL, and artist credit
- [x] License statement quote and review date from this file
- [x] Audio master source, file format, bitrate, and checksum
- [x] Loop start/end points and any cuts or edits
- [x] Whether stems or adaptive layers were created
- [x] File name in the repository or external asset staging area
- [x] Confirmation that the track is used only in its assigned slot or that the spec has been updated

## 7. Implementation status (2026-12-18)

- `data/music_manifest.json` contains all 8 in-scope tracks with exact original titles, in-game labels, video IDs, source URLs, artist credit, SPDX `MIT`, evidence quotes, review date, allowed uses, attribution text, source format/bitrate/checksum, output audio format/checksum, duration, loudness, gain, loop points, edits/stems, preload groups, and `audio_file` paths.
- All 8 licensed audio masters are bundled at `assets/music/<filename_slug>.ogg` (Ogg Vorbis q5, 48 kHz stereo; 15.5 MB total) and are loaded by `AudioService` with full-track looping and manifest `gain_db`.
- The user confirmed the soundtrack files are licensed under MIT on 2026-12-18. The masters were acquired from the exact YouTube video IDs above using the best public `bestaudio` stream (format 251, WebM/Opus, 48 kHz stereo; lossless masters were not offered), then transcoded to Ogg Vorbis q5 with no cuts. Source and output SHA-256 checksums, source/output bitrates, measured EBU R128 loudness, true peak, and playback gain are recorded in the manifest.
- The manifest validation code checks exact titles against this license record and enforces that the sensitive original title is not used in level IDs, title keys, enemy/weapon definitions, track IDs, filename slugs, in-game labels, or locale strings. `AssetRegistry` also verifies the bundled audio file exists and its checksum is present; the data test verifies every bundled file's SHA-256 matches the manifest and decodes as a full-length looping `AudioStreamOggVorbis`.
- `CreditsService` (in-game Credits panel) and `deploy/launch_credits.html` (injected into the exported launch page) contain the artist credit, channel link, all 8 exact original titles, per-track attribution, and the standard MIT notice with `Copyright (c) 2026 Raven Vector / TheRavenVector`.
- `D-011` automated content check: the sensitive-title track (`orbital_lance.ogg`) was transcribed with `whisper.cpp` `tiny.en` and `base.en`; both returned only music markers (`(upbeat music)` / `[Music]`) and no lyrics or spoken samples. A human listening pass remains recommended before final release.
- The provenance checklist in Section 6 is complete for all 8 bundled masters.

## 8. Imported masters (2026-12-18)

All source streams: YouTube `bestaudio` format 251, `matroska,webm` / Opus, 48 kHz stereo, 126.0–141.9 kbps, no cuts, full-track end-to-start loop, playback gain targeted to -16 LUFS with a -1 dBFS true-peak cap. File edits: transcoded to Ogg Vorbis q5 (48 kHz stereo) with playback gain in the manifest; stems: none.

| Track ID | In-game label | File | Duration (s) | Loudness / gain | Output SHA-256 |
| --- | --- | --- | --- | --- | --- |
| `main_menu` | Main Menu | `assets/music/main_menu.ogg` | 110.840 | -9.2 LUFS / -6.8 dB | `sha256:22cdc96f53853eeb1c6df6ca6207134f87119191ea1c1645f2a4247564c2a005` |
| `claus` | CLAUS | `assets/music/claus.ogg` | 124.273 | -14.8 LUFS / -1.2 dB | `sha256:f0f58a27487a843aab6c8eab38fbecaa0812a9f63793f0f8e6b83de03cdd6a4c` |
| `third_party` | Third Party | `assets/music/third_party.ogg` | 125.643 | -16.6 LUFS / +0.6 dB | `sha256:d3a10f47b8685fa737be4a3a924944ea52d586ea4261495072dcd87c5a32fff2` |
| `negasanta_atnas` | NEGA-Santa (ATNAS) | `assets/music/negasanta_atnas.ogg` | 122.392 | -16.0 LUFS / -1.2 dB | `sha256:c3a76268bfc0f53cb5cd5a9c23b906223162e49de21f0e742f3ecbe3c0e1b54c` |
| `great_ally` | The Great Ally | `assets/music/great_ally.ogg` | 116.518 | -15.3 LUFS / -0.7 dB | `sha256:56b9989c4b8c184456af2a7dbd4087a5d0891757b2f8473a691e9646a83b16ad` |
| `iron_dome` | THE IRON DOME | `assets/music/iron_dome.ogg` | 119.072 | -14.1 LUFS / -2.0 dB | `sha256:4431a3ec3513bcca00ef9e80a89f568c562613330eab2926e6cca23fb7251ca4` |
| `idf_theme` | IDF Theme | `assets/music/idf_theme.ogg` | 123.995 | -15.8 LUFS / -1.3 dB | `sha256:e946c914ab575791c46666cf7da656b0c063bf4e21ed2d85525b2d39fb192fec` |
| `orbital_lance_bossfight` | Space Laser Bossfight | `assets/music/orbital_lance.ogg` | 109.412 | -13.0 LUFS / -3.0 dB | `sha256:e494994e595b63d0c05fe7cf76227afa4850e294f8aaa19c9603221d9ee102e9` |

Source stream SHA-256 checksums and bitrates are recorded per track in `data/music_manifest.json` (`source_checksum`, `source_bitrate_kbps`, `source_format`, `source_duration_seconds`).
