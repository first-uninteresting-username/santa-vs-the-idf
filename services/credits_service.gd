class_name CreditsService
extends RefCounted
## Required attribution and MIT notice text (docs/ASSET_LICENSES.md Section 5, REQ-AUDIO-004/005).
## The sensitive original title appears only here and in the license record/manifest.

const ARTIST_NAME: String = "Raven Vector (TheRavenVector)"
const ARTIST_URL: String = "https://www.youtube.com/@TheRavenVector/videos"
const COPYRIGHT_LINE: String = "Copyright (c) 2026 Raven Vector / TheRavenVector"
const TRACK_CREDITS: Array[Dictionary] = [
	{
		"exact_title": "Santa VS the IDF official ost - Main Menu",
		"label": "Main Menu",
		"attribution": "\"Main Menu\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
	{
		"exact_title": "Santa VS the IDF official^2st - CLAUS",
		"label": "CLAUS",
		"attribution": "\"CLAUS\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
	{
		"exact_title": "Santa VS the... IDF? ost - Third Party",
		"label": "Third Party",
		"attribution": "\"Third Party\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
	{
		"exact_title": "Santa VS the IDF official ost - NEGA-Santa (ATNAS)",
		"label": "NEGA-Santa (ATNAS)",
		"attribution": "\"NEGA-Santa (ATNAS)\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
	{
		"exact_title": "Santa VS the... IDF?.. ost - The Great Ally",
		"label": "The Great Ally",
		"attribution": "\"The Great Ally\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
	{
		"exact_title": "Santa VS the IDF official ost - THE IRON DOME",
		"label": "THE IRON DOME",
		"attribution": "\"THE IRON DOME\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
	{
		"exact_title": "Santa VS the IDF official ost - IDF Theme",
		"label": "IDF Theme",
		"attribution": "\"IDF Theme\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
	{
		"exact_title": "Santa VS the IDF official ost - Jewist Space Laser Bossfight",
		"label": "The Orbital Lance / Space Laser Bossfight",
		"attribution": "\"Jewist Space Laser Bossfight\" by Raven Vector / TheRavenVector, used under the MIT License",
	},
]


static func required_credit_block() -> String:
	return "Music by Raven Vector (TheRavenVector)\n%s\n\n\"Main Menu\", \"CLAUS\", \"Third Party\", \"NEGA-Santa (ATNAS)\", \"The Great Ally\",\n\"THE IRON DOME\", \"IDF Theme\", and \"Jewist Space Laser Bossfight\"\nare used under the MIT License, with credit to the artist and each track." % ARTIST_URL


static func mit_license_text() -> String:
	return "MIT License\n\n%s\n\nPermission is hereby granted, free of charge, to any person obtaining a copy\nof this software and associated documentation files (the \"Software\"), to deal\nin the Software without restriction, including without limitation the rights\nto use, copy, modify, merge, publish, distribute, sublicense, and/or sell\ncopies of the Software, and to permit persons to whom the Software is\nfurnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all\ncopies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR\nIMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,\nFITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE\nAUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER\nLIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,\nOUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE\nSOFTWARE." % COPYRIGHT_LINE


static func track_credit_lines() -> String:
	var lines: PackedStringArray = []
	for i: int in TRACK_CREDITS.size():
		var entry: Dictionary = TRACK_CREDITS[i]
		lines.append("%d. \"%s\" (in-game: %s)\n   %s" % [
			i + 1, String(entry["exact_title"]), String(entry["label"]), String(entry["attribution"]),
		])
	return "\n".join(lines)


static func full_credits_text() -> String:
	return "SANTA VS THE IDF\n\nDesign, code, and procedural placeholder audio:\nSanta vs the IDF project contributors\n\nMUSIC\n%s\n\nTRACKS USED (EXACT ORIGINAL TITLES)\n%s\n\nLICENSE\n%s\n\nBUILD NOTE\nGreybox art and procedural sound effects are pre-release placeholders.\nLicensed audio masters must be imported and reviewed before release." % [required_credit_block(), track_credit_lines(), mit_license_text()]


static func validate_required_text(text: String) -> PackedStringArray:
	var errors: PackedStringArray = []
	if not text.contains("Raven Vector (TheRavenVector)"):
		errors.append("credits missing artist name")
	if not text.contains(ARTIST_URL):
		errors.append("credits missing artist channel link")
	if not text.contains("MIT License"):
		errors.append("credits missing MIT License statement")
	if not text.contains("Copyright (c) 2026 Raven Vector / TheRavenVector"):
		errors.append("credits missing adopted copyright line")
	for title: String in [
		"\"Main Menu\"", "\"CLAUS\"", "\"Third Party\"", "\"NEGA-Santa (ATNAS)\"",
		"\"The Great Ally\"", "\"THE IRON DOME\"", "\"IDF Theme\"",
		"\"Jewist Space Laser Bossfight\"",
	]:
		if not text.contains(title):
			errors.append("credits missing exact title %s" % title)
	return errors
