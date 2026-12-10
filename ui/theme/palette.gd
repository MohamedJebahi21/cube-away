extends RefCounted
## Shared Soft Toy design tokens. Keep screen-specific drawing out of this file.

const BG := Color("#FBF3E4")
const SURFACE := Color("#FFFFFF")
const SURFACE_SUNK := Color("#F1E4CC")
const INK := Color("#4A3A33")
const MUTED := Color(0.290196, 0.227451, 0.2, 0.6)
const BORDER := Color("#ECDCC0")
const EDGE_SOFT := Color("#E3CFAC")
const CORAL := Color("#FF7A6B")
const CORAL_EDGE := Color("#D9584B")
const MINT := Color("#7FD9B8")
const MINT_EDGE := Color("#52B592")
const BUTTER := Color("#FFD66B")
const BUTTER_EDGE := Color("#E0B23F")
const SKY := Color("#86C5F4")
const SKY_EDGE := Color("#5EA3D6")
const STAR := Color("#F0B429")
## Unearned star outline; readable on white cards (EDGE_SOFT was too faint).
const STAR_EMPTY := Color("#A8916E")
const OVERLAY := Color(0.290196, 0.227451, 0.2, 0.45)
const SHADOW := Color(0.788235, 0.654902, 0.478431, 0.35)

const RADIUS_SMALL := 16
const RADIUS_MEDIUM := 24
const RADIUS_CARD := 28
const RADIUS_PILL := 999

const SIZE_DISPLAY := 56
const SIZE_H1 := 40
const SIZE_H2 := 30
const SIZE_BODY := 26
const SIZE_META := 22
const SIZE_BUTTON := 34
const TOUCH_TARGET := 96
const LARGE_TOUCH_TARGET := 120
const ICON_BUTTON_SIDE := 104
const ICON_GLYPH_SIZE := 34
const ICON_CAPTION_SIZE := 22

const EDGE_BUTTON := 12
const EDGE_CARD := 8
const EDGE_PRESSED := 5

const PALETTE: Array[Color] = [CORAL, MINT, BUTTER, SKY]
const PALETTE_EDGES: Array[Color] = [CORAL_EDGE, MINT_EDGE, BUTTER_EDGE, SKY_EDGE]
