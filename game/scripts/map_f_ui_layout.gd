class_name MapFUiLayout
extends RefCounted

## Design-space layout tokens only; no state, input or presentation framework.
const DESIGN_SIZE := Vector2(1920.0, 1080.0)
const SAFE_MARGIN := 32
const PANEL_PADDING := 24
const COMPACT_PADDING := 16
const GAP := 16
const SMALL_GAP := 8
# Full-page reading/setup content keeps a further 16px breathing room.
const PAGE_MARGIN := SAFE_MARGIN + GAP
const PAGE_WIDTH := 1920 - PAGE_MARGIN * 2
const PRIMARY_HEIGHT := 64
const COMPACT_HEIGHT := 48
const HAND_CAPACITY := 6
const HAND_CARD_SIZE := Vector2(154.0, 100.0)
const HAND_WIDTH := COMPACT_PADDING * 2 + HAND_CAPACITY * 154 + (HAND_CAPACITY - 1) * SMALL_GAP
const HAND_HEIGHT := COMPACT_PADDING * 2 + 28 + SMALL_GAP + 100
const EMPTY_HAND_HEIGHT := COMPACT_PADDING * 2 + 28
const PROMPT_MIN_HEIGHT := 48
const ACTION_SIZE := Vector2(448.0, 116.0)
# 2 x 296px choices + one group gap + 24px padding on both sides.
const ROUTE_SIZE := Vector2(656.0, 400.0)
const ROUTE_CONTENT_WIDTH := 608

static func centered_rect(preferred: Vector2, canvas: Vector2 = DESIGN_SIZE) -> Rect2:
	var available := (canvas - Vector2.ONE * float(SAFE_MARGIN * 2)).max(Vector2.ZERO)
	var extent := preferred.min(available)
	return Rect2((canvas - extent) * 0.5, extent)
