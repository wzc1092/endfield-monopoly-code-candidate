extends Control

## REBUILD01 routes junction preview/confirmation separately from menu focus.
## Keyboard/pad menus share native controls; teams/deities and remapping follow.

const Graph = preload("res://scripts/map_f_runtime_graph.gd")
const Rules = preload("res://scripts/map_f_first_match_rules.gd")
const Match = preload("res://scripts/map_f_match_state.gd")
const SaveStore = preload("res://scripts/map_f_save_store.gd")
const SaveSummary = preload("res://scripts/map_f_save_summary.gd")
const SessionDialog = preload("res://scripts/map_f_session_dialog.gd")
const BoardView = preload("res://scripts/map_f_board_view.gd")
const CardTile = preload("res://scripts/map_f_card_tile.gd")
const DiceRollOverlay = preload("res://scripts/map_f_dice_roll_overlay.gd")
const ServicePanel = preload("res://scripts/map_f_service_panel.gd")
const BuildingPreview = preload("res://scripts/map_f_building_preview.gd")
const ActionToast = preload("res://scripts/map_f_action_toast.gd")
const MapGuide = preload("res://scripts/map_f_map_guide.gd")
const DisplaySettings = preload("res://scripts/map_f_display_settings.gd")
const InputRouter = preload("res://scripts/map_f_input_router.gd")
const MenuFocus = preload("res://scripts/map_f_menu_focus.gd")
const PauseMenu = preload("res://scripts/map_f_pause_menu.gd")
const Handbook = preload("res://scripts/map_f_handbook.gd")
const HandbookContent = preload("res://scripts/map_f_handbook_content.gd")
const TurnBanner = preload("res://scripts/map_f_turn_banner.gd")
const MatchJournal = preload("res://scripts/map_f_match_journal.gd")
const EventResult = preload("res://scripts/map_f_event_result.gd")
const RentResult = preload("res://scripts/map_f_rent_result.gd")
const ServiceResult = preload("res://scripts/map_f_service_result.gd")
const TurnIncomeResult = preload("res://scripts/map_f_turn_income_result.gd")
const BasicCardResult = preload("res://scripts/map_f_basic_card_result.gd")
const DayCloseResult = preload("res://scripts/map_f_day_close_result.gd")
const HotseatGate = preload("res://scripts/map_f_hotseat_gate.gd")
const DivineNotice = preload("res://scripts/map_f_divine_notice.gd")
const DivineEntrance = preload("res://scripts/map_f_divine_entrance.gd")
const ControlPresentation = preload("res://scripts/map_f_control_presentation.gd")
const UtilityPresentation = preload("res://scripts/map_f_utility_presentation.gd")
const EstatePresentation = preload("res://scripts/map_f_estate_presentation.gd")
const SupplyPresentation = preload("res://scripts/map_f_supply_presentation.gd")
const DivinePortraits = preload("res://scripts/map_f_divine_portraits.gd")
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const DesignFrame = preload("res://scripts/map_f_design_frame.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")
const GuideSheet = preload("res://scripts/map_f_guide_sheet.gd")
const ResultDecor = preload("res://scripts/map_f_result_decor.gd")
const FinalSettlement = preload("res://scripts/map_f_final_settlement.gd")
const DEFAULT_DISPLAY_PATH := "user://display.cfg"
const CHARACTER_PORTRAITS := {
	"陈千语": preload("res://assets/ui/character_portraits/chen_qianyu.png"),
	"佩丽卡": preload("res://assets/ui/character_portraits/perlica.png"),
	"提弗洛斯": preload("res://assets/ui/character_portraits/typhoeus.png"),
	"管理员": preload("res://assets/ui/character_portraits/female_penguin_admin.png"),
}
const CHARACTER_ROSTER: Array[String] = ["陈千语", "佩丽卡", "提弗洛斯", "管理员"]
const PLAYER_SEAT_COLORS := [Color("f3bd60"), Color("65bfdc"), Color("c394dc"), Color("84c2a6")]
const PLAYER_SEAT_COLOR_NAMES := ["琥珀", "湖蓝", "兰紫", "青绿"]
const CHARACTER_TALENT_TEXT := {
	"陈千语": "自有普通据点收租 +20%",
	"佩丽卡": "免除道路随机事件的负现金效果",
	"提弗洛斯": "卡店八折；离店手牌未满补一张卡",
	"管理员": "随意门／免费卡后补对应骰子",
}
const CARD_LABELS := {"REMOTE_DIE":"遥控骰子", "SUPER_DIE":"超级骰子", "MACHINE_WORKER":"机器工人", "FREE":"免费缴租", "PRICE_HIKE":"涨价卡", "PORTAL":"随意门", "TURTLE":"乌龟卡", "REVERSE":"转向卡", "STAY":"停留卡", "INVITE_GOD":"请神卡", "DISMISS_GOD":"送神卡", "RECOVERY":"恢复卡", "PURCHASE":"购地卡", "SWAP_HOUSE":"换屋卡", "CONVERT_LARGE":"改建卡", "DIVINE_FAVOR":"神眷卡", "HIBERNATE":"冬眠卡", "SLEEPWALK":"梦游卡"}
const CARD_DESCRIPTIONS := {
	"REMOTE_DIE":"回合开始选 1–6 点；确认耗卡，按 GO 按该点数前进。确认前取消不耗卡。", "SUPER_DIE":"回合开始选 1–12 点；确认耗卡，按 GO 按该点数前进。确认前取消不耗卡。",
	"MACHINE_WORKER":"选择自己未满级的普通据点，确认耗卡并免费升 1 级；无合法目标不能用。", "FREE":"普通据点租金提交前消耗一张：免本笔租金。",
	"PRICE_HIKE":"下一笔成功收取的普通地产租金 +50%；免费免租或租金破产不消耗加成。", "PORTAL":"选择非起点的公开功能格；确认耗卡，前往并处理新落点。",
	"TURTLE":"选择5格道路范围内角色，接下来3次正常行走最多1步。武神同行范围增加3格；次数不叠加。",
	"REVERSE":"选择5格道路范围内角色，令其下一次行走转向；当前位置不变。武神同行范围增加3格。",
	"STAY":"选择5格道路范围内角色，跳过其下一次正常行走；仍可在准备阶段用牌，不重复触发脚下地块。武神同行范围增加3格。",
	"INVITE_GOD":"邀请道路距离最近、尚未同行的现存干员。原同行干员退场；继承新干员的剩余次数，不重复发放首附奖励。",
	"DISMISS_GOD":"选择5格道路范围内角色，送走其当前同行干员。不会解除乌龟或停留；武神同行范围增加3格。",
	"RECOVERY":"解除自己或5格内队友的一项控制状态；其他状态和同行干员保留，不补发回合。武神同行范围增加3格。",
	"PURCHASE":"支付公开报价，购入5格内无主或对手地产。保留建筑类型与等级；不能购买自己或队友的土地。武神同行范围增加3格。",
	"SWAP_HOUSE":"先选自己的住宅，再选5格内对手的住宅，交换建筑等级。两处土地的主人不变，不支付现金；武神同行范围增加3格。",
	"CONVERT_LARGE":"选择5格内已建成的大型地产，将其改为另一类建筑，保留等级和地权。旧研究成果会取消，新研究从零开始；武神同行范围增加3格。",
	"DIVINE_FAVOR":"选择全图一位现存来访干员，转来与你同行。保留其剩余次数，已领取的首次奖励不会重复发放；原同行会退场。",
	"HIBERNATE":"选择全图一位活跃角色，使其冬眠2次正常行动，期间跳过移动，不能用牌或主动经营；收租与研究照常。冬眠和梦游互相替换，不叠加。",
	"SLEEPWALK":"选择5格内对手，使其梦游2次正常行动。照常掷骰，由系统选择合法路线，不能用牌或主动经营；必须支付的租金照常。武神同行范围增加3格。",
}
const LARGE_BUILDING_LABELS := {"COMMERCIAL_CENTER":"商业中心", "ENERGY_CENTER":"能源中心", "RESEARCH_INSTITUTE":"研究所", "PARK":"公园"}
const FUNCTION_TARGET_LABELS := {"FN-SHOP-01":"北区卡牌商店", "FN-SHOP-02":"中区卡牌商店", "FN-BANK-01":"南区银行", "FN-BANK-02":"中区银行", "FN-MAGIC-01":"中区魔法屋", "FN-MAGIC-02":"东区魔法屋", "FN-EVENT-01":"西北随机事件", "FN-EVENT-02":"北区随机事件", "FN-EVENT-03":"中区随机事件", "FN-EVENT-04":"东区随机事件"}
const TALENT_TRIGGER_LABELS := {"CARD_SHOP_EXIT":"提弗洛斯离店补卡", "NEGATIVE_CASH_ROAD_EFFECT":"佩丽卡免除负现金事件", "PORTAL":"管理员随意门补超级骰子", "FREE_RENT":"管理员免费缴租补遥控骰子"}
const PHASE_LABELS := {"TURN_START_CARD_WINDOW":"回合开始", "ROLL_DIE":"掷骰", "WAIT_ROUTE_CHOICE":"选择路线", "RESOLVE_FINAL_LANDING":"落点结算", "END_TURN":"结束回合", "MATCH_FINISHED":"本局结算"}
const FUNCTION_TYPE_LABELS := {"START":"起点", "CARD_SHOP":"卡牌商店", "BANK":"银行", "MAGIC_HOUSE":"魔法屋", "RANDOM_EVENT":"随机事件"}
const PRESET_LABELS := {"QUICK":"快速局", "STANDARD":"标准局", "LONG":"长局"}
const RESULT_REASON_LABELS := {"DAY_LIMIT":"达到本局天数上限", "LAST_SURVIVOR":"最后存活者", "LAST_TEAM_STANDING":"只剩一支队伍", "ALL_BANKRUPT":"全员破产"}

var match_state
var status: Label
var actions: HFlowContainer
var board: Control
var board_scroll: ScrollContainer
var preview_panel: MapF3DPreviewPanel
var preview_toggle: Button
var hud_day: Label
var hud_turn: Label
var hud_players: VBoxContainer
var hud_hand: HBoxContainer
var hud_hand_title: Label
var hud_hand_panel: PanelContainer
var setup_choices: GridContainer
var setup_overlay: Control
var _result_decor: Control
var setup_title: Label
var setup_message: Label
var _display_return_pause := false
var _overview_bar: PanelContainer
var setup_config_host: VBoxContainer
var setup_help_actions: HBoxContainer
var setup_actions_host: VBoxContainer
var game_actions_host: VBoxContainer
var game_hud: Control
var context_panel: PanelContainer
var dice_overlay: Control
var service_panel: Control
var action_toast: Control
var match_journal: Control
var selected_preset := "STANDARD"
var selected_human_count := 1
var selected_match_mode := "FFA"
var selected_team_ids: Array[int] = [0, 1, 0, 1]
var selected_player_ids: Array[String] = ["陈千语", "佩丽卡", "提弗洛斯", "管理员"]
var selected_player_colors: Array[String] = ["f3bd60", "65bfdc", "c394dc", "84c2a6"]
# Lobby-only confirmation state; never written into the saved match or rules.
var _setup_confirmed_ids: Array[String] = ["", "", "", ""]
var _setup_active_seat := 0
var _setup_preview_character := ""
var _setup_editor_open := true
var _setup_feedback := ""
var _setup_selection_host: Control
var action_feedback_enabled := true
var last_roll_value := 0
var _busy := false
var _ai_turn_pending := false
var _service_confirm_callback := Callable()
var _service_cancel_callback := Callable()
var _service_item_callback := Callable()
var _service_feedback := ""
var _pending_action_toast: Dictionary = {}
var _pending_road_result: Dictionary = {}
var _road_auto_ack_key := ""
var _divine_notices: Array[Dictionary] = []
var _divine_entrance
var _divine_entrance_key := ""
var _divine_entrance_steps: Array[Dictionary] = []
var _divine_entrance_total := 0
var _divine_last_event_id := 0
var _control_last_event_id := 0
var _utility_last_event_id := 0
var _estate_last_event_id := 0
var _turn_income_last_event_id := 0
var _day_close_last_event_id := 0
var _hotseat_gate = HotseatGate.new()
var _hotseat_pending: Dictionary = {}
var _hotseat_presented_key := ""
var _hotseat_presented_frame := -1
var _divine_match_id := 0
var _divine_auto_ack_key := ""
var _card_grant_confirm_locked := false
var _supply_seen_result_ids: Dictionary = {}
var _service_confirm_frame := -1
var _overview_hidden_service := false
var _hud_occlusion_cache: Array[Rect2] = []
var _hud_occlusion_elapsed := 0.0
## Only deterministic fixtures set this; normal new games obtain a fresh seed.
var start_seed_override: int = -1
## Fixtures use their own project-local file and never touch the player's save.
var save_path: String = SaveStore.DEFAULT_PATH
var _title_save_summary: Control
var _title_save_payload: Dictionary = {}
var _title_save_payload_path: String = ""
var _title_save_payload_ready: bool = false
var map_guide: Control
var map_guide_button: Button
var map_focus_label: Label
var _map_guide_service_was_visible := false
var display_settings: Control
var display_settings_button: Button
var display_settings_path := DEFAULT_DISPLAY_PATH
var _display_options := {"fullscreen":false, "fps":60}
var _display_fps_locked := false
var _display_service_was_visible := false
var _display_config_warning := ""
var _dice_visual_rng := RandomNumberGenerator.new()
var _session_dialog: SessionDialog
var _session_action := ""
var _session_match
var _save_exit_button: Button
var _session_holds_pause := false
var _session_previous_pause := false
var _previous_auto_accept_quit := true
var _quit_committed := false
var _session_backdrop: ColorRect
var _input_router := InputRouter.new()
var _menu_focus := MenuFocus.new()
var pause_menu: Control
var handbook: Control
var _handbook_return_origin: String = "PAUSE"
var _handbook_return_focus: Control
var _route_selection := ""
var _last_input_device := "KEYBOARD"
var _active_controller_device := -1
var title_overlay: Control
var _guide_sheet: Control
var _setup_frame: Control
var _service_backdrop: ColorRect
var _divine_hud: PanelContainer
var _divine_hud_text: Label
var _result_audio_match_id := 0
var _turn_banner: Control
var _turn_banner_key: String = ""

func _ready() -> void:
	InputRouter.install_menu_bindings()
	Input.joy_connection_changed.connect(_on_controller_connection_changed)
	_previous_auto_accept_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_request_application_close)
	get_window().min_size = Vector2i(1024, 656)
	_dice_visual_rng.randomize()
	get_viewport().gui_embed_subwindows = true
	_session_dialog = SessionDialog.new()
	_session_dialog.name = "SessionChangeConfirmation"
	_session_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	_session_dialog.get_cancel_button().text = "继续当前对局"
	_session_dialog.confirmed.connect(_confirm_session_change)
	_session_dialog.canceled.connect(_cancel_session_change)
	_save_exit_button = _session_dialog.add_button("保存并退出", true, "SAVE_EXIT")
	_save_exit_button.name = "SaveAndExitButton"
	_save_exit_button.hide()
	_session_dialog.custom_action.connect(_on_session_custom_action)
	add_child(_session_dialog)
	# Keep the ordinary desktop launch bounded while respecting an explicit
	# command-line frame cap used by rendering checks or the player.
	# Godot consumes --max-fps before exposing OS.get_cmdline_args().
	_display_fps_locked = Engine.max_fps > 0
	_initialize_display_options()
	_apply_player_theme()
	var background := ColorRect.new()
	background.color = UiTheme.BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var stage := Control.new()
	stage.name = "BoardStage"
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stage)
	preview_panel = MapF3DPreviewPanel.new()
	preview_panel.name = "MapF3DPreviewPanel"
	preview_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(preview_panel)
	board_scroll = ScrollContainer.new()
	board_scroll.name = "BoardScroll"
	board_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_scroll.hide()
	stage.add_child(board_scroll)
	board = BoardView.new()
	board_scroll.add_child(board)
	_build_game_hud()
	_build_setup_overlay()
	_build_title_overlay()
	map_guide = MapGuide.new()
	map_guide.name = "MapGuideOverlay"
	add_child(map_guide)
	map_guide.closed.connect(_on_map_guide_closed)
	map_guide.focus_requested.connect(_on_map_guide_focus)
	display_settings = DisplaySettings.new()
	display_settings.name = "DisplaySettingsOverlay"
	add_child(display_settings)
	display_settings.applied.connect(_on_display_options_applied)
	display_settings.closed.connect(_on_display_settings_closed)
	_session_backdrop = ColorRect.new()
	_session_backdrop.name = "SessionConfirmationBackdrop"
	_session_backdrop.color = Color(0.01, 0.03, 0.06, 0.58)
	_session_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_session_backdrop)
	_session_backdrop.hide()
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.action_requested.connect(_on_pause_action)
	handbook = Handbook.new()
	handbook.name = "InGameHandbook"
	add_child(handbook)
	handbook.closed.connect(_on_handbook_closed)
	_turn_banner = TurnBanner.new()
	_turn_banner.name = "TurnTransitionBanner"
	add_child(_turn_banner)
	_show_setup()
	_show_title()
	get_viewport().size_changed.connect(_queue_hud_occlusion_refresh)

func _build_game_hud() -> void:
	game_hud = DesignFrame.new()
	game_hud.backdrop_enabled = false
	game_hud.name = "GameHud"
	game_hud.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(game_hud)
	var top := Control.new()
	top.name = "TopHud"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_hud.add_child(top)
	UiTheme.place(top, Rect2(Layout.SAFE_MARGIN, Layout.SAFE_MARGIN, Layout.DESIGN_SIZE.x - Layout.SAFE_MARGIN * 2, 336))
	var info_panel := _panel("1b2024e8", "7f898f", 0)
	info_panel.name = "MatchInfoHud"
	info_panel.add_theme_stylebox_override("panel", UiTheme.panel(Color("1b2024e8"), Color("88939a88"), 0, Layout.SMALL_GAP))
	top.add_child(info_panel)
	UiTheme.place(info_panel, Rect2(0, 0, 1320, 64))
	var info_stack := VBoxContainer.new()
	info_stack.add_theme_constant_override("separation", Layout.SMALL_GAP)
	info_panel.add_child(info_stack)
	var info_line := HBoxContainer.new()
	info_line.add_theme_constant_override("separation", Layout.GAP)
	info_stack.add_child(info_line)
	hud_day = Label.new(); hud_day.name = "HudDay"; hud_day.add_theme_font_size_override("font_size", 24); hud_day.add_theme_color_override("font_color", Color("f0f3f1")); info_line.add_child(hud_day)
	var phase_rule := ColorRect.new(); phase_rule.color = UiTheme.ACCENT; phase_rule.custom_minimum_size = Vector2(4, 28); phase_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER; phase_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE; info_line.add_child(phase_rule)
	hud_turn = Label.new(); hud_turn.name = "HudTurn"; hud_turn.add_theme_font_size_override("font_size", 24); hud_turn.add_theme_color_override("font_color", Color("f0f3f1")); hud_turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hud_turn.clip_text = true; info_line.add_child(hud_turn)
	var utility_actions := HBoxContainer.new(); utility_actions.name = "HudUtilityActions"; utility_actions.add_theme_constant_override("separation", Layout.SMALL_GAP); info_line.add_child(utility_actions)
	var overview := ProtocolButton.new(); overview.configure("总览", "overview", "", false, false, 20); overview.tooltip_text = "查看整张棋盘 · F1"; overview.custom_minimum_size = Vector2(104, Layout.COMPACT_HEIGHT); overview.pressed.connect(_camera_overview); utility_actions.add_child(overview)
	var follow := ProtocolButton.new(); follow.configure("跟随", "follow", "", false, false, 20); follow.tooltip_text = "回到当前玩家位置 · F2"; follow.custom_minimum_size = Vector2(104, Layout.COMPACT_HEIGHT); follow.pressed.connect(_camera_follow_player); utility_actions.add_child(follow)
	map_guide_button = ProtocolButton.new(); map_guide_button.name = "MapGuideButton"; (map_guide_button as ProtocolButton).configure("地图资料", "map", "", false, false, 20); map_guide_button.custom_minimum_size = Vector2(144, Layout.COMPACT_HEIGHT); map_guide_button.tooltip_text = "各地归属、建筑作用和功能格，并定位到地图"; map_guide_button.pressed.connect(_open_map_guide); utility_actions.add_child(map_guide_button)
	display_settings_button = ProtocolButton.new(); display_settings_button.name = "DisplaySettingsButton"; (display_settings_button as ProtocolButton).configure("菜单 · P", "menu", "", false, false, 20); display_settings_button.custom_minimum_size = Vector2(132, Layout.COMPACT_HEIGHT); display_settings_button.pressed.connect(func(): _open_pause_menu()); utility_actions.add_child(display_settings_button)
	map_focus_label = Label.new(); map_focus_label.name = "MapFocusLabel"; map_focus_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; map_focus_label.add_theme_font_size_override("font_size", 20); map_focus_label.add_theme_color_override("font_color", Color("d9e1e3")); map_focus_label.hide(); info_stack.add_child(map_focus_label)
	map_focus_label.visibility_changed.connect(func():
		info_panel.offset_bottom = 128 if map_focus_label.visible else 64
		if match_journal != null: match_journal.position.y = Layout.SAFE_MARGIN + info_panel.size.y + Layout.GAP
		_queue_hud_occlusion_refresh()
	)
	var players_panel := _panel("e8ecec", "88939a", 0)
	players_panel.name = "PlayerStatusHud"
	players_panel.add_theme_stylebox_override("panel", UiTheme.panel(Color("1b2024e8"), Color("88939a88"), 0, Layout.SMALL_GAP))
	top.add_child(players_panel)
	UiTheme.place(players_panel, Rect2(1336, 0, 520, 336))
	var player_stack := VBoxContainer.new(); player_stack.add_theme_constant_override("separation", Layout.SMALL_GAP); players_panel.add_child(player_stack)
	var player_title := ProtocolButton.new(); player_title.name = "PublicPlayerAssetsButton"; player_title.configure("", "", "", false, false, 24); player_title.custom_minimum_size = Vector2(0, 36); player_title.tooltip_text = "公开资产 / 查看详情 · F3 · 各席位公开资产、地产和状态；不显示手牌"; player_title.pressed.connect(_open_public_player_book); player_stack.add_child(player_title)
	_protocol_label(player_title, "公开资产   /   查看详情", Rect2(18, 0, 436, 36), 24, UiTheme.INK)
	var column_titles := HBoxContainer.new(); column_titles.add_theme_constant_override("separation", Layout.SMALL_GAP); player_stack.add_child(column_titles)
	for column in [{"text":"席位 / 角色", "width":172}, {"text":"现金", "width":136}, {"text":"存款", "width":136}]:
		var label := Label.new(); label.text = str(column.text); label.custom_minimum_size = Vector2(float(column.width), 20); label.add_theme_font_size_override("font_size", 24); label.add_theme_color_override("font_color", Color("cad2d5")); label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if str(column.text) == "席位 / 角色" else HORIZONTAL_ALIGNMENT_RIGHT; column_titles.add_child(label)
	hud_players = VBoxContainer.new(); hud_players.name = "HudPlayers"; hud_players.add_theme_constant_override("separation", Layout.SMALL_GAP); player_stack.add_child(hud_players)
	_divine_hud = _panel("e8ecec", "88939a", 0); _divine_hud.name = "DivineStatusHud"; game_hud.add_child(_divine_hud); UiTheme.place(_divine_hud, Rect2(Layout.DESIGN_SIZE.x - Layout.SAFE_MARGIN - 364, Layout.SAFE_MARGIN + 336 + Layout.GAP, 364, 150))
	_divine_hud_text = Label.new(); _divine_hud_text.name = "CurrentDivineStatus"; _divine_hud_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _divine_hud_text.add_theme_font_size_override("font_size", 21); _divine_hud.add_child(_divine_hud_text); _divine_hud.hide()
	context_panel = _panel("1b2024de", "88939a88", 0)
	context_panel.name = "ContextOverlay"
	var context_style := UiTheme.panel(Color("1b2024de"), Color("88939a66"), 0, Layout.SMALL_GAP)
	context_style.content_margin_left = Layout.COMPACT_PADDING; context_style.content_margin_right = Layout.COMPACT_PADDING
	context_panel.add_theme_stylebox_override("panel", context_style)
	context_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	context_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	context_panel.offset_left = Layout.SAFE_MARGIN; context_panel.offset_right = Layout.SAFE_MARGIN + Layout.HAND_WIDTH
	game_hud.add_child(context_panel)
	status = Label.new(); status.name = "ContextPrompt"; status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; status.clip_text = false; status.add_theme_font_size_override("font_size", 24); status.add_theme_color_override("font_color", Color("f0f3f1")); context_panel.add_child(status)
	context_panel.minimum_size_changed.connect(_sync_hand_prompt_layout)
	hud_hand_panel = _panel("1b2024ba", "88939a55", 0)
	hud_hand_panel.name = "CardHandHud"
	hud_hand_panel.add_theme_stylebox_override("panel", UiTheme.panel(Color("1b2024ba"), Color("88939a55"), 0, Layout.COMPACT_PADDING))
	hud_hand_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud_hand_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud_hand_panel.offset_left = Layout.SAFE_MARGIN; hud_hand_panel.offset_right = Layout.SAFE_MARGIN + Layout.HAND_WIDTH
	hud_hand_panel.custom_minimum_size.x = Layout.HAND_WIDTH
	hud_hand_panel.resized.connect(_sync_hand_prompt_layout)
	game_hud.add_child(hud_hand_panel)
	var hand_stack := VBoxContainer.new(); hand_stack.add_theme_constant_override("separation", Layout.SMALL_GAP); hud_hand_panel.add_child(hand_stack)
	hud_hand_title = Label.new(); hud_hand_title.text = "手牌"; hud_hand_title.add_theme_font_size_override("font_size", 19); hud_hand_title.add_theme_color_override("font_color", Color("e8ecec")); hand_stack.add_child(hud_hand_title)
	hud_hand = HBoxContainer.new(); hud_hand.name = "HudHand"; hud_hand.custom_minimum_size = Vector2(0, 100); hud_hand.add_theme_constant_override("separation", Layout.SMALL_GAP); hand_stack.add_child(hud_hand)
	_layout_hand_tray(0)
	var action_panel := Panel.new()
	action_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	action_panel.name = "ActionHud"
	action_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	action_panel.offset_left = -Layout.SAFE_MARGIN - Layout.ACTION_SIZE.x; action_panel.offset_top = -Layout.SAFE_MARGIN - Layout.ACTION_SIZE.y; action_panel.offset_right = -Layout.SAFE_MARGIN; action_panel.offset_bottom = -Layout.SAFE_MARGIN
	game_hud.add_child(action_panel)
	game_actions_host = VBoxContainer.new(); game_actions_host.name = "GameActionsHost"; game_actions_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); game_actions_host.alignment = BoxContainer.ALIGNMENT_END; action_panel.add_child(game_actions_host)
	preview_toggle = Button.new(); preview_toggle.name = "PreviewToggle"; preview_toggle.text = "开发格网"; preview_toggle.toggle_mode = true; preview_toggle.toggled.connect(_on_preview_toggled); preview_toggle.hide(); game_hud.add_child(preview_toggle)
	dice_overlay = DiceRollOverlay.new(); dice_overlay.name = "DiceRollOverlay"; game_hud.add_child(dice_overlay)
	_service_backdrop = ColorRect.new()
	_service_backdrop.name = "ServiceBackdrop"
	_service_backdrop.color = Color(0.08, 0.10, 0.12, 0.42)
	_service_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_service_backdrop.hide()
	game_hud.add_child(_service_backdrop)
	service_panel = ServicePanel.new()
	service_panel.hide()
	service_panel.item_selected.connect(_on_service_item_selected)
	service_panel.confirmed.connect(_on_service_confirmed)
	service_panel.cancelled.connect(_on_service_cancelled)
	game_hud.add_child(service_panel)
	service_panel.visibility_changed.connect(_sync_service_chrome)
	action_toast = ActionToast.new()
	game_hud.add_child(action_toast)
	action_toast.position = Vector2(Layout.SAFE_MARGIN, 640)
	game_hud.move_child(action_toast, _service_backdrop.get_index())
	match_journal = MatchJournal.new()
	game_hud.add_child(match_journal)
	match_journal.position = Vector2(Layout.SAFE_MARGIN, Layout.SAFE_MARGIN + 64 + Layout.GAP)
	game_hud.move_child(match_journal, _service_backdrop.get_index())
	match_journal.expanded_changed.connect(func(_expanded: bool): _queue_hud_occlusion_refresh())
	_divine_entrance = DivineEntrance.new()
	game_hud.add_child(_divine_entrance)
	_divine_entrance.finished.connect(_on_divine_entrance_finished)
	_queue_hud_occlusion_refresh()

func _build_setup_overlay() -> void:
	var shade := ColorRect.new()
	shade.color = UiTheme.BACKGROUND
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.name = "SetupOverlay"
	add_child(shade)
	setup_overlay = shade
	_setup_frame = DesignFrame.new(); _setup_frame.name = "SetupPanel"; shade.add_child(_setup_frame)
	_result_decor = ResultDecor.new(); _result_decor.name = "ResultDecor"; _result_decor.hide(); _setup_frame.add_child(_result_decor)
	setup_title = Label.new(); setup_title.add_theme_font_size_override("font_size", 48); setup_title.add_theme_color_override("font_color", Color("edf1ef")); _setup_frame.add_child(setup_title); UiTheme.place(setup_title, Rect2(Layout.PAGE_MARGIN, Layout.SAFE_MARGIN, Layout.PAGE_WIDTH, 64))
	setup_message = Label.new(); setup_message.add_theme_color_override("font_color", Color("b8c5cb")); setup_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; setup_message.add_theme_font_size_override("font_size", 24); _setup_frame.add_child(setup_message); UiTheme.place(setup_message, Rect2(Layout.PAGE_MARGIN, 112, Layout.PAGE_WIDTH, 40))
	setup_choices = GridContainer.new(); setup_choices.name = "CharacterSeatChoices"; setup_choices.columns = 4; setup_choices.add_theme_constant_override("h_separation", Layout.GAP); setup_choices.add_theme_constant_override("v_separation", Layout.GAP); _setup_frame.add_child(setup_choices); UiTheme.place(setup_choices, Rect2(Layout.PAGE_MARGIN, 168, Layout.PAGE_WIDTH, 144))
	_setup_selection_host = Control.new(); _setup_selection_host.name = "SetupCharacterSelection"; _setup_selection_host.mouse_filter = Control.MOUSE_FILTER_IGNORE; _setup_frame.add_child(_setup_selection_host); UiTheme.place(_setup_selection_host, Rect2(Layout.PAGE_MARGIN, 328, Layout.PAGE_WIDTH, 384))
	setup_config_host = VBoxContainer.new(); setup_config_host.name = "SetupConfigHost"; _setup_frame.add_child(setup_config_host); UiTheme.place(setup_config_host, Rect2(Layout.PAGE_MARGIN, 728, Layout.PAGE_WIDTH, 200))
	setup_actions_host = VBoxContainer.new(); setup_actions_host.name = "SetupActionsHost"; setup_actions_host.alignment = BoxContainer.ALIGNMENT_CENTER; _setup_frame.add_child(setup_actions_host); UiTheme.place(setup_actions_host, Rect2(Layout.DESIGN_SIZE.x - Layout.PAGE_MARGIN - 608, 944, 608, 88))
	setup_help_actions = HBoxContainer.new(); setup_help_actions.name = "SetupHelpActions"; setup_help_actions.alignment = BoxContainer.ALIGNMENT_BEGIN; setup_help_actions.add_theme_constant_override("separation", Layout.GAP); _setup_frame.add_child(setup_help_actions); UiTheme.place(setup_help_actions, Rect2(Layout.PAGE_MARGIN, 944, 1120, 88))
	actions = HFlowContainer.new(); actions.name = "PrimaryActions"; actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL; actions.alignment = FlowContainer.ALIGNMENT_CENTER; actions.add_theme_constant_override("h_separation", Layout.GAP); actions.add_theme_constant_override("v_separation", Layout.SMALL_GAP); setup_actions_host.add_child(actions)

func _build_title_overlay() -> void:
	title_overlay = Control.new()
	title_overlay.name = "TitleOverlay"
	title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_overlay)
	var wash := ColorRect.new()
	wash.color = UiTheme.BACKGROUND
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_overlay.add_child(wash)
	var frame := DesignFrame.new()
	frame.name = "TitleDesignFrame"
	title_overlay.add_child(frame)
	var art := TextureRect.new()
	art.name = "DualCityProtocolBackground"
	art.texture = preload("res://assets/ui/endfield/dualcity_protocol_background.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(art)
	UiTheme.place(art, Rect2(0, 0, 1920, 1080))
	# The image contains scenery only. Every title, figure and action is native.
	var brand := _protocol_label(frame, "终末地大富翁", Rect2(Layout.PAGE_MARGIN, Layout.PAGE_MARGIN, 840, 90), 68, Color("f2f4f1"))
	brand.name = "TitleBrand"
	_protocol_label(frame, "DUAL CITY  //  BOARD OPERATIONS", Rect2(Layout.PAGE_MARGIN, 146, 710, 32), 19, Color("bcc5c9"))
	_protocol_rule(frame, Rect2(Layout.PAGE_MARGIN, 194, 56, 4), UiTheme.ACCENT)
	_protocol_label(frame, "在流动的秩序上，走向下一个明天。", Rect2(Layout.PAGE_MARGIN, 214, 620, 34), 23, Color("c8d0d1"))
	_protocol_label(frame, "本地对局  /  1—4 人轮流操作", Rect2(1436, 60, 400, 32), 20, Color("e8ecec"))
	_protocol_label(frame, "武陵 × 四号谷地", Rect2(1436, 99, 400, 30), 19, Color("aab7bd"))
	_protocol_rule(frame, Rect2(1416, 64, 4, 62), UiTheme.ACCENT)
	var start := _protocol_menu_button(frame, "开始对局", "start", "START GAME", Rect2(Layout.PAGE_MARGIN, 304, 432, 156), true, _show_setup)
	start.name = "StartSetupButton"
	var resume := _protocol_menu_button(frame, "继续存档", "continue", "CONTINUE", Rect2(Layout.PAGE_MARGIN, 476, 432, 132), false, _load_match)
	resume.name = "TitleContinueSaveButton"
	resume.disabled = not FileAccess.file_exists(save_path)
	var rules := _protocol_menu_button(frame, "玩法手册", "manual", "FIELD MANUAL", Rect2(Layout.PAGE_MARGIN, 624, 432, 132), false, func(): _open_pre_match_handbook("TITLE"))
	rules.name = "TitleHandbookButton"
	var options := _protocol_menu_button(frame, "画面与声音", "settings", "SETTINGS", Rect2(Layout.DESIGN_SIZE.x - Layout.PAGE_MARGIN - 404, 400, 404, 132), false, _open_display_settings)
	options.name = "TitleDisplaySettingsButton"
	var quit_button := _protocol_menu_button(frame, "退出游戏", "exit", "EXIT", Rect2(Layout.DESIGN_SIZE.x - Layout.PAGE_MARGIN - 404, 548, 404, 132), false, _request_application_close)
	quit_button.name = "TitleExitButton"
	var region_left := _panel("e8ecec", "88939a", 0)
	region_left.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL, UiTheme.EDGE, 0, Layout.COMPACT_PADDING))
	region_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(region_left)
	UiTheme.place(region_left, Rect2(552, 474, 188, 100))
	var region_left_stack := VBoxContainer.new()
	region_left_stack.add_theme_constant_override("separation", Layout.SMALL_GAP)
	region_left.add_child(region_left_stack)
	var wuling := Label.new(); wuling.text = "武陵"; wuling.add_theme_font_size_override("font_size", 30); region_left_stack.add_child(wuling)
	var wuling_en := Label.new(); wuling_en.text = "WULING"; wuling_en.add_theme_font_size_override("font_size", 15); wuling_en.add_theme_color_override("font_color", UiTheme.MUTED); region_left_stack.add_child(wuling_en)
	var region_right := _panel("e8ecec", "88939a", 0)
	region_right.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL, UiTheme.EDGE, 0, Layout.COMPACT_PADDING))
	region_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(region_right)
	UiTheme.place(region_right, Rect2(1184, 582, 230, 100))
	var region_right_stack := VBoxContainer.new(); region_right_stack.add_theme_constant_override("separation", Layout.SMALL_GAP); region_right.add_child(region_right_stack)
	var valley := Label.new(); valley.text = "四号谷地"; valley.add_theme_font_size_override("font_size", 30); region_right_stack.add_child(valley)
	var valley_en := Label.new(); valley_en.text = "VALLEY NO.4"; valley_en.add_theme_font_size_override("font_size", 15); valley_en.add_theme_color_override("font_color", UiTheme.MUTED); region_right_stack.add_child(valley_en)
	_protocol_label(frame, "两座城市，一张棋盘。", Rect2(1492, 746, 336, 38), 24, Color("e8ecec"))
	_protocol_label(frame, "下一步，由你决定。", Rect2(1492, 790, 336, 34), 20, Color("b6c0c4"))
	_protocol_label(frame, "可选角色  /  在准备界面编排席位", Rect2(508, 824, 904, 30), 18, Color("d5dddf"))
	var roster := HBoxContainer.new()
	roster.name = "TitleCharacterRoster"
	roster.add_theme_constant_override("separation", Layout.GAP)
	frame.add_child(roster)
	UiTheme.place(roster, Rect2(504, 864, 928, 104))
	for index in range(CHARACTER_ROSTER.size()):
		var player_id: String = CHARACTER_ROSTER[index]
		var card := Panel.new()
		card.name = "TitleRoster_%d" % index
		card.custom_minimum_size = Vector2(220, 104)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", UiTheme.panel(Color("dce2e2"), UiTheme.EDGE, 0, 0))
		roster.add_child(card)
		_protocol_rule(card, Rect2(0, 0, 220, 3), PLAYER_SEAT_COLORS[index])
		var portrait := TextureRect.new()
		portrait.name = "CharacterPortrait"
		portrait.texture = _portrait_head(player_id)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(portrait)
		UiTheme.place(portrait, Rect2(8, 8, 88, 88))
		_protocol_label(card, player_id, Rect2(103, 25, 110, 34), 22, UiTheme.INK)
		_protocol_label(card, "OPERATOR / %02d" % (index + 1), Rect2(104, 63, 112, 21), 11, UiTheme.MUTED)
	_title_save_summary = SaveSummary.new()
	frame.add_child(_title_save_summary)
	UiTheme.place(_title_save_summary, Rect2(Layout.PAGE_MARGIN, 924, 432, 108))
	# Bound the existing public save summary to its own information column.
	for label in _title_save_summary.find_children("*", "Label", true, false):
		(label as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(label as Label).add_theme_font_size_override("font_size", 17)
	_protocol_rule(frame, Rect2(504, 997, 1360, 1), Color("859096"))
	_protocol_label(frame, "TALOS-II  /  DUAL CITY PROTOCOL", Rect2(508, 1014, 880, 24), 14, Color("aab5ba"))
	_protocol_label(frame, "从准备出发，到共同建造。", Rect2(1492, 1010, 360, 28), 18, Color("b8c3c7"))
	title_overlay.hide()

func _protocol_menu_button(host: Control, label: String, glyph: String, subtitle: String, rect: Rect2, primary: bool, callback: Callable) -> Button:
	var button := ProtocolButton.new()
	button.configure(label, glyph, subtitle, primary, false, 34 if primary else 29)
	button.pressed.connect(callback)
	host.add_child(button)
	UiTheme.place(button, rect)
	return button

func _protocol_label(host: Control, copy: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = copy
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	host.add_child(label)
	UiTheme.place(label, rect)
	return label

func _protocol_rule(host: Control, rect: Rect2, color: Color) -> void:
	var line := ColorRect.new()
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(line)
	UiTheme.place(line, rect)

func _show_title() -> void:
	if _turn_banner != null: _turn_banner.hide_banner()
	if title_overlay == null: return
	_refresh_title_save_summary()
	_reset_setup_confirmations()
	setup_overlay.hide(); game_hud.hide(); title_overlay.show()
	if preview_panel != null: preview_panel.show()
	var start := title_overlay.find_child("StartSetupButton", true, false) as Button
	if start != null: start.grab_focus()

func _refresh_title_save_summary() -> void:
	# One existing-store read per title visit. Continue reuses this result;
	# this is no compatibility claim and performs no restore or validation.
	_title_save_payload = SaveStore.read_payload(save_path)
	_title_save_payload_path = save_path
	_title_save_payload_ready = true
	var has_file: bool = FileAccess.file_exists(save_path)
	var resume: Button = title_overlay.find_child("TitleContinueSaveButton", true, false) as Button
	if resume != null: resume.disabled = not has_file
	if _title_save_summary == null: return
	_title_save_summary.visible = has_file
	if resume != null: resume.tooltip_text = "尚无存档，请开始新对局。" if not has_file else "继续已保存的对局。"
	if not has_file:
		_title_save_summary.hide()
		return
	if _title_save_payload.is_empty():
		_title_save_summary.show_feedback("存档内容无法读取，原文件保留。")
		return
	# Safely project only already-defined public display fields. These guards
	# format absent fields; they neither accept nor reject a saved match.
	var state_value: Variant = _title_save_payload.get("state", {})
	var public_state: Dictionary = state_value if state_value is Dictionary else {}
	var day: String = "未提供"
	var day_value: Variant = public_state.get("day", null)
	if day_value is int or day_value is float: day = str(int(day_value))
	var preset: String = str(public_state.get("preset", ""))
	var preset_label: String = str(PRESET_LABELS.get(preset, "局长未提供"))
	var mode: String = str(public_state.get("match_mode", ""))
	var mode_label: String = "个人竞争" if mode == "FFA" else "2v2 双队对抗" if mode == "TEAM_2V2" else "模式未提供"
	var actor_name: String = "未提供"
	var players_value: Variant = public_state.get("players", [])
	var seat_value: Variant = public_state.get("current_player_index", null)
	if players_value is Array and (seat_value is int or seat_value is float):
		var players: Array = players_value
		var seat: int = int(seat_value)
		if seat >= 0 and seat < players.size() and players[seat] is Dictionary:
			actor_name = str(Dictionary(players[seat]).get("player_id", "未提供"))
	var saved_at_value: Variant = _title_save_payload.get("presentation_saved_at", "")
	var saved_at_text: String = "保存于 %s · 本机时间" % saved_at_value if saved_at_value is String and not saved_at_value.is_empty() else ""
	_title_save_summary.present({"heading":"保存摘要 · 第 %s 日 · %s" % [day, preset_label], "detail":"%s · 当前角色 %s" % [mode_label, actor_name], "saved_at":saved_at_text})

func _show_setup() -> void:
	if _turn_banner != null: _turn_banner.hide_banner()
	_clear_guide_sheet()
	_result_decor.hide()
	(setup_overlay as ColorRect).color = UiTheme.BACKGROUND
	setup_title.add_theme_color_override("font_color", Color("edf1ef"))
	setup_message.add_theme_color_override("font_color", Color("b8c5cb"))
	if title_overlay != null: title_overlay.hide()
	setup_choices.show(); setup_config_host.show(); _setup_selection_host.show()
	UiTheme.place(setup_message, Rect2(Layout.PAGE_MARGIN, 112, Layout.PAGE_WIDTH, 40))
	UiTheme.place(setup_choices, Rect2(Layout.PAGE_MARGIN, 168, Layout.PAGE_WIDTH, 144))
	if display_settings != null: display_settings.hide()
	_display_service_was_visible = false
	if map_guide != null: map_guide.hide()
	_map_guide_service_was_visible = false
	_cancel_session_change()
	match_state = null
	_hotseat_pending.clear()
	_hotseat_presented_key = ""
	_hotseat_presented_frame = -1
	_pending_road_result.clear()
	_road_auto_ack_key = ""
	_reset_divine_notices()
	_clear_route_selection()
	last_roll_value = 0
	board.set_match_state({})
	if preview_panel != null: preview_panel.set_match_state({}); preview_panel.hide()
	if board_scroll != null: board_scroll.hide()
	if preview_toggle != null: preview_toggle.hide()
	game_hud.hide()
	setup_overlay.show()
	_move_actions_to(setup_actions_host)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	_clear_children(actions)
	_clear_children(setup_choices)
	setup_choices.columns = 4
	_clear_children(_setup_selection_host)
	_clear_children(setup_config_host)
	_clear_children(setup_help_actions)
	_setup_active_seat = clampi(_setup_active_seat, 0, selected_human_count - 1)
	for seat_index in range(_setup_confirmed_ids.size()):
		if seat_index >= selected_human_count or _setup_confirmed_ids[seat_index] != selected_player_ids[seat_index]:
			_setup_confirmed_ids[seat_index] = ""
	if _setup_editor_open and not CHARACTER_ROSTER.has(_setup_preview_character):
		_setup_preview_character = selected_player_ids[_setup_active_seat]
	setup_title.text = "对局准备  /  编排出发席位"
	status.text = "先点真人席位，再点角色预览；确认后入席。全部真人确认后即可开始。"
	var ready_count := 0
	for seat_index in range(selected_human_count):
		if _setup_seat_is_confirmed(seat_index): ready_count += 1
	setup_message.text = "%s · %s · 真人已确认 %d/%d%s" % [_preset_name(selected_preset), "双队对抗" if selected_match_mode == "TEAM_2V2" else "个人对战", ready_count, selected_human_count, "  /  " + _setup_feedback if not _setup_feedback.is_empty() else "  /  点席位选择角色，颜色可单独调整"]
	_refresh_hud({})
	for seat_index in range(selected_player_ids.size()):
		setup_choices.add_child(_setup_seat_card(seat_index))
	_build_setup_character_selection()
	_build_setup_config()
	_setup_secondary_button("教学", _show_tutorial)
	_setup_secondary_button("玩法与卡牌", func(): _open_pre_match_handbook("SETUP"))
	_setup_secondary_button("画面与声音", _open_display_settings)
	_setup_secondary_button("返回标题", _show_title)
	var start := _button("开始对局", _start, "进入四人对局" if _setup_can_start() else _setup_start_block_reason())
	start.name = "StartMatchButton"
	start.custom_minimum_size = Vector2(520, 80)
	(start as ProtocolButton).set_emphasis(true, false, 30)
	start.disabled = not _setup_can_start()
	_setup_focus_control("SetupCharacterPreview_%d" % maxi(0, CHARACTER_ROSTER.find(_setup_preview_character)) if _setup_editor_open else "StartMatchButton" if _setup_can_start() else "SeatSelect_%d" % _setup_active_seat)

func _show_tutorial(page_index := 0) -> void:
	var steps: Array = [
		{"title":"准备一局", "sections":[
			{"title":"局长与模式", "body":"快速、标准或长局决定本局日限和开局资金。个人对战各自竞争；2v2按队伍判断淘汰与最终胜负。", "icon":"hud_phase_die"},
			{"title":"四个席位", "body":"选择1–4名真人；前N席由真人轮流操作，其余为本地电脑。四角色互不重复，可调整席位颜色及队伍。", "icon":"player"},
			{"title":"开始或继续", "body":"开始新局随机分配起点，不会自动覆盖旧存档。继续存档恢复原有角色、规则、队伍及对局状态。", "icon":"load"},
			{"title":"多人换手", "body":"交给下一位真人后，先确认接手才显示手牌。公开资产可查看；手牌属于当前玩家。", "icon":"save"}
		]},
		{"title":"完成一个回合", "sections":[
			{"title":"先用卡，再前进", "body":"回合开始可选择符合条件的手牌；目标和确认选项由当前窗口给出。按GO结束用卡并前进；遥控或超级骰沿用确认的点数。", "icon":"hud_phase_die"},
			{"title":"路口两步确认", "body":"先选择方向，查看下一格的公开类型和产权，再确认移动。预选不是提交；取消后可重新选，不会前进。", "icon":"navigation_back"},
			{"title":"处理落点", "body":"到达地产或功能格后，根据窗口选择购买、建设、存取款或离开。需要确认的费用与效果，以当前窗口为准。", "icon":"property"},
			{"title":"结束回合", "body":"处理完当前事务再结束回合。电脑席会自动行动；若当前有事件、来访或换手提示，先处理提示。", "icon":"player"}
		]},
		{"title":"建设与资金", "sections":[
			{"title":"从空地到建筑", "body":"无主地可购买，自有地可建设升级。普通地产和2×2大型地产各有建设选择；绿色空地不会预放建筑。", "icon":"property"},
			{"title":"租金与队友", "body":"敌方普通地产收租；免费卡在符合条件的本笔租金提示中使用。2v2队友免租，现金、存款与地产仍由各玩家分别持有。", "icon":"bank"},
			{"title":"银行与设施", "body":"银行负责存取款；卡店每次最多买两张；研究建筑按其研发流程产卡。魔法、道路事件和神明来访各自处理独立效果。", "icon":"bank"},
			{"title":"现金不足", "body":"交租不会自动提取存款。现金不足时破产，现金与存款转给地主；原地产变为无主，保留建筑类型和等级。", "icon":"property"}
		]},
		{"title":"保存与完成一局", "sections":[
			{"title":"可保存时机", "body":"掷骰前或回合结束可保存。回合开始的保存按钮先结束用卡窗口；用牌目标、路口及落点决定中不能保存。", "icon":"save"},
			{"title":"暂停与退出", "body":"暂停后可查看完整手册、公开资产和设置。退出对局会再次确认；保存失败时保留当前对局，不自动离开。", "icon":"navigation_back"},
			{"title":"胜负结算", "body":"个人对战只剩一人、2v2只剩一队时结束；否则在日限后比较总资产。团队合计队员资产，相同成绩可并列。", "icon":"player"},
			{"title":"再来一局", "body":"结算页展示已提交的排名、现金、存款及地产投入。可重新开始或返回准备；卡牌与角色细则可随时查完整玩法手册。", "icon":"restart"}
		]}
	]
	var current_page: int = clampi(page_index,0,steps.size()-1)
	var step: Dictionary = steps[current_page]
	_show_setup_page("新手教学 · %d/%d · %s" % [current_page+1,steps.size(),str(step.title)], "教学可跳过；所有操作在实际对局中按当前窗口确认。")
	_show_guide_sections(step.sections, true)
	var progress := preload("res://scripts/map_f_tutorial_progress.gd").new()
	progress.step = current_page
	_guide_sheet.add_child(progress)
	UiTheme.place(progress, Rect2(0, -112, Layout.PAGE_WIDTH, 96))
	if current_page > 0:
		_button("上一步",func(): _show_tutorial(current_page-1)).name = "TutorialPrevious"
	if current_page+1 < steps.size():
		_button("下一步",func(): _show_tutorial(current_page+1)).name = "TutorialNext"
	_button("返回准备" if current_page+1 == steps.size() else "返回准备",_show_setup).name = "TutorialReturn"

func _open_pre_match_handbook(origin: String) -> void:
	if handbook == null: return
	var rules := Rules.new()
	var pages: Array[Dictionary] = []
	if rules.load_from_path("res://data/map_f_first_match_rules.json"):
		pages = HandbookContent.pages(CARD_LABELS, CARD_DESCRIPTIONS, CHARACTER_TALENT_TEXT, rules.get_rules())
	else:
		pages.append({"title":"暂时无法读取玩法资料", "body":"请返回原页面。规则资料读取失败：" + rules.get_last_error()})
	_handbook_return_origin = origin
	_handbook_return_focus = get_viewport().gui_get_focus_owner()
	handbook.present(pages, "完整玩法与卡牌", "返回标题" if origin == "TITLE" else "返回准备")

func _show_card_guide(page_index := 0) -> void:
	var card_ids: Array = CARD_LABELS.keys()
	var page_count := ceili(float(card_ids.size()) / 4.0)
	var current_page := clampi(page_index,0,page_count - 1)
	var rows: Array[String] = []
	var sections: Array = []
	for slot in range(current_page * 4,mini((current_page + 1) * 4,card_ids.size())):
		var card_id := str(card_ids[slot])
		rows.append("%s：%s" % [_card_name(card_id), _card_description(card_id)])
		sections.append({"title":_card_name(card_id), "body":_card_description(card_id), "icon":card_id})
	_show_setup_page("卡牌说明 · 第%d/%d页" % [current_page + 1,page_count], "\n\n".join(rows))
	_show_guide_sections(sections)
	if current_page > 0: _button("上一页",func(): _show_card_guide(current_page - 1)).name = "CardGuidePrevious"
	if current_page + 1 < page_count: _button("下一页",func(): _show_card_guide(current_page + 1)).name = "CardGuideNext"
	_button("返回设置", _show_setup).name = "CardGuideReturn"

func _show_setup_page(title: String, message: String) -> void:
	_clear_guide_sheet()
	_result_decor.hide()
	(setup_overlay as ColorRect).color = UiTheme.BACKGROUND
	setup_title.add_theme_color_override("font_color", Color("edf1ef"))
	setup_message.add_theme_color_override("font_color", Color("b8c5cb"))
	if title_overlay != null: title_overlay.hide()
	if display_settings != null: display_settings.hide()
	_display_service_was_visible = false
	if map_guide != null: map_guide.hide()
	game_hud.hide(); setup_overlay.show(); _move_actions_to(setup_actions_host); _clear_children(actions); _clear_children(setup_choices); _clear_children(setup_config_host); _clear_children(setup_help_actions)
	setup_title.text = title; setup_message.text = message; status.text = title + "\n" + message
	setup_choices.hide(); setup_config_host.hide(); _setup_selection_host.hide()
	UiTheme.place(setup_message, Rect2(Layout.PAGE_MARGIN, 184, Layout.PAGE_WIDTH, 688))
	if preview_panel != null: preview_panel.hide()
	if board_scroll != null: board_scroll.hide()

func _clear_guide_sheet() -> void:
	if is_instance_valid(_guide_sheet):
		_guide_sheet.hide()
		_guide_sheet.queue_free()
	_guide_sheet = null
	if setup_message != null: setup_message.show()

func _show_guide_sections(entries: Array, tutorial := false) -> void:
	setup_message.hide()
	_guide_sheet = GuideSheet.new()
	_guide_sheet.name = "IllustratedGuide"
	_setup_frame.add_child(_guide_sheet)
	UiTheme.place(_guide_sheet, Rect2(Layout.PAGE_MARGIN, 296, Layout.PAGE_WIDTH, 576) if tutorial else Rect2(Layout.PAGE_MARGIN, 184, Layout.PAGE_WIDTH, 688))
	_guide_sheet.configure(entries)

func _select_seat_character(seat_index: int, character_id: String) -> void:
	# Selection only changes the preview. The explicit confirm action owns swaps.
	if seat_index < 0 or seat_index >= selected_human_count or not CHARACTER_ROSTER.has(character_id): return
	_setup_active_seat = seat_index
	_setup_preview_character = character_id
	_setup_editor_open = true
	_setup_feedback = "正在预览 P%d · %s；确认前不改席位" % [seat_index + 1, character_id]
	_show_setup()

func _setup_seat_is_confirmed(seat_index: int) -> bool:
	return seat_index >= 0 and seat_index < selected_human_count and seat_index < _setup_confirmed_ids.size() and _setup_confirmed_ids[seat_index] == selected_player_ids[seat_index]

func _setup_roster_is_valid() -> bool:
	if selected_player_ids.size() != CHARACTER_ROSTER.size(): return false
	var identities: Array[String] = []
	for character_id in selected_player_ids:
		if not CHARACTER_ROSTER.has(character_id) or identities.has(character_id): return false
		identities.append(character_id)
	return true

func _setup_can_start() -> bool:
	if _setup_editor_open or not _setup_roster_is_valid(): return false
	for seat_index in range(selected_human_count):
		if not _setup_seat_is_confirmed(seat_index): return false
	return true

func _setup_start_block_reason() -> String:
	if not _setup_roster_is_valid(): return "四席角色配置无效，请重新选择。"
	if _setup_editor_open: return "请先确认当前角色，或取消预览返回已确认席位。"
	for seat_index in range(selected_human_count):
		if not _setup_seat_is_confirmed(seat_index): return "P%d 尚未确认角色；请点击该真人席位。" % (seat_index + 1)
	return ""

func _setup_character_block_reason(seat_index: int, character_id: String) -> String:
	if not _setup_roster_is_valid(): return "四席角色配置无效，暂不能确认。"
	if seat_index < 0 or seat_index >= selected_human_count: return "请先选择一个真人席位。"
	var owner := selected_player_ids.find(character_id)
	if owner < 0: return "该角色不在本局阵容中。"
	if owner != seat_index and _setup_seat_is_confirmed(owner):
		return "已被 P%d 真人确认，可查看能力；请由该席位本人修改。" % (owner + 1)
	return ""

func _begin_setup_seat_selection(seat_index: int) -> void:
	if seat_index < 0 or seat_index >= selected_human_count: return
	_setup_active_seat = seat_index
	_setup_preview_character = selected_player_ids[seat_index]
	_setup_editor_open = true
	_setup_feedback = "为 P%d 选角色；取消会保留原选择" % (seat_index + 1)
	_show_setup()

func _cancel_setup_character_preview() -> void:
	if not _setup_editor_open: return
	_setup_editor_open = false
	_setup_preview_character = ""
	_setup_feedback = "已取消预览，P%d 仍为 %s%s" % [_setup_active_seat + 1, selected_player_ids[_setup_active_seat], " · 已确认" if _setup_seat_is_confirmed(_setup_active_seat) else " · 待确认"]
	_show_setup()
	_setup_focus_control("SeatSelect_%d" % _setup_active_seat)

func _confirm_setup_character_preview() -> void:
	if not _setup_editor_open: return
	var reason := _setup_character_block_reason(_setup_active_seat, _setup_preview_character)
	if not reason.is_empty():
		_setup_feedback = reason
		_show_setup()
		return
	var seat_index := _setup_active_seat
	var prior_index := selected_player_ids.find(_setup_preview_character)
	var prior_id := selected_player_ids[seat_index]
	if prior_index != seat_index:
		# The guard above excludes every other confirmed human. The displaced
		# AI/unconfirmed seat receives the old identity in the same operation.
		selected_player_ids[seat_index] = _setup_preview_character
		selected_player_ids[prior_index] = prior_id
		_setup_confirmed_ids[prior_index] = ""
	_setup_confirmed_ids[seat_index] = selected_player_ids[seat_index]
	_setup_feedback = "P%d 已确认 %s" % [seat_index + 1, selected_player_ids[seat_index]]
	if prior_index != seat_index:
		_setup_feedback += "；P%d 调整为 %s" % [prior_index + 1, prior_id]
	_setup_editor_open = false
	_setup_preview_character = ""
	for offset in range(1, selected_human_count + 1):
		var next_seat := (seat_index + offset) % selected_human_count
		if not _setup_seat_is_confirmed(next_seat):
			_setup_active_seat = next_seat
			_setup_preview_character = selected_player_ids[next_seat]
			_setup_editor_open = true
			_setup_feedback += " · 现在请 P%d 选择" % (next_seat + 1)
			break
	_show_setup()

func _select_setup_human_count(count: int) -> void:
	if count < 1 or count > selected_player_ids.size() or count == selected_human_count: return
	var prior_count := selected_human_count
	selected_human_count = count
	for seat_index in range(_setup_confirmed_ids.size()):
		if seat_index >= count or seat_index >= prior_count: _setup_confirmed_ids[seat_index] = ""
	_setup_active_seat = mini(_setup_active_seat, count - 1)
	_setup_editor_open = false
	_setup_preview_character = ""
	for seat_index in range(count):
		if not _setup_seat_is_confirmed(seat_index):
			_setup_active_seat = seat_index
			_setup_preview_character = selected_player_ids[seat_index]
			_setup_editor_open = true
			break
	_setup_feedback = "前 %d 席为真人；已有有效确认已保留" % count
	_show_setup()

func _select_setup_match_mode(mode: String) -> void:
	if mode == selected_match_mode: return
	selected_match_mode = mode
	_reset_setup_confirmations("对战模式已改变，请各真人重新确认")
	_show_setup()

func _select_setup_team_arrangement(arrangement: Array) -> void:
	if arrangement == selected_team_ids: return
	selected_team_ids.assign(arrangement)
	_reset_setup_confirmations("队伍已改变，请各真人重新确认")
	_show_setup()

func _reset_setup_confirmations(message := "") -> void:
	_setup_confirmed_ids.fill("")
	_setup_active_seat = 0
	_setup_preview_character = selected_player_ids[0]
	_setup_editor_open = true
	_setup_feedback = message

func _setup_focus_control(node_name: String) -> void:
	call_deferred("_grab_setup_focus", node_name)

func _grab_setup_focus(node_name: String) -> void:
	if setup_overlay == null or not setup_overlay.is_visible_in_tree(): return
	if _active_focus_scope() != setup_overlay: return
	var control := setup_overlay.find_child(node_name, true, false) as Control
	if control == null or not control.is_visible_in_tree(): return
	if control is BaseButton and (control as BaseButton).disabled: return
	control.grab_focus()

func _select_seat_color(seat_index: int, color_index: int) -> void:
	if seat_index < 0 or seat_index >= selected_player_colors.size() or color_index < 0 or color_index >= PLAYER_SEAT_COLORS.size(): return
	var selected_color: String = PLAYER_SEAT_COLORS[color_index].to_html(false)
	var prior_index := selected_player_colors.find(selected_color)
	if prior_index < 0 or prior_index == seat_index: return
	var prior_color := selected_player_colors[seat_index]
	selected_player_colors[seat_index] = selected_color
	selected_player_colors[prior_index] = prior_color
	_show_setup()

func _start() -> void:
	if not _setup_can_start():
		_setup_feedback = _setup_start_block_reason()
		_show_setup()
		return
	var graph := Graph.new(); var rules := Rules.new()
	if not graph.load_from_path("res://data/map-f-v3.json") or not rules.load_from_path("res://data/map_f_first_match_rules.json"):
		status.text = "地图 F 数据加载失败。"; return
	match_state = Match.new(graph, rules)
	var new_game_rng := RandomNumberGenerator.new()
	new_game_rng.randomize()
	var match_seed := start_seed_override if start_seed_override >= 0 else int(new_game_rng.randi())
	var match_teams: Array[int] = []
	if selected_match_mode == "TEAM_2V2": match_teams.assign(selected_team_ids)
	if not match_state.start_match(selected_player_ids, match_seed, selected_preset, selected_human_count, selected_player_colors, selected_match_mode, match_teams):
		status.text = "开局设置无效。"; return
	_enter_match_view()

func _enter_match_view() -> void:
	_clear_guide_sheet()
	_title_save_payload = {}
	_title_save_payload_ready = false
	if match_journal != null: match_journal.clear_journal()
	last_roll_value = 0
	_service_feedback = ""
	_pending_action_toast.clear()
	if action_toast != null: action_toast.hide()
	_clear_route_selection()
	_clear_children(setup_choices)
	if title_overlay != null: title_overlay.hide()
	setup_overlay.hide(); game_hud.show(); _move_actions_to(game_actions_host)
	if preview_panel != null: preview_panel.show()
	if board_scroll != null: board_scroll.hide()
	_refresh()

func _refresh() -> void:
	if match_state == null: return
	if str(match_state.snapshot().get("phase", "")) != "WAIT_ROUTE_CHOICE": _clear_route_selection()
	elif not match_state.get_route_options().has(_route_selection): _clear_route_selection()
	if display_settings != null: display_settings.hide()
	_display_service_was_visible = false
	if display_settings_button != null: display_settings_button.disabled = _busy or _ai_turn_pending or match_state.is_current_player_ai()
	if map_focus_label != null: map_focus_label.hide()
	if map_guide != null: map_guide.hide()
	_map_guide_service_was_visible = false
	_set_overview_ui(false)
	_overview_hidden_service = false
	if service_panel != null: service_panel.hide()
	_move_actions_to(game_actions_host)
	_queue_hud_occlusion_refresh()
	_clear_children(actions)
	var state: Dictionary = match_state.snapshot()
	_configure_action_area(str(state.get("phase", "")) == "WAIT_ROUTE_CHOICE")
	_collect_divine_notices(state)
	_hotseat_pending = _hotseat_gate.pending(match_state.get_instance_id(),state)
	if not _hotseat_pending.is_empty():
		_service_feedback = ""; _pending_action_toast.clear()
		if action_toast != null: action_toast.hide()
	if map_guide_button != null: map_guide_button.disabled = _busy or _ai_turn_pending or match_state.is_current_player_ai() or str(state.get("phase", "")) == "MATCH_FINISHED"
	var index := int(state["current_player_index"])
	var player: Dictionary = Dictionary(state["players"][index])
	var movement_path: Array[String] = match_state.get_movement_visual_path()
	if str(state.get("phase", "")) in ["WAIT_ROUTE_CHOICE", "RESOLVE_FINAL_LANDING"] and not movement_path.is_empty():
		state["presentation_cell_id"] = movement_path.back()
	board.set_match_state(state)
	if preview_panel != null:
		preview_panel.set_match_state(state)
		preview_panel.set_active_player(index)
		preview_panel.focus_cell(str(state.get("presentation_cell_id", player.get("current_cell_id", ""))))
		_refresh_ground_guidance(state, player)
	_show_queued_action_feedback(state)
	_refresh_hud(state)
	var full_context := _context_prompt(state, player)
	if str(state.get("phase", "")) == "WAIT_ROUTE_CHOICE": full_context += "\n" + _route_selection_summary(player)
	if last_roll_value > 0: full_context += "  ·  骰子 %d" % last_roll_value
	if not Dictionary(state.get("last_road_effect", {})).is_empty(): full_context += "\n道路效果：" + _road_effect_name(Dictionary(state["last_road_effect"]))
	if not Dictionary(state.get("last_character_talent", {})).is_empty(): full_context += "\n角色天赋：" + _talent_trigger_name(str(Dictionary(state["last_character_talent"]).get("trigger", "")))
	if not _service_feedback.is_empty(): full_context += "\n结果：" + _service_feedback
	# The compact line is a summary only. Tooltip and the active service retain
	# every amount, action and cancellation detail.
	status.text = _context_summary(full_context)
	var action_hint: String = str({"TURN_START_CARD_WINDOW":"可先使用手牌；准备好后按 GO 前进。", "ROLL_DIE":"按 GO 掷骰前进。", "END_TURN":"本次事务已处理，可结束回合。"}.get(str(state.get("phase", "")), ""))
	if not action_hint.is_empty(): status.text = action_hint
	status.tooltip_text = full_context
	if not _hotseat_pending.is_empty():
		status.text = "等待%s接手 · 手牌已隐藏" % str(_hotseat_pending.player_name)
		status.tooltip_text = status.text
	if not _divine_notices.is_empty():
		_present_divine_notice()
		return
	if not _hotseat_pending.is_empty():
		# Finish public results before asking for the next player's private view.
		if not _pending_road_result.is_empty(): _present_road_result()
		else: _present_hotseat_handoff()
		return
	# A committed event explains the gift before asking which private card to
	# discard. The grant itself stays fixed and is never drawn again by an ACK.
	if not _pending_road_result.is_empty():
		_present_road_result()
		return
	if not match_state.is_current_player_ai() and match_state.has_method("get_pending_card_grant"):
		var grant: Dictionary = match_state.get_pending_card_grant()
		if not grant.is_empty():
			_present_card_grant(grant)
			return
	if str(state["phase"]) == "MATCH_FINISHED":
		if _turn_banner != null: _turn_banner.hide_banner()
		_present_results(state)
		return
	_present_turn_banner(state, player)
	if match_state.is_current_player_ai():
		status.text = "电脑 · " + status.text
		if not _ai_turn_pending:
			_ai_turn_pending = true
			call_deferred("_advance_ai_turn")
		return
	match str(state["phase"]):
		"TURN_START_CARD_WINDOW": _turn_start_actions()
		"ROLL_DIE":
			var forced_die := int(Dictionary(state.get("card_effect_state", {})).get("forced_die", 0))
			_go_button(forced_die)
		"WAIT_ROUTE_CHOICE":
			_build_route_actions(player)
		"RESOLVE_FINAL_LANDING": _landing_actions()
		"END_TURN": _button("结束回合", func(): match_state.end_turn(); _refresh())

func _turn_start_actions() -> void:
	var research: Dictionary = match_state.get_pending_research_card_grant()
	if not research.is_empty():
		_present_research_grant(research)
		return
	var card_action: Dictionary = match_state.get_pending_card_action()
	if not card_action.is_empty():
		_present_pending_card_action(card_action)
		return
	var state: Dictionary = match_state.snapshot()
	var forced_die := int(Dictionary(state.get("card_effect_state", {})).get("forced_die", 0))
	_go_button(forced_die)

func _use_hand_card(card_id: String) -> void:
	if match_state == null or _busy or match_state.is_current_player_ai(): return
	if not _divine_notices.is_empty() or not _pending_road_result.is_empty() or not _hotseat_pending.is_empty(): return
	var before: Dictionary = match_state.snapshot()
	if not match_state.begin_turn_start_card(card_id): return
	if card_id == "PRICE_HIKE":
		_queue_basic_card_result(before,match_state.snapshot(),card_id)
		_queue_action_feedback(before,true,"涨价卡已生效","涨价卡未生效")
	_refresh()

func _go_pressed() -> void:
	if match_state == null or _busy or match_state.is_current_player_ai(): return
	if not _divine_notices.is_empty() or not _pending_road_result.is_empty() or not _hotseat_pending.is_empty(): return
	var state: Dictionary = match_state.snapshot()
	var phase := str(state.get("phase", ""))
	if phase == "TURN_START_CARD_WINDOW":
		if not match_state.get_pending_research_card_grant().is_empty() or not match_state.get_pending_card_action().is_empty(): return
		if not match_state.close_turn_start_card_window(): return
		state = match_state.snapshot()
		phase = str(state.get("phase", ""))
	if phase != "ROLL_DIE": return
	if not match_state.get_pending_research_card_grant().is_empty() or not match_state.get_pending_card_action().is_empty(): return
	var forced_die := int(Dictionary(state.get("card_effect_state", {})).get("forced_die", 0))
	await _roll_random_die(forced_die)

func _input(event: InputEvent) -> void:
	if handbook != null and handbook.visible: return
	# A held confirmation key belongs to the previous action, not the next human.
	if not _hotseat_pending.is_empty() and event is InputEventKey and event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		_last_input_device = "MOUSE"
		if event.button_index == MOUSE_BUTTON_RIGHT and _active_focus_scope() == setup_overlay:
			if _dispatch_menu_command("CANCEL", "MOUSE"):
				get_viewport().set_input_as_handled()
				return
	var translated: Dictionary = _input_router.command_for_event(event)
	var command := str(translated.get("command", ""))
	if command.is_empty(): return
	_last_input_device = str(translated.get("device", "KEYBOARD"))
	if _last_input_device == "GAMEPAD": _active_controller_device = event.device
	if command == "PAUSE" and _open_pause_menu(_last_input_device):
		get_viewport().set_input_as_handled()
		return
	if _dispatch_menu_command(command, str(translated.get("device", "KEYBOARD"))):
		get_viewport().set_input_as_handled()
		return
	if _input_is_blocked(): return
	if command in ["CAMERA_OVERVIEW", "CAMERA_FOLLOW", "PUBLIC_ASSETS"]:
		if match_state == null or _busy or _ai_turn_pending or get_tree().paused or _has_unresolved_input_modal(): return
		if title_overlay != null and title_overlay.visible: return
		if match_state.is_current_player_ai(): return
		if command == "CAMERA_OVERVIEW": _camera_overview()
		elif command == "CAMERA_FOLLOW": _camera_follow_player()
		else: _open_public_player_book()
		get_viewport().set_input_as_handled()
		return
	if not _should_capture_input(command, str(translated.get("device", "KEYBOARD"))): return
	if _dispatch_input_command(command, str(translated.get("device", "KEYBOARD"))):
		get_viewport().set_input_as_handled()

func _open_pause_menu(device := "KEYBOARD") -> bool:
	if match_state == null or pause_menu == null or (_session_dialog != null and _session_dialog.visible): return false
	var focus := get_viewport().gui_get_focus_owner()
	if device != "GAMEPAD" and (focus is LineEdit or focus is TextEdit): return false
	var scope := _active_focus_scope()
	if scope != null and _menu_focus.has_native_popup(scope): return false
	if _turn_banner != null: _turn_banner.hide_banner()
	var can_return: bool = not _busy and not _ai_turn_pending and not match_state.is_current_player_ai()
	var pause_state: Dictionary = match_state.snapshot()
	var can_save: bool = can_return and (str(pause_state.get("phase", "")) in Match.SAVEABLE_PHASES or _can_prepare_pre_roll_save())
	var message: String = ""
	if str(pause_state.get("phase", "")) == "WAIT_ROUTE_CHOICE" and not match_state.is_current_player_ai():
		message = "当前正在路口等待选择。继续对局后先预选方向，再确认移动。"
		if not _route_selection.is_empty() and match_state.get_route_options().has(_route_selection):
			var current_player: Dictionary = Dictionary(pause_state.players[int(pause_state.current_player_index)])
			message = "已保留预选：%s。\n%s\n继续对局后仍需确认才会移动。" % [_route_label(_route_selection, current_player), _route_next_cell_summary(_route_selection, pause_state)]
		message += "\n\n方向键选择菜单，A／Enter确认；B／Esc／Start继续对局。路口选择期间不能保存。"
	var pause_actor := str(pause_state.players[int(pause_state.current_player_index)].player_id)
	message = "第 %d 日 · %s · %s\n%s" % [int(pause_state.get("day", 1)), pause_actor, _phase_name(str(pause_state.get("phase", ""))), message]
	pause_menu.present(can_save, can_return, message)
	var load_entry := pause_menu.find_child("Pause_LOAD", true, false) as Button
	if load_entry != null:
		load_entry.disabled = not can_return or not FileAccess.file_exists(save_path)
		load_entry.tooltip_text = "没有已保存进度" if not FileAccess.file_exists(save_path) else "离开当前对局并读取前会再次确认"
	return true

func _on_controller_connection_changed(device: int, connected: bool) -> void:
	if connected or device != _active_controller_device or _last_input_device != "GAMEPAD": return
	_input_router.reset()
	if _open_pause_menu("GAMEPAD"):
		pause_menu.show_feedback("手柄已断开，对局已暂停。重新连接手柄，或用键盘方向键选择、Enter确认继续。不会自动恢复。")

func _on_pause_action(action: String) -> void:
	if pause_menu == null or not pause_menu.visible: return
	if action == "HANDBOOK":
		if handbook == null or match_state == null: return
		_handbook_return_origin = "PAUSE"
		_handbook_return_focus = null
		pause_menu.hide()
		handbook.present(HandbookContent.pages(CARD_LABELS, CARD_DESCRIPTIONS, CHARACTER_TALENT_TEXT, match_state._rules.get_rules()))
		return
	if action == "SETTINGS":
		_display_return_pause = true
		pause_menu.hide()
		_open_display_settings()
		if not display_settings.visible:
			_display_return_pause = false
			pause_menu.show()
			pause_menu.show_feedback("当前事务进行中；继续对局后再调整设置。")
		return
	if action == "SAVE":
		if _busy or _ai_turn_pending or match_state == null or match_state.is_current_player_ai(): return
		if str(match_state.snapshot().get("phase", "")) == "TURN_START_CARD_WINDOW": _save_before_roll()
		else: _save_match()
		pause_menu.show_feedback(status.text)
		return
	pause_menu.dismiss()
	if action == "LOAD": _request_load_match()
	elif action == "RETURN": _request_return_setup()
	elif action == "QUIT": _request_application_close()

func _on_handbook_closed() -> void:
	if _handbook_return_origin != "PAUSE":
		if is_instance_valid(_handbook_return_focus) and _handbook_return_focus.is_visible_in_tree():
			_handbook_return_focus.call_deferred("grab_focus")
		_handbook_return_focus = null
		_handbook_return_origin = "PAUSE"
		return
	# The pause menu still owns the pause while its handbook is visible.
	if pause_menu != null: _open_pause_menu()

func _active_focus_scope() -> Control:
	if _session_dialog != null and _session_dialog.visible: return null
	if display_settings != null and display_settings.visible: return display_settings
	if map_guide != null and map_guide.visible: return map_guide
	if service_panel != null and service_panel.visible: return service_panel
	if title_overlay != null and title_overlay.visible: return title_overlay
	if setup_overlay != null and setup_overlay.visible: return setup_overlay
	return game_hud if game_hud != null and game_hud.visible else null

func _dispatch_menu_command(command: String, device: String) -> bool:
	var scope := _active_focus_scope()
	if scope == null or _menu_focus.has_native_popup(scope): return false
	var focus := get_viewport().gui_get_focus_owner()
	var route_active := scope == game_hud and match_state != null and str(match_state.snapshot().get("phase", "")) == "WAIT_ROUTE_CHOICE"
	# Junction direction and confirmation always retain their two-stage meaning.
	if route_active and command not in ["MENU_NEXT", "MENU_PREVIOUS"]: return false
	if focus is LineEdit or focus is TextEdit:
		if command in ["MENU_NEXT", "MENU_PREVIOUS"]: return _menu_focus.focus_inside(scope, focus, command)
		if device == "KEYBOARD": return false
		# A pad can leave amount/search editing without activating a transaction.
		if command == "CANCEL": return _menu_focus.focus_inside(scope, focus, "MENU_NEXT")
		if focus.get_parent() is SpinBox and command in ["ROUTE_WEST", "ROUTE_EAST"]:
			var amount := focus.get_parent() as SpinBox
			amount.value = clampf(amount.value + (100.0 if command == "ROUTE_EAST" else -100.0), amount.min_value, amount.max_value)
			return true
	if command == "CANCEL":
		if scope == display_settings: display_settings.hide_settings(); return true
		if scope == map_guide: map_guide.hide_guide(); return true
		if scope == service_panel:
			var cancel := service_panel.find_child("ServiceCancel", true, false) as Button
			if cancel != null and cancel.is_visible_in_tree() and not cancel.disabled: cancel.pressed.emit()
			return true
		if scope == setup_overlay:
			if setup_title.text != "对局准备  /  编排出发席位": _show_setup(); return true
			if _setup_editor_open: _cancel_setup_character_preview(); return true
			_show_title()
			return true
		if scope == game_hud: return _open_pause_menu()
		return false
	if command in ["MENU_NEXT", "MENU_PREVIOUS"] or command.begins_with("ROUTE_"):
		if command.begins_with("ROUTE_INDEX_"): return false
		if focus is ItemList and command.begins_with("ROUTE_"): return false
		_last_input_device = device
		return _menu_focus.focus_inside(scope, focus, command)
	if command == "CONFIRM" and (focus == null or not scope.is_ancestor_of(focus)):
		return _menu_focus.focus_inside(scope, focus, "MENU_NEXT")
	return false

func _should_capture_input(command: String, device: String) -> bool:
	if _input_is_blocked() or match_state == null: return false
	# Route shortcuts precede native GUI focus, so Space on a route-choice
	# button confirms the preview rather than selecting the same choice again.
	if str(match_state.snapshot().get("phase", "")) == "WAIT_ROUTE_CHOICE": return true
	if command == "GO": return true
	# Elsewhere preserve normal focused-button activation. Never turn Space
	# on a hand card, save button or menu into an unexpected dice roll.
	return device == "GAMEPAD" and command == "CONFIRM" and get_viewport().gui_get_focus_owner() == null

## Public deterministic entrypoint for REBUILD01 checks.  It never requires
## injecting an OS input event and performs the same guards as real devices.
func _dispatch_input_command(command: String, device := "KEYBOARD") -> bool:
	if _input_is_blocked() or match_state == null or _busy or _ai_turn_pending or match_state.is_current_player_ai(): return false
	_last_input_device = device
	var phase := str(match_state.snapshot().get("phase", ""))
	if phase == "WAIT_ROUTE_CHOICE":
		if command.begins_with("ROUTE_INDEX_"):
			var index := int(command.trim_prefix("ROUTE_INDEX_")) - 1
			var options: Array[String] = match_state.get_route_options()
			return _select_route_preview(options[index] if index >= 0 and index < options.size() else "")
		if command.begins_with("ROUTE_"): return _select_route_direction(command)
		if command == "CONFIRM": return _confirm_route_preview()
		if command == "CANCEL": return _cancel_route_preview()
		return false
	if command in ["GO", "CONFIRM"] and _can_use_global_go():
		_go_pressed()
		return true
	return false

func _input_is_blocked() -> bool:
	if setup_overlay != null and setup_overlay.visible: return true
	if service_panel != null and service_panel.visible: return true
	if display_settings != null and display_settings.visible: return true
	if map_guide != null and map_guide.visible: return true
	if _session_dialog != null and _session_dialog.visible: return true
	var focus := get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit

func _can_use_global_go() -> bool:
	if _input_is_blocked() or match_state == null or _busy or _ai_turn_pending or match_state.is_current_player_ai(): return false
	var phase := str(match_state.snapshot().get("phase", ""))
	if _has_unresolved_input_modal(): return false
	return phase in ["TURN_START_CARD_WINDOW", "ROLL_DIE"]

func _has_unresolved_input_modal() -> bool:
	if service_panel != null and service_panel.visible: return true
	var state: Dictionary = match_state.snapshot() if match_state != null else {}
	return not Dictionary(state.get("pending_card_action", {})).is_empty() or not Array(state.get("pending_research_card_grants", [])).is_empty()

func _roll_random_die(_forced_die := 0) -> void:
	if match_state == null or _busy or match_state.is_current_player_ai(): return
	var state: Dictionary = match_state.snapshot()
	if str(state.get("phase", "")) != "ROLL_DIE": return
	if not match_state.get_pending_research_card_grant().is_empty() or not match_state.get_pending_card_action().is_empty(): return
	var card_forced_die := int(Dictionary(state.get("card_effect_state", {})).get("forced_die", 0))
	_busy = true
	_set_action_buttons_disabled(true)
	var player_index := int(match_state.snapshot().get("current_player_index", 0))
	var mental_before := _player_mental_status(player_index)
	# Commit one gameplay draw before presentation; animation never owns RNG.
	last_roll_value = match_state.roll_player_die()
	var was_skipped := bool(mental_before.get("skip_movement", false)) or bool(Dictionary(Dictionary(state.get("control_state", {})).get("players", {})).get(str(player_index), {}).get("stay_pending", false))
	if str(match_state.snapshot().get("phase", "")) == "END_TURN" and was_skipped:
		last_roll_value = 0
		_busy = false
		_refresh()
		return
	if last_roll_value == 0:
		_busy = false
		_set_action_buttons_disabled(false)
		status.text = "掷骰失败：当前回合状态不允许此操作。"
		return
	await _play_dice_reveal(last_roll_value, card_forced_die > 0)
	var path: Array[String] = match_state.get_movement_visual_path()
	if preview_panel != null and path.size() > 1: await _present_movement_path(player_index, path)
	_busy = false
	_refresh()

func _play_dice_reveal(result: int, forced: bool) -> void:
	if dice_overlay == null: return
	MapFAudio.play_cue("dice_roll" if not forced else "dice_settle")
	if forced:
		dice_overlay.show_face(result, false)
		await get_tree().create_timer(0.70, false).timeout
	else:
		# One persistent mesh tumbles continuously; the rules already own result.
		dice_overlay.show_face(result, true)
		await get_tree().create_timer(0.85, false).timeout
		dice_overlay.show_face(result, false)
		MapFAudio.play_cue("dice_settle")
		await get_tree().create_timer(0.80, false).timeout
	dice_overlay.hide()

func _choose_route_visual(target: String) -> void:
	# Kept as the existing mouse/UI call point.  Choosing is now only a preview;
	# the player must use the separately rendered confirm control to move.
	_last_input_device = "MOUSE"
	_select_route_preview(target)

func _configure_action_area(route_choice: bool) -> void:
	var panel := game_actions_host.get_parent() as Panel
	if panel == null: return
	# Route choices retain their existing readable two-stage area.
	var extent: Vector2 = Layout.ROUTE_SIZE if route_choice else Layout.ACTION_SIZE
	panel.offset_left = -Layout.SAFE_MARGIN - extent.x
	panel.offset_top = -Layout.SAFE_MARGIN - extent.y
	panel.offset_right = -Layout.SAFE_MARGIN
	panel.offset_bottom = -Layout.SAFE_MARGIN
	panel.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL, UiTheme.EDGE, 0, 0) if route_choice else StyleBoxEmpty.new())
	game_actions_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	actions.alignment = FlowContainer.ALIGNMENT_END
	if route_choice:
		game_actions_host.offset_left = Layout.PANEL_PADDING; game_actions_host.offset_top = Layout.PANEL_PADDING
		game_actions_host.offset_right = -Layout.PANEL_PADDING; game_actions_host.offset_bottom = -Layout.PANEL_PADDING

func _build_route_actions(player: Dictionary) -> void:
	var options: Array[String] = match_state.get_route_options()
	var public_state: Dictionary = match_state.snapshot()
	var hint := Label.new()
	hint.name = "RouteSelectionHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A zero-width wrapped Label becomes a one-character column inside the
	# horizontal flow, stretching every route button below the viewport.
	hint.custom_minimum_size = Vector2(Layout.ROUTE_CONTENT_WIDTH, 74)
	hint.add_theme_font_size_override("font_size", 21)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.text = _route_selection_summary(player)
	hint.tooltip_text = _route_input_hint()
	actions.add_child(hint)
	for index in options.size():
		var target := options[index]
		var choice := _button("%d · %s%s" % [index + 1, _route_label(target, player), "  · 已预选" if target == _route_selection else ""], func(cell = target): _choose_route_visual(cell), _route_next_cell_summary(target, public_state) + "\n只预选路线；需再确认才会移动。")
		choice.name = "RouteChoice_%d" % (index + 1)
		choice.custom_minimum_size = Vector2(296, 58)
		choice.toggle_mode = true
		choice.button_pressed = target == _route_selection
	var confirm_key := "A · " if _last_input_device == "GAMEPAD" else "Enter · " if _last_input_device == "KEYBOARD" else ""
	var confirm := _button(confirm_key + ("确认前往" if _route_selection.is_empty() else "确认前往 · " + _route_label(_route_selection, player)), _confirm_route_preview, "确认才会移动。" if _last_input_device == "GAMEPAD" else "Enter / Space 确认；确认才会移动。")
	confirm.name = "RouteConfirmButton"
	confirm.custom_minimum_size = Vector2(Layout.ROUTE_CONTENT_WIDTH, Layout.PRIMARY_HEIGHT)
	confirm.disabled = _route_selection.is_empty()
	var cancel_key := "B · " if _last_input_device == "GAMEPAD" else "Esc · " if _last_input_device == "KEYBOARD" else ""
	var cancel := _button(cancel_key + "取消预选", _cancel_route_preview, "手柄 B 或 Esc 取消预选。")
	cancel.name = "RouteCancelButton"
	cancel.custom_minimum_size = Vector2(200, 48)
	cancel.disabled = _route_selection.is_empty()

func _route_selection_summary(player: Dictionary) -> String:
	if _route_selection.is_empty():
		return "先预选一条路线，确认后才会移动。\n" + ("方向键／左摇杆预选 · A 确认 · B 取消" if _last_input_device == "GAMEPAD" else "点击路线，或按方向键／数字键预选。")
	return "已预选：%s · 剩余 %d 步（确认后移动）\n%s" % [_route_label(_route_selection, player), match_state.get_remaining_movement_steps(), _route_next_cell_summary(_route_selection, match_state.snapshot())]

func _route_next_cell_summary(target_cell: String, state: Dictionary) -> String:
	var function_data: Dictionary = match_state._graph.get_function_at_landing(target_cell)
	if not function_data.is_empty():
		return "下一格：" + str(FUNCTION_TYPE_LABELS.get(str(function_data.get("type", "")), "公共功能格"))
	var lot: Dictionary = match_state._graph.get_property_at_landing(target_cell)
	if lot.is_empty(): return "下一格：道路格"
	var property_id: String = str(lot.get("property_id", ""))
	var runtime: Dictionary = Dictionary(Dictionary(state.get("properties", {})).get(property_id, {}))
	var owner: int = int(runtime.get("owner_id", -1))
	var ownership: String = "无人持有" if owner < 0 else ("你持有" if owner == int(state.get("current_player_index", -1)) else "第%d席持有" % (owner + 1))
	var building: Dictionary = Dictionary(runtime.get("building_state", {}))
	var condition: String = "空地" if building.is_empty() else "%d级建筑" % int(building.get("level", 0))
	var kind: String = "大型地产" if str(lot.get("size", "")) == "LARGE_TWO_TILE" else "普通地产"
	return "下一格：%s · %s · %s" % [kind, ownership, condition]

func _route_input_hint() -> String:
	if _last_input_device == "MOUSE": return "\n鼠标：点路线预选，再点“确认前往”移动；可取消。"
	return "\n手柄：方向键／左摇杆预选，A 确认，B 返回。" if _last_input_device == "GAMEPAD" else "\n键盘：方向键／WASD 或 1–N 预选，Enter／Space 确认，Esc 取消。"

func _select_route_preview(target: String) -> bool:
	if _input_is_blocked() or match_state == null or _busy or _ai_turn_pending or match_state.is_current_player_ai(): return false
	if str(match_state.snapshot().get("phase", "")) != "WAIT_ROUTE_CHOICE" or not match_state.get_route_options().has(target): return false
	_route_selection = target
	_refresh()
	return true

func _select_route_direction(command: String) -> bool:
	if match_state == null: return false
	var path: Array[String] = match_state.get_movement_visual_path()
	var state: Dictionary = match_state.snapshot()
	var current_player: Dictionary = Dictionary(state.get("players", [])[int(state.get("current_player_index", 0))])
	var origin_id := str(path.back()) if not path.is_empty() else str(current_player.get("current_cell_id", ""))
	var origin: Dictionary = match_state._graph.get_cell(origin_id)
	for option in match_state.get_route_options():
		var target: Dictionary = match_state._graph.get_cell(str(option))
		var dx := int(target.get("col", 0)) - int(origin.get("col", 0))
		var dy := int(target.get("row", 0)) - int(origin.get("row", 0))
		if (command == "ROUTE_NORTH" and dy < 0 and dx == 0) or (command == "ROUTE_SOUTH" and dy > 0 and dx == 0) or (command == "ROUTE_WEST" and dx < 0 and dy == 0) or (command == "ROUTE_EAST" and dx > 0 and dy == 0):
			return _select_route_preview(str(option))
	return false

func _cancel_route_preview() -> bool:
	if _input_is_blocked() or _busy or _ai_turn_pending or _route_selection.is_empty(): return false
	_clear_route_selection()
	_refresh()
	return true

func _confirm_route_preview() -> bool:
	if _input_is_blocked() or match_state == null or _busy or _ai_turn_pending or match_state.is_current_player_ai(): return false
	if str(match_state.snapshot().get("phase", "")) != "WAIT_ROUTE_CHOICE" or _route_selection.is_empty() or not match_state.get_route_options().has(_route_selection): return false
	var target := _route_selection
	_clear_route_selection()
	_run_movement_transition(func(): return match_state.choose_route(target))
	return true

func _clear_route_selection() -> void:
	_route_selection = ""
	if _input_router != null: _input_router.reset()

func _run_movement_transition(move: Callable) -> void:
	if _busy: return
	_busy = true
	_set_action_buttons_disabled(true)
	var player_index := int(match_state.snapshot().get("current_player_index", 0))
	if not bool(move.call()):
		_busy = false
		_set_action_buttons_disabled(false)
		status.text = "移动失败：当前回合状态不允许此操作。"
		return
	var path: Array[String] = match_state.get_movement_visual_path()
	if preview_panel != null and path.size() > 1:
		await _present_movement_path(player_index, path)
	_busy = false
	_refresh()

func _present_movement_path(player_index: int, path: Array[String]) -> void:
	var player: Dictionary = match_state.snapshot().players[player_index]
	hud_turn.text = "%s\n正在行进" % str(player.player_id)
	status.text = "%s 正在沿道路前进" % str(player.player_id)
	preview_panel.set_ground_guidance(_path_ground_markers(path))
	preview_panel.prepare_divine_movement(match_state.get_divine_events_after(_divine_last_event_id))
	await preview_panel.animate_path(player_index, path)

func _path_ground_markers(path: Array[String]) -> Array:
	var markers: Array = []
	for cell_id in path:
		markers.append({"cell_id":cell_id,"kind":"path"})
	for index in range(1, path.size()-1):
		var previous: Dictionary = match_state._graph.get_cell(path[index-1])
		var current: Dictionary = match_state._graph.get_cell(path[index])
		var next: Dictionary = match_state._graph.get_cell(path[index+1])
		var incoming := Vector2(int(current.col)-int(previous.col),int(current.row)-int(previous.row))
		var outgoing := Vector2(int(next.col)-int(current.col),int(next.row)-int(current.row))
		# Existing function symbols keep their central area clear.
		if incoming != outgoing and match_state._graph.get_function_at_landing(path[index]).is_empty():
			markers.append({"cell_id":path[index],"kind":"turn","yaw":atan2(-outgoing.y,outgoing.x)})
	return markers

func _refresh_ground_guidance(state: Dictionary, player: Dictionary) -> void:
	var rows: Array = []
	var phase := str(state.get("phase", ""))
	if phase == "MATCH_FINISHED":
		preview_panel.set_ground_guidance(rows)
		return
	var current_cell := str(state.get("presentation_cell_id",player.get("current_cell_id","")))
	if not current_cell.is_empty(): rows.append({"cell_id":current_cell,"kind":"selected"})
	if phase == "WAIT_ROUTE_CHOICE" and not match_state.is_current_player_ai():
		var origin: Dictionary = match_state._graph.get_cell(current_cell)
		for cell_id in match_state.get_route_options():
			var cell: Dictionary = match_state._graph.get_cell(cell_id)
			var offset := Vector2(int(cell.col)-int(origin.col),int(cell.row)-int(origin.row))
			rows.append({"cell_id":cell_id,"kind":"legal"})
			rows.append({"cell_id":cell_id,"kind":"branch","yaw":atan2(-offset.y,offset.x)})
	elif phase == "TURN_START_CARD_WINDOW" and not match_state.is_current_player_ai():
		var pending: Dictionary = match_state.get_pending_card_action()
		var cells: Array[String] = []
		if str(pending.get("type","")) == "MACHINE_WORKER_TARGET":
			for property_id in Array(pending.get("property_ids",[])):
				for cell_id in Array(match_state._graph.get_property(str(property_id)).get("landing_cell_ids",[])):
					if not cells.has(str(cell_id)): cells.append(str(cell_id))
		elif str(pending.get("type","")) == "PORTAL_TARGET":
			for function_id in Array(pending.get("function_ids",[])):
				var cell_id := str(match_state._graph.get_function(str(function_id)).get("landing_cell_id",""))
				if not cell_id.is_empty() and not cells.has(cell_id): cells.append(cell_id)
		elif str(pending.get("type", "")) == "CONTROL_TARGET":
			for target in Array(pending.get("targets", [])):
				var cell_id := str(target.get("from_cell_id", ""))
				if bool(target.get("legal", false)) and not cell_id.is_empty() and not cells.has(cell_id): cells.append(cell_id)
		elif str(pending.get("type", "")) == "SUPER_EDGE_CHOICE":
			for cell_id in Array(pending.get("cell_ids", [])): cells.append(str(cell_id))
		elif str(pending.get("type", "")) in ["UTILITY_TARGET", "ESTATE_TARGET"]:
			for target in Array(pending.get("targets", [])):
				var cell_id := str(target.get("target_cell_id", ""))
				if bool(target.get("legal", false)) and not cell_id.is_empty() and not cells.has(cell_id): cells.append(cell_id)
		for cell_id in cells: rows.append({"cell_id":cell_id,"kind":"legal"})
	preview_panel.set_ground_guidance(rows)

func _set_action_buttons_disabled(disabled: bool) -> void:
	if display_settings_button != null: display_settings_button.disabled = disabled or match_state == null or match_state.is_current_player_ai()
	if map_guide_button != null: map_guide_button.disabled = disabled or match_state == null or match_state.is_current_player_ai()
	for child in actions.get_children():
		if child is BaseButton: child.disabled = disabled
	for child in hud_hand.get_children():
		if child is BaseButton: child.disabled = disabled

func _landing_actions() -> void:
	var standard: Dictionary = match_state.get_pending_standard_property_offer()
	if not standard.is_empty():
		_present_standard_property(standard)
		return
	var large: Dictionary = match_state.get_pending_large_property_offer()
	if not large.is_empty():
		_present_large_property(large)
		return
	var bank: Dictionary = match_state.get_pending_bank_visit()
	if not bank.is_empty():
		_present_bank_visit(bank)
		return
	var shop: Dictionary = match_state.get_pending_card_shop()
	if not shop.is_empty():
		_present_card_shop(shop)
		return
	var road_effect: Dictionary = match_state.get_pending_magic_event()
	if not road_effect.is_empty():
		_present_magic_event(road_effect)
		return
	var mental := _player_mental_status(int(match_state.snapshot().get("current_player_index", 0)))
	_button("梦游 · 继续结算" if bool(mental.get("auto_bypass_services", false)) else "继续", func(): match_state.resolve_final_landing_without_effect(); _refresh())

func _present_service(data: Dictionary, confirm_call: Callable, cancel_call: Callable, item_call := Callable()) -> void:
	if _turn_banner != null: _turn_banner.hide_banner()
	# Icons identify existing services; they never choose an action or change state.
	var ui_icons := {"银行":"bank", "卡牌商店":"card_shop", "魔法屋":"magic_house", "随机事件":"random_event", "研究所":"research_card_claim", "大型":"property_large_2x2", "地产":"property_ordinary", "手牌":"card_shop"}
	var caption := str(data.get("kicker", "")) + str(data.get("title", ""))
	for keyword in ui_icons:
		if caption.contains(keyword):
			data["icon_id"] = ui_icons[keyword]
			break
	_service_confirm_callback = confirm_call
	_service_cancel_callback = cancel_call
	_service_item_callback = item_call
	var player_strip := game_hud.get_node_or_null("TopHud/PlayerStatusHud") as Control
	if player_strip != null: player_strip.hide()
	service_panel.present(data)
	service_panel.modulate.a = 1.0
	_service_backdrop.color = UiTheme.BACKGROUND if str(data.get("completion_action_id", "")) == "HOTSEAT_READY" else Color(0.18, 0.22, 0.21, 0.42)
	if preview_panel != null: preview_panel.set_interaction_focus(true)
	_queue_hud_occlusion_refresh()

func _on_service_item_selected(item_id: String) -> void:
	if _service_item_callback.is_valid(): _service_item_callback.call(item_id)

func _on_service_confirmed(item_id: String) -> void:
	# A panel can rebuild synchronously during a purchase. A second signal
	# from that frame must not confirm the newly built panel's next purchase.
	if _busy or _service_confirm_frame == Engine.get_process_frames(): return
	_service_confirm_frame = Engine.get_process_frames()
	if item_id == "DIVINE_NOTICE_ACK" and not _divine_notices.is_empty() and not _busy:
		_ack_divine_notice()
		return
	if item_id == "ROAD_RESULT_ACK" and not _pending_road_result.is_empty() and not _busy:
		_ack_road_result()
		return
	if not _hotseat_pending.is_empty():
		if item_id == "HOTSEAT_READY" and service_panel._selected_id == "HOTSEAT_READY": _accept_hotseat_handoff(str(_hotseat_pending.key))
		return
	# A stale handoff signal must never reach a newly opened grant or transaction.
	if item_id in ["HOTSEAT_READY","ROAD_RESULT_ACK","DIVINE_NOTICE_ACK"]: return
	if _busy or match_state == null or match_state.is_current_player_ai(): return
	if _service_confirm_callback.is_valid(): _service_confirm_callback.call(item_id)
	call_deferred("_restore_player_strip_after_service_close")

func _on_service_cancelled() -> void:
	if _busy or match_state == null or match_state.is_current_player_ai(): return
	if not _hotseat_pending.is_empty(): return
	if _service_cancel_callback.is_valid(): _service_cancel_callback.call()
	call_deferred("_restore_player_strip_after_service_close")

func _restore_player_strip_after_service_close() -> void:
	if game_hud == null or _overview_hidden_service or (service_panel != null and service_panel.visible): return
	var player_strip := game_hud.get_node_or_null("TopHud/PlayerStatusHud") as Control
	if player_strip != null: player_strip.show()
	_queue_hud_occlusion_refresh()

func _pending_feedback() -> String:
	var result := _service_feedback
	_service_feedback = ""
	return result

func _action_feedback(before: Dictionary, label: String) -> String:
	var after: Dictionary = match_state.snapshot()
	var index := int(after.get("current_player_index", 0))
	var before_players: Array = Array(before.get("players", []))
	var after_players: Array = Array(after.get("players", []))
	if index < 0 or index >= before_players.size() or index >= after_players.size(): return label
	var old_player: Dictionary = Dictionary(before_players[index])
	var new_player: Dictionary = Dictionary(after_players[index])
	var details: Array[String] = [label]
	var old_cash := int(old_player.get("cash", 0))
	var new_cash := int(new_player.get("cash", 0))
	if old_cash != new_cash: details.append("现金 %d→%d（%+d）" % [old_cash, new_cash, new_cash - old_cash])
	var old_deposit := int(old_player.get("deposit", 0))
	var new_deposit := int(new_player.get("deposit", 0))
	if old_deposit != new_deposit: details.append("存款 %d→%d（%+d）" % [old_deposit, new_deposit, new_deposit - old_deposit])
	var old_hand: Array = Array(old_player.get("hand", []))
	var new_hand: Array = Array(new_player.get("hand", []))
	if old_hand != new_hand:
		details.append("手牌 %d→%d" % [old_hand.size(), new_hand.size()] if old_hand.size() != new_hand.size() else "手牌已替换")
	var property_change := _property_change_feedback(Dictionary(before.get("properties", {})), Dictionary(after.get("properties", {})))
	if not property_change.is_empty(): details.append(property_change)
	return " · ".join(details)

func _property_change_feedback(before_properties: Dictionary, after_properties: Dictionary) -> String:
	for property_id in after_properties:
		var old_property: Dictionary = Dictionary(before_properties.get(property_id, {}))
		var new_property: Dictionary = Dictionary(after_properties.get(property_id, {}))
		if old_property == new_property: continue
		var old_building: Dictionary = Dictionary(old_property.get("building_state", {}))
		var new_building: Dictionary = Dictionary(new_property.get("building_state", {}))
		var old_level := int(old_building.get("level", 0))
		var new_level := int(new_building.get("level", 0))
		var building_type := str(new_building.get("type", ""))
		var building_name := _large_building_name(building_type) if not building_type.is_empty() else "普通据点"
		if old_level != new_level: return "%s %d级→%d级" % [building_name, old_level, new_level]
		if int(old_property.get("owner_id", -1)) != int(new_property.get("owner_id", -1)): return "%s归属已更新" % building_name
	return ""

func _result_feedback(before: Dictionary, success: bool, success_label: String, failure_label: String) -> String:
	return _action_feedback(before, success_label) if success else "%s · 资源未变化" % failure_label

func _queue_action_feedback(before: Dictionary, success: bool, success_label: String, failure_label: String, effect_tint := Color("b1c5a7")) -> void:
	if success and _new_card_fizzle(before):
		_service_feedback = "用牌失败 · 已消耗卡牌与一次用牌机会，卡牌效果未生效"
		_pending_action_toast = {"message":_service_feedback,"success":false,"tint":effect_tint,"cell_id":""}
		return
	var committed_label := success_label
	if success:
		var road_result := _queue_road_result(before, match_state.snapshot())
		if not road_result.is_empty(): committed_label = str(road_result.title)
	_service_feedback = _result_feedback(before, success, committed_label, failure_label)
	# Card identities and hand deltas in the toast are private. Keep only this
	# transaction's generic public completion and public wallet change.
	if success and success_label.begins_with("已购买「"):
		_journal_record_shop_purchase(before, match_state.snapshot())
	var effect_cell := ""
	var completed_properties: Array[String] = []
	if success:
		var old_properties: Dictionary = Dictionary(before.get("properties", {}))
		var new_properties: Dictionary = Dictionary(match_state.snapshot().get("properties", {}))
		for property_id in new_properties:
			var old_record: Dictionary = Dictionary(old_properties.get(property_id, {}))
			var new_record: Dictionary = Dictionary(new_properties[property_id])
			var old_level: int = int(Dictionary(old_record.get("building_state", {})).get("level", 0))
			var new_level: int = int(Dictionary(new_record.get("building_state", {})).get("level", 0))
			var acquired: bool = int(old_record.get("owner_id", -1)) < 0 and int(new_record.get("owner_id", -1)) >= 0
			if acquired or new_level > old_level:
				completed_properties.append(str(property_id))
		for property_id in new_properties:
			if old_properties.get(property_id, {}) == new_properties[property_id]: continue
			var property: Dictionary = match_state._graph.get_property(str(property_id))
			var landings: Array = Array(property.get("landing_cell_ids", []))
			if not landings.is_empty():
				effect_cell = str(landings[0])
				break
	_pending_action_toast = {"message":_service_feedback, "success":success, "tint":effect_tint, "cell_id":effect_cell, "completed_properties":completed_properties}
	if success:
		var wallet_changes: Array = []
		var old_players: Array = Array(before.get("players", []))
		var new_players: Array = Array(match_state.snapshot().get("players", []))
		for seat in range(mini(old_players.size(), new_players.size())):
			var cash_delta: int = int(new_players[seat].get("cash", 0)) - int(old_players[seat].get("cash", 0))
			var deposit_delta: int = int(new_players[seat].get("deposit", 0)) - int(old_players[seat].get("deposit", 0))
			if cash_delta != 0 or deposit_delta != 0:
				wallet_changes.append({"seat":seat,"cash":cash_delta,"deposit":deposit_delta})
		_pending_action_toast["wallet_changes"] = wallet_changes

func _show_queued_action_feedback(state: Dictionary) -> void:
	if _pending_action_toast.is_empty():
		return
	var feedback := _pending_action_toast
	_pending_action_toast = {}
	var audio_message := str(feedback.get("message", ""))
	if action_feedback_enabled and bool(feedback.get("success", false)) and preview_panel != null:
		for change in Array(feedback.get("wallet_changes", [])):
			preview_panel.play_wallet_change(int(change.seat), int(change.cash), int(change.deposit))
		for property_id in Array(feedback.get("completed_properties", [])):
			preview_panel.play_property_completion_effect(str(property_id), Color(feedback.get("tint", Color("b1c5a7"))))
	if not bool(feedback.get("success", false)):
		MapFAudio.play_cue("ui_cancel")
	elif audio_message.contains("建设") or audio_message.contains("升级") or audio_message.contains("建造"):
		MapFAudio.play_cue("build")
	elif audio_message.contains("买地") or audio_message.contains("购地") or audio_message.contains("购买"):
		MapFAudio.play_cue("buy")
	elif audio_message.contains("租金") or audio_message.contains("收租"):
		MapFAudio.play_cue("rent")
	if action_feedback_enabled and action_toast != null:
		action_toast.show_feedback(str(feedback.get("message", "")), bool(feedback.get("success", false)))
	if not action_feedback_enabled or not bool(feedback.get("success", false)) or preview_panel == null or not preview_panel.has_method("play_landing_effect"):
		return
	if not str(feedback.get("cell_id", "")).is_empty():
		preview_panel.play_landing_effect(str(feedback.cell_id), Color(feedback.get("tint", Color("b1c5a7"))))
		return
	var players: Array = Array(state.get("players", []))
	var index := int(state.get("current_player_index", -1))
	if index >= 0 and index < players.size():
		preview_panel.play_landing_effect(str(Dictionary(players[index]).get("current_cell_id", "")), Color(feedback.get("tint", Color("b1c5a7"))))

func _defer_current_service(note: String) -> void:
	if service_panel != null: service_panel.hide()
	_restore_player_strip_after_service_close()
	if preview_panel != null: preview_panel.set_interaction_focus(false)
	_clear_children(actions)
	status.text = note + "\n可随时点击“查看当前事项”继续处理。"
	_button("查看当前事项", _refresh, "重新打开尚未处理的当前事项")

func _road_effect_name(result: Dictionary) -> String:
	var effect: Dictionary = Dictionary(result.get("effect", {}))
	return str(effect.get("label", "道路效果已结算"))

func _machine_worker_target_name(property_id: String) -> String:
	var property: Dictionary = match_state._graph.get_property(property_id)
	var zone := str(property.get("zone", "地图 F"))
	var landing_ids: Array = Array(property.get("landing_cell_ids", []))
	var road_label := "附近道路"
	if not landing_ids.is_empty():
		var cell: Dictionary = match_state._graph.get_cell(str(landing_ids[0]))
		road_label = "第 %d 行第 %d 列道路" % [int(cell.get("row", 0)), int(cell.get("col", 0))]
	return "%s · %s据点" % [zone, road_label]

func _standard_action_label(offer: Dictionary, choice: String) -> String:
	var outcome := str(offer.get("outcome", ""))
	if outcome == "BUY_OFFER": return "据点操作已完成 · 购买一级据点"
	if outcome == "RECLAIM_OFFER": return "据点操作已完成 · 接管 %d 级据点" % int(offer.get("retained_level", 0))
	if outcome == "UPGRADE_OFFER": return "自有空地已重建一级据点" if bool(offer.get("owned_empty_build", false)) else "据点操作已完成 · 升级普通据点"
	if choice == "PAY":
		if bool(offer.get("team_rent_exempt", false)): return "队友地产 · 本次免租"
		if bool(offer.get("divine_rent_exempt", false)): return "财神同行 · 本次免租"
		if bool(offer.get("bare_land_no_rent", false)): return "空地尚未建房 · 不收租金"
		return "据点操作已完成 · 支付租金 %d" % int(offer.get("rent_due", 0))
	if choice == "FREE": return "据点操作已完成 · 使用免费卡免租"
	return "据点操作已完成 · 继续结算"

func _large_action_label(offer: Dictionary, choice: String) -> String:
	var outcome := str(offer.get("outcome", ""))
	if outcome == "BUY_AND_BUILD_OFFER": return "大型地产操作已完成 · 建造%s" % _large_building_name(choice)
	if outcome == "RECLAIM_OFFER": return "大型地产操作已完成 · 接管%s" % _large_building_name(str(offer.get("building_type", "")))
	if outcome == "UPGRADE_OFFER": return "大型地产操作已完成 · 升级%s" % _large_building_name(str(offer.get("building_type", "")))
	return "大型地产操作已完成 · 继续结算"

func _magic_effect_label(pending: Dictionary, effect_id: String) -> String:
	for raw_choice in Array(pending.get("choices", [])):
		var choice: Dictionary = Dictionary(raw_choice)
		if str(choice.get("effect_id", "")) == effect_id: return "道路效果已结算 · %s" % str(choice.get("label", "道路效果"))
	return "道路效果已结算"

func _current_player_snapshot() -> Dictionary:
	var snapshot: Dictionary = match_state.snapshot()
	var players: Array = Array(snapshot.get("players", []))
	var index := int(snapshot.get("current_player_index", 0))
	return Dictionary(players[index]) if index >= 0 and index < players.size() else {}

func _present_research_grant(grant: Dictionary) -> void:
	var hand: Array = Array(grant.get("hand", []))
	var items: Array = []
	if hand.size() >= int(grant.get("hand_limit", 0)):
		for card in hand: items.append({"id":str(card), "title":"替换「%s」" % _card_name(str(card)), "summary":"领取研究所新牌：%s" % _card_name(str(grant["card_id"])), "badge":"确认后才会替换", "confirm_label":"确认换牌"})
		items.append({"id":"FORGO", "title":"放弃新牌", "summary":"保留当前六张手牌", "confirm_label":"确认放弃"})
	else:
		items.append({"id":"RECEIVE", "title":"领取「%s」" % _card_name(str(grant["card_id"])), "summary":_card_description(str(grant["card_id"]))})
	var description := "手牌已满：选择替换一张旧牌，或放弃本次新牌。" if hand.size() >= int(grant.get("hand_limit", 0)) else "本回合获得一张研究所来牌，确认后加入手牌。"
	_present_service({"kicker":"研究所来牌", "auto_select_single":true, "title":"领取研究成果", "description":description, "metrics":[{"text":"当前手牌 %d/%d" % [hand.size(), int(grant.get("hand_limit", 0))]}], "items":items, "columns":1 if items.size() == 1 else 2, "confirm_label":"确认领取", "cancel_label":"暂不处理", "feedback":_pending_feedback()}, func(choice):
		var before: Dictionary = match_state.snapshot()
		var success: bool = match_state.resolve_pending_research_card_grant("" if choice == "RECEIVE" else choice)
		_queue_action_feedback(before, success, "已放弃研究所新牌 · 保留原手牌" if choice == "FORGO" else "研究所新牌已领取", "研究所来牌未处理", Color("86c7ff"))
		_refresh(), func(): _defer_current_service("研究所来牌尚未处理"))

func _present_pending_card_action(card_action: Dictionary) -> void:
	var kind := str(card_action.get("type", ""))
	if kind == "ESTATE_TARGET":
		_present_estate_card_action(card_action)
		return
	var items: Array = []
	var title := "卡牌选择"
	var description := "选择一个合法目标后确认；取消不会消耗手牌。"
	var columns := 3
	if kind == "DIE_CHOICE":
		title = "%s · 设定骰子" % _card_name(str(card_action.get("card_id", "")))
		description = "选择本次掷骰点数。确认后会消耗该卡，并进入 GO。"
		if str(card_action.get("card_id", "")) == "SUPER_DIE" and int(card_action.get("max", 6)) == 1:
			description = "乌龟状态下只能走1步。此处选点暂不耗卡，下一步选择道路并最终确认后才会消耗卡牌。"
		columns = 4
		for value in range(int(card_action.get("min", 1)), int(card_action.get("max", 6)) + 1): items.append({"id":str(value), "title":str(value), "summary":"点"})
	elif kind == "MACHINE_WORKER_TARGET":
		title = "机器工人 · 选择普通据点"
		description = "只可选择自己未满级的普通据点。确认后耗卡并免费升一级；取消不耗卡。"
		for property_id in Array(card_action.get("property_ids", [])):
			items.append({"id":str(property_id), "title":_machine_worker_target_name(str(property_id)), "summary":"免费提升一级"})
	elif kind == "PORTAL_TARGET":
		title = "随意门 · 选择目的地"
		description = "只可选择公开的非起点功能格。确认后耗卡、移动并处理新落点；取消不耗卡。"
		for function_id in Array(card_action.get("function_ids", [])):
			items.append({"id":str(function_id), "title":_function_target_name(str(function_id)), "summary":"前往并处理该功能点"})
	elif kind == "CONTROL_TARGET":
		title = "%s · 选择角色" % _card_name(str(card_action.get("card_id", "")))
		description = "先选角色并查看效果，再确认用卡。自己、队友和对手都按道路距离判定；取消不耗牌。"
		if str(card_action.get("card_id", "")) in ["HIBERNATE", "SLEEPWALK"]: description = _card_description(str(card_action.card_id)) + "\n先查看目标与影响，再独立确认；取消不耗牌。"
		columns = 2
		for target in Array(card_action.get("targets", [])):
			var preview: Dictionary = match_state.preview_control_card(str(card_action.get("card_id", "")), int(target.get("seat", -1)))
			if str(preview.get("card_id", "")) == "REVERSE" and bool(preview.get("ok", false)):
				preview["next_location_name"] = _edge_direction_label(str(preview.get("from_cell_id", "")), str(preview.get("next_cell_id", "")))
			items.append(ControlPresentation.target_item(preview))
	elif kind == "SUPER_EDGE_CHOICE":
		title = "超级骰子 · 选择一步方向"
		description = "乌龟状态下本次只走1步；先选真实相邻道路，再确认耗卡。此时取消仍不消耗卡牌。"
		for cell_id in Array(card_action.get("cell_ids", [])):
			items.append({"id":str(cell_id), "title":_edge_direction_label(str(_current_player_snapshot().get("current_cell_id", "")),str(cell_id)), "summary":"沿这条道路走1步；不受糊涂神随机朝向影响"})
	elif kind == "UTILITY_TARGET":
		var card_id := str(card_action.get("card_id", ""))
		title = "%s · 选择对象" % _card_name(card_id)
		description = _card_description(card_id) + "\n先选择一项，再确认用卡；取消不耗牌。"
		columns = 1 if card_id in ["INVITE_GOD", "DIVINE_FAVOR"] else 2
		for target in Array(card_action.get("targets", [])):
			var preview: Dictionary = match_state.preview_utility_card(card_id,str(target.get("choice_id", "")))
			items.append(UtilityPresentation.target_item(card_id,preview,match_state.snapshot().players))
	_present_service({"kicker":"手牌使用", "title":title, "description":description, "items":items, "columns":columns, "scroll_choices":(kind == "MACHINE_WORKER_TARGET" and items.size() > 12) or (kind == "UTILITY_TARGET" and items.size() > 4), "selection_kind":"TARGET", "confirm_label":"确认选择", "cancel_label":"取消用卡", "feedback":_pending_feedback()}, func(choice):
		var before: Dictionary = match_state.snapshot()
		var success: bool = false
		if kind == "DIE_CHOICE": success = match_state.choose_pending_card_die(int(choice))
		elif kind == "MACHINE_WORKER_TARGET": success = match_state.choose_machine_worker_target(choice)
		elif kind == "PORTAL_TARGET": success = match_state.choose_portal_target(choice)
		elif kind == "CONTROL_TARGET": success = match_state.choose_control_card_target(int(choice), str(card_action.get("command_id", "")))
		elif kind == "SUPER_EDGE_CHOICE": success = match_state.choose_pending_super_edge(choice, str(card_action.get("command_id", "")))
		elif kind == "UTILITY_TARGET": success = match_state.choose_utility_card_target(choice,str(card_action.get("command_id", "")))
		var confirmed_label := "%s 已确认" % _card_name(str(card_action.get("card_id", "卡牌")))
		if success and not match_state.get_pending_card_action().is_empty(): confirmed_label = "已选择点数 · 继续选择道路后才会耗卡"
		for event in match_state.get_control_events_after(int(Dictionary(before.get("control_state", {})).get("event_seq", 0))):
			if str(event.get("outcome", "")) == "FIZZLED": confirmed_label = "用牌失败 · 已消耗卡牌与一次用牌机会"
		if match_state.has_method("get_utility_events_after"):
			for event in match_state.get_utility_events_after(int(Dictionary(before.get("utility_state", {})).get("event_seq", 0))):
				if str(event.get("outcome", "")) == "FIZZLED": confirmed_label = "用牌失败 · 已消耗卡牌与一次用牌机会"
		if success and kind in ["DIE_CHOICE","MACHINE_WORKER_TARGET","PORTAL_TARGET"]:
			_queue_basic_card_result(before,match_state.snapshot(),str(card_action.get("card_id","")),choice)
		_queue_action_feedback(before, success, confirmed_label, "%s 未生效" % _card_name(str(card_action.get("card_id", "卡牌"))), Color("b889ff"))
		_refresh(), func():
		var cancelled: bool = match_state.cancel_pending_card_action()
		_service_feedback = "已取消用卡 · 手牌和资产未变化" if cancelled else "取消用卡失败 · 手牌和资产未变化"
		_refresh())

func _present_estate_card_action(card_action: Dictionary) -> void:
	var card := str(card_action.get("card_id", ""))
	var command_id := str(card_action.get("command_id", ""))
	var own_stage := card == "SWAP_HOUSE" and str(card_action.get("stage", "")) == "OWN_PLOT"
	var swap_target := card == "SWAP_HOUSE" and not own_stage
	var players: Array = match_state.snapshot().players
	var items: Array = []
	for row in Array(card_action.get("targets", [])):
		var preview: Dictionary = Dictionary(row) if own_stage else match_state.preview_estate_card(card, str(row.get("choice_id", "")))
		preview = preview.duplicate(true)
		var plot_id := str(preview.get("target_plot_id", preview.get("own_plot_id", "")))
		if not plot_id.is_empty(): preview["property_name"] = _machine_worker_target_name(plot_id)
		for change in Array(preview.get("property_changes", [])):
			if not str(change.get("plot_id", "")).is_empty(): change["property_name"] = _machine_worker_target_name(str(change.plot_id))
		items.append(EstatePresentation.target_item(card, preview, players, own_stage))
	var title := _card_name(card) + (" · 先选自己的住宅" if own_stage else " · 选择地产与效果")
	if swap_target: title = "换屋卡 · 再选对方住宅"
	var description := _card_description(card) + "\n先选一项查看变更，再独立确认；确认前不扣卡或现金。"
	_present_service({"kicker":"手牌使用", "title":title, "description":description, "items":items, "columns":1, "scroll_choices":items.size() > 2, "selection_kind":"TARGET", "confirm_label":"选择后确认", "cancel_label":"返回重选我的住宅" if swap_target else "取消用卡", "feedback":_pending_feedback()}, func(choice):
		var before: Dictionary = match_state.snapshot()
		var success: bool = false
		if own_stage:
			var own_plot := ""
			for row in Array(card_action.get("targets", [])):
				if str(row.get("choice_id", row.get("target_plot_id", ""))) == choice:
					own_plot = str(row.get("own_plot_id", row.get("target_plot_id", "")))
					break
			success = match_state.select_estate_swap_source(own_plot, command_id)
		else:
			success = match_state.choose_estate_card_target(choice, command_id)
		var label := "已选自己的住宅 · 继续选对方住宅，尚未耗卡" if own_stage else _card_name(card) + " 已确认"
		for event in match_state.get_estate_events_after(int(Dictionary(before.get("estate_state", {})).get("event_seq", 0))):
			if str(event.get("outcome", "")) == "FIZZLED": label = "用牌失败 · 已消耗卡牌与一次用牌机会，地产未改变"
		_queue_action_feedback(before, success, label, "地产选择未生效 · 查看提示后重选", Color("b889ff"))
		_refresh(), func():
		var success: bool = match_state.reset_estate_swap_source(command_id) if swap_target else match_state.cancel_pending_card_action()
		_service_feedback = ("已返回 · 重新选择自己的住宅" if swap_target else "已取消 · 手牌与资产未变化") if success else "未能返回 · 请检查当前操作"
		_refresh(), func(choice):
		# Looking at a candidate moves only the camera, never the pawn or state.
		for row in Array(card_action.get("targets", [])):
			if str(row.get("choice_id", "")) != choice or not bool(row.get("legal", false)): continue
			var cell_id := str(row.get("target_cell_id", row.get("own_cell_id", "")))
			if cell_id.is_empty(): continue
			preview_panel.focus_cell(cell_id)
			var marks: Array = [{"cell_id":cell_id,"kind":"selected"}]
			var own_cell := str(row.get("own_cell_id", ""))
			if not own_cell.is_empty() and own_cell != cell_id: marks.append({"cell_id":own_cell,"kind":"legal"})
			preview_panel.set_ground_guidance(marks)
			break)

func _property_cost_summary(price: int, cash: int) -> String:
	if cash < price:
		return "费用 %d · 现金还差 %d\n存款不会自动取出" % [price, price - cash]
	return "费用 %d\n现金 %d → %d" % [price, cash, cash - price]

func _standard_property_summary(offer: Dictionary, player: Dictionary) -> String:
	var summary := _property_cost_summary(int(offer.get("price", 0)), int(player.get("cash", 0)))
	if offer.has("base_rent_before") and offer.has("base_rent_after"):
		summary += "\n基础租金 %d → %d" % [int(offer.base_rent_before), int(offer.base_rent_after)]
	elif offer.has("base_rent_after"):
		summary += "\n基础租金 %d（未计加成）" % int(offer.base_rent_after)
	return summary

func _property_building_context() -> Dictionary:
	var landing: Dictionary = match_state.get_pending_landing()
	var lot: Dictionary = _property_preview_lot(Dictionary(landing.get("property", {})))
	var state: Dictionary = match_state.snapshot()
	var runtime: Dictionary = Dictionary(Dictionary(state.get("properties", {})).get(str(lot.get("property_id", "")), {}))
	return {"lot":lot, "building":Dictionary(runtime.get("building_state", {}))}

func _property_preview_lot(catalog: Dictionary) -> Dictionary:
	var lot := catalog.duplicate(true)
	if preview_panel != null:
		var metadata := preview_panel.get_property_presentation_metadata(str(catalog.get("property_id", "")))
		if metadata.has("center"): lot["center"] = metadata["center"]
	return lot

func _property_preview_descriptor(lot: Dictionary, large: bool, building_type: String, level: int) -> Variant:
	if large: return BuildingPreview.for_large(building_type, level)
	return BuildingPreview.for_standard(lot, level, not bool(ProjectSettings.get_setting("production/use_legacy_scenery", false)))

func _attach_property_previews(items: Array, offer: Dictionary, player: Dictionary, context: Dictionary, large: bool) -> void:
	# These fields are consumed only by ServicePanel. Match callbacks, prices,
	# requests and selected action IDs are deliberately unchanged.
	var lot: Dictionary = Dictionary(context.get("lot", {}))
	var current: Dictionary = Dictionary(context.get("building", {}))
	var outcome := str(offer.get("outcome", ""))
	var current_model: Variant = BuildingPreview.for_property(lot, current, not bool(ProjectSettings.get_setting("production/use_legacy_scenery", false)))
	for item_value in items:
		var item: Dictionary = item_value
		var preview := {"mode":"CURRENT", "current":current_model, "empty_text":"空地 · 尚未建造" if current.is_empty() else "当前建筑外观资料不可用"}
		if outcome in ["BUY_OFFER", "BUY_AND_BUILD_OFFER"]:
			preview = {"mode":"BUILD", "after":_property_preview_descriptor(lot, large, str(item.get("id", "")), 1)}
		elif outcome == "RECLAIM_OFFER":
			preview = {"mode":"CURRENT", "current":_property_preview_descriptor(lot, large, str(offer.get("building_type", "")), int(offer.get("retained_level", 0))), "caption":"接管后保留"}
		elif outcome == "UPGRADE_OFFER":
			var level := int(offer.get("from_level", 0))
			var building_type := str(offer.get("building_type", ""))
			preview = {"mode":"UPGRADE", "before":_property_preview_descriptor(lot, large, building_type, level), "after":_property_preview_descriptor(lot, large, building_type, level + 1), "before_empty":level == 0}
		item["building_preview"] = preview
		if bool(item.get("disabled", false)) and str(item.get("disabled_reason", "")).is_empty():
			var price := int(offer.get("total_price", 0)) if outcome == "BUY_AND_BUILD_OFFER" else int(offer.get("price", 0))
			var shortage := price - int(player.get("cash", 0))
			if shortage > 0: item["disabled_reason"] = "现金不足，尚差 %d；存款不会自动取出。" % shortage

func _present_standard_property(offer: Dictionary) -> void:
	var outcome := str(offer.get("outcome", ""))
	var player := _current_player_snapshot()
	var items: Array = []
	var action := "CANCEL"
	var preview_context := _property_building_context()
	var current_building: Dictionary = Dictionary(preview_context.get("building", {}))
	var title := "普通据点"
	var description := "确认后完成这块地的本次处理。"
	if outcome == "BUY_OFFER":
		action = "BUY_CONFIRM"; title = "购买一级据点"; description = "确认后拥有一级据点；放弃则结束本次购买机会。"
		items.append({"id":action, "title":"购买一级据点", "summary":_standard_property_summary(offer, player), "disabled":int(player.get("cash", 0)) < int(offer.get("price", 0))})
	elif outcome == "RECLAIM_OFFER":
		action = "RECLAIM_CONFIRM"; title = "接管保留据点"; description = "接管保留已有等级；放弃则结束本次接管机会。"
		items.append({"id":action, "title":"接管 %d 级据点" % int(offer.get("retained_level", 0)), "summary":_standard_property_summary(offer, player), "disabled":int(player.get("cash", 0)) < int(offer.get("price", 0))})
	elif outcome == "UPGRADE_OFFER":
		action = "UPGRADE_CONFIRM"; title = "升级自有据点"; description = "基础租金如下；实际收取还会受商业加成、角色天赋、卡牌和减免影响。放弃则本次不升级。"
		if bool(offer.get("owned_empty_build", false)):
			title = "重建自有空地"; description = "地权仍属于你。本次只支付重建一级据点的费用，放弃则保持空地，不收取费用。"
		items.append({"id":action, "title":"%d 级 → %d 级" % [int(offer.get("from_level", 0)), int(offer.get("from_level", 0)) + 1], "summary":_standard_property_summary(offer, player), "disabled":int(player.get("cash", 0)) < int(offer.get("price", 0))})
	elif outcome == "RENT_DUE":
		title = "进入他人据点"; description = "租金只用现金支付，存款不会自动取出。现金不足会破产：现金和存款交给地主，地产变无主但保留建筑。"
		var cannot_pay := int(player.get("cash", 0)) < int(offer.get("rent_due", 0))
		var exempt := bool(offer.get("team_rent_exempt", false)) or bool(offer.get("divine_rent_exempt", false)) or bool(offer.get("bare_land_no_rent", false))
		var pay_title := "现金不足 · 确认破产" if cannot_pay else "支付租金"
		if bool(offer.get("team_rent_exempt", false)): pay_title = "队友地产 · 免租通过"
		elif bool(offer.get("divine_rent_exempt", false)): pay_title = "财神同行 · 免租通过"
		elif bool(offer.get("bare_land_no_rent", false)): pay_title = "未建房的空地 · 免费通过"
		if exempt: description = "这次无需缴租。确认后继续，不消耗免费卡、涨价或公园减免。"
		items.append({"id":"PAY", "title":pay_title, "summary":"不消耗卡牌或一次性减免" if exempt else "应付 %d" % int(offer.get("rent_due", 0))})
		if match_state.can_use_free_card_on_pending_rent(): items.append({"id":"FREE", "title":"使用免费卡", "summary":"消耗一张卡，免本笔租金"})
	else:
		if bool(offer.get("divine_build_blocked", false)):
			title = "衰神同行 · 暂不能自愿升级"; description = "伊冯同行期间，停在自有普通地块不能付费升级。继续不会扣款，购买新地不受影响。"
		elif bool(_player_mental_status(int(match_state.snapshot().get("current_player_index", 0))).get("denies_voluntary", false)):
			title = "梦游中 · 本次不办理地产"
			description = "本次不买地、不升级；不会为这些操作扣钱。必须支付的租金仍会正常结算。"
		elif str(offer.get("reason", "")) == "MAX_LEVEL":
			title = "据点已达满级"; description = "当前据点为 %d 级，已无可付费升级项目。确认继续，不收取升级费用。" % int(current_building.get("level", 0))
		items.append({"id":"CONTINUE", "title":"继续", "summary":"结算当前落点"})
	_attach_property_previews(items, offer, player, preview_context, false)
	_present_service({"kicker":"地产服务", "auto_select_single":true, "title":title, "description":description, "metrics":[{"text":"现金 %s" % UiTheme.amount(int(player.get("cash", 0)))}, {"text":"存款 %s" % UiTheme.amount(int(player.get("deposit", 0)))}], "items":items, "columns":1, "confirm_label":"确认操作", "cancel_label":"稍后处理" if outcome == "RENT_DUE" else "放弃本次机会", "feedback":_pending_feedback()}, func(choice):
		var before: Dictionary = match_state.snapshot()
		var success: bool = false
		var service_context := _service_result_context(choice)
		if choice == "PAY": success = match_state.pay_pending_standard_rent()
		elif choice == "FREE": success = match_state.use_free_card_on_pending_rent()
		elif choice == "CONTINUE": success = match_state.resolve_final_landing_without_effect()
		else: success = match_state.resolve_pending_standard_property(choice)
		var label := _standard_action_label(offer, choice)
		if success and choice in ["PAY","FREE"]:
			_queue_rent_result(before,match_state.snapshot(),offer,choice)
			if not _pending_road_result.is_empty(): label = str(_pending_road_result.title)
		elif success: _queue_service_result(before,match_state.snapshot(),service_context)
		_queue_action_feedback(before, success, label, "据点操作未完成", Color("e4bf65"))
		_refresh(), func():
		if outcome != "RENT_DUE":
			var before: Dictionary = match_state.snapshot(); match_state.resolve_pending_standard_property("CANCEL"); _service_feedback = _action_feedback(before, "已放弃据点操作"); _refresh()
		else: _defer_current_service("租金尚未结清"))

func _present_large_property(offer: Dictionary) -> void:
	var outcome := str(offer.get("outcome", ""))
	var player := _current_player_snapshot()
	var items: Array = []
	var preview_context := _property_building_context()
	var current_building: Dictionary = Dictionary(preview_context.get("building", {}))
	var title := "大型建筑地块"
	var description := "选择要建设、接管或升级的设施。"
	if outcome == "BUY_AND_BUILD_OFFER":
		title = "选择大型建筑"
		description = "地价 %d＋初建 %d＝%d。确认后购入并建成一级；确认前取消不扣款、不占地。" % [int(offer.get("purchase_price", 0)), int(offer.get("build_price", 0)), int(offer.get("total_price", 0))]
		if bool(offer.get("owned_empty_build", false)):
			title = "重建自有大型空地"; description = "土地仍属于你，不再收地价。选择设施后支付建造费 %d，建成一级；取消不扣款。" % int(offer.get("build_price", 0))
		for building_type in Array(offer.get("available_types", [])):
			items.append({"id":str(building_type), "title":_large_building_name(str(building_type)), "summary":_large_effect_description(str(building_type), 1), "badge":_property_cost_summary(int(offer.get("total_price", 0)), int(player.get("cash", 0))), "disabled":int(player.get("cash", 0)) < int(offer.get("total_price", 0))})
	elif outcome == "RECLAIM_OFFER":
		title = "接管大型建筑"
		description = "只收地价 %d；保留原类型和等级，不再付初建费。确认前取消不变。" % int(offer.get("price", 0))
		items.append({"id":"RECLAIM_CONFIRM", "title":"接管 %s · %d级" % [_large_building_name(str(offer.get("building_type", ""))), int(offer.get("retained_level", 0))], "summary":_large_effect_description(str(offer.get("building_type", "")), int(offer.get("retained_level", 1))), "badge":_property_cost_summary(int(offer.get("price", 0)), int(player.get("cash", 0))), "disabled":int(player.get("cash", 0)) < int(offer.get("price", 0))})
	elif outcome == "UPGRADE_OFFER":
		title = "%s升级" % _large_building_name(str(offer.get("building_type", "")))
		description = "当前：%s\n升级后：%s" % [_large_effect_description(str(offer.get("building_type", "")), int(offer.get("from_level", 1))), _large_effect_description(str(offer.get("building_type", "")), int(offer.get("from_level", 1)) + 1)]
		if str(offer.get("building_type", "")) == "RESEARCH_INSTITUTE" and int(offer.get("from_level", 1)) >= 3:
			description += "\n本次升级仅提升建筑外观和投入资产；产卡速度与范围不变，不立即赠牌。"
		items.append({"id":"UPGRADE_CONFIRM", "title":"%d 级 → %d 级" % [int(offer.get("from_level", 0)), int(offer.get("from_level", 0)) + 1], "summary":_property_cost_summary(int(offer.get("price", 0)), int(player.get("cash", 0))), "disabled":int(player.get("cash", 0)) < int(offer.get("price", 0))})
	else:
		if outcome == "OTHER_OWNER_PENDING_EFFECT":
			title = "他人大型建筑" if not current_building.is_empty() else "他人大型空地"
			description = "此地产属于其他玩家，你不能购买或升级。当前规则不向访客收取大型地产租金；确认继续，不扣款。"
		elif str(offer.get("reason", "")) == "MAX_LEVEL":
			title = "大型建筑已达满级"
			description = "%s当前 %d 级，已无可付费升级项目。确认继续，不收取升级费用。" % [_large_building_name(str(current_building.get("type", ""))), int(current_building.get("level", 0))]
		else:
			description = "本次没有可办理的购买或升级项目。确认继续，不收取建设费用。"
		items.append({"id":"CONTINUE", "title":"继续结算", "summary":"不购买、不升级、不扣款"})
	_attach_property_previews(items, offer, player, preview_context, true)
	_present_service({"kicker":"大型地产", "auto_select_single":true, "title":title, "description":description, "metrics":[{"text":"现金 %s" % UiTheme.amount(int(player.get("cash", 0)))}], "items":items, "columns":2 if items.size() > 1 else 1, "confirm_label":"确认操作", "cancel_label":"放弃本次机会" if outcome in ["BUY_AND_BUILD_OFFER", "RECLAIM_OFFER", "UPGRADE_OFFER"] else "稍后处理", "feedback":_pending_feedback()}, func(choice):
		var before: Dictionary = match_state.snapshot()
		var success: bool = false
		var service_context := _service_result_context("BUY_AND_BUILD_CONFIRM" if outcome == "BUY_AND_BUILD_OFFER" else choice)
		if choice == "CONTINUE": success = match_state.resolve_final_landing_without_effect()
		elif outcome == "BUY_AND_BUILD_OFFER": success = match_state.resolve_pending_large_property("BUY_AND_BUILD_CONFIRM", choice)
		else: success = match_state.resolve_pending_large_property(choice)
		if success: _queue_service_result(before,match_state.snapshot(),service_context)
		_queue_action_feedback(before, success, _large_action_label(offer, choice), "大型地产操作未完成", Color("e4bf65"))
		_refresh(), func():
		if outcome in ["BUY_AND_BUILD_OFFER", "RECLAIM_OFFER", "UPGRADE_OFFER"]:
			var before: Dictionary = match_state.snapshot(); match_state.resolve_pending_large_property("CANCEL"); _service_feedback = _action_feedback(before, "已放弃大型地产操作"); _refresh()
		else: _defer_current_service("大型地产效果尚未处理"))

func _large_effect_description(building_type: String, level: int) -> String:
	var effects: Dictionary = match_state._rules.get_rules().get("large_property", {}).get("effects", {})
	var config: Dictionary = effects.get(building_type, {})
	match building_type:
		"COMMERCIAL_CENTER": return "自有普通地租金 +%d%%\n多座取最高，不叠加" % _large_level_value(config,"standard_rent_bonus_percent",level)
		"ENERGY_CENTER": return "每个己方回合开始 +%d 现金\n每座独立发放" % _large_level_value(config,"own_turn_start_cash",level)
		"RESEARCH_INSTITUTE": return "每 %d 个己方回合产一张卡\n每座独立计数；%s" % [int(config.get("own_turns_per_card",3)),"三级起可产全部18种卡" if level >= 3 else "随等级扩展可产卡种类"]
		"PARK": return "准备下笔租金减免 %d%%\n只用一次，多个减免取最高" % _large_level_value(config,"next_rent_discount_percent",level)
	return "效果资料缺失"

func _large_level_value(config: Dictionary, field: String, level: int) -> int:
	var values: Array = config.get(field,[])
	if level < 1 or level > values.size(): return 0
	return int(values[level-1])

func _present_bank_visit(visit: Dictionary) -> void:
	var player := _current_player_snapshot()
	var operations: Dictionary = Dictionary(visit.get("visit", {}))
	var items: Array = [
		{"id":"DEPOSIT", "title":"存入", "summary":"现金转为存款", "max_amount":int(player.get("cash", 0)), "disabled":int(operations.get("deposit_operations", 0)) >= 1 or int(player.get("cash", 0)) < 1},
		{"id":"WITHDRAW", "title":"取出", "summary":"存款转为现金", "max_amount":int(player.get("deposit", 0)), "disabled":int(operations.get("withdraw_operations", 0)) >= 1 or int(player.get("deposit", 0)) < 1},
	]
	_present_service({"kicker":"银行服务", "title":"现金与存款", "description":"选择存入或取出，再输入金额（正整数）。本次到访存、取各一次；存款不会自动代付租金。", "metrics":[{"text":"现金 %s" % UiTheme.amount(int(player.get("cash", 0))), "accent":"a6b99b"}, {"text":"存款 %s" % UiTheme.amount(int(player.get("deposit", 0))), "accent":"e4bf65"}], "amount_input":{"label":"存取金额", "initial":500, "min":1, "max":maxi(1, maxi(int(player.get("cash", 0)), int(player.get("deposit", 0)))), "balance_preview":{"cash":int(player.get("cash", 0)), "deposit":int(player.get("deposit", 0))}}, "items":items, "columns":2, "confirm_label":"确认存取", "cancel_label":"离开银行", "feedback":_pending_feedback()}, func(choice):
		var before: Dictionary = match_state.snapshot()
		var amount: int = service_panel.get_amount()
		var service_context := _service_result_context(choice)
		var success: bool = match_state.transact_pending_bank(choice, amount)
		if success: _queue_service_result(before,match_state.snapshot(),service_context)
		_queue_action_feedback(before, success, "银行%s %d 已完成" % ["存入" if choice == "DEPOSIT" else "取出", amount], "银行操作未提交", Color("a6b99b"))
		_refresh(), func():
		match_state.leave_pending_bank()
		_refresh())

func _present_card_shop(shop: Dictionary) -> void:
	var hand: Array = Array(shop.get("hand", []))
	var hand_limit := int(shop.get("hand_limit", 0))
	var purchase_limit := int(shop.get("purchase_limit", 1))
	var purchased := int(shop.get("purchase_count", 1 if bool(Dictionary(shop.get("visit", {})).get("bought", false)) else 0))
	if bool(Dictionary(shop.get("visit", {})).get("bought", false)):
		_present_service({"kicker":"卡牌商店", "title":"本次购买已完成", "description":"本次到店已购买%d/%d张卡。离店后将继续本回合。" % [purchased, purchase_limit], "metrics":[{"text":"手牌 %d/%d" % [hand.size(), hand_limit]}], "items":[{"id":"LEAVE", "title":"离开卡店", "summary":"返回棋盘"}], "columns":1, "completion_action_id":"LEAVE", "confirm_label":"离开卡店", "feedback":_pending_feedback()}, func(_choice): match_state.leave_pending_card_shop(); _refresh(), func(): match_state.leave_pending_card_shop(); _refresh())
		return
	var items: Array = []
	for raw_card_id in Array(shop.get("offers", [])):
		var card_id := str(raw_card_id)
		var stock := int(Dictionary(shop.get("stock", {})).get(card_id, -1))
		var badge := "价格 %d" % int(Dictionary(shop.get("prices", {})).get(card_id, 0))
		if stock >= 0: badge += " · 库存 %d" % stock
		items.append({"id":card_id, "title":_card_name(card_id), "summary":_card_description(card_id), "badge":badge, "card_glyph":true, "disabled":stock == 0 or int(_current_player_snapshot().get("cash", 0)) < int(Dictionary(shop.get("prices", {})).get(card_id, 0))})
	_present_service({"kicker":"卡牌商店", "title":"选择一张商品卡", "description":"本次已购%d/%d张。挑选想带走的卡；手牌已满时，再选择要替换的那张。" % [purchased, purchase_limit], "metrics":[{"text":"现金 %s" % UiTheme.amount(int(_current_player_snapshot().get("cash", 0)))}, {"text":"手牌 %d/%d" % [hand.size(), hand_limit]}], "items":items, "columns":3, "selection_kind":"CARD", "confirm_label":"确认替换" if hand.size() >= hand_limit else "确认购买", "cancel_label":"离开卡店", "feedback":_pending_feedback()}, func(card_id):
		if hand.size() >= hand_limit: _present_card_shop_replacement(shop, card_id)
		else:
			var before: Dictionary = match_state.snapshot()
			_queue_action_feedback(before, match_state.buy_pending_card(card_id), "已购买「%s」" % _card_name(card_id), "购买未提交", Color("f3d067"))
			_refresh(), func(): match_state.leave_pending_card_shop(); _refresh())

func _present_card_shop_replacement(shop: Dictionary, selected_card_id: String) -> void:
	var items: Array = []
	for old_card in Array(shop.get("hand", [])):
		items.append({"id":str(old_card), "title":"替换「%s」" % _card_name(str(old_card)), "summary":"购入「%s」" % _card_name(selected_card_id), "badge":"确认后扣款"})
	items.append({"id":"CANCEL_PURCHASE", "title":"取消这次购买", "summary":"尚未付款；保留手牌，返回商品列表"})
	_present_service({"kicker":"卡牌商店 · 第 2 步", "title":"手牌已满，选择替换", "description":"此处才决定弃掉哪张卡；返回上一步不会消耗现金或手牌。", "items":items, "columns":2, "selection_kind":"CARD", "confirm_label":"确认替换", "cancel_label":"返回商品", "feedback":_pending_feedback()}, func(discard_choice):
		if discard_choice == "CANCEL_PURCHASE":
			_present_card_shop(match_state.get_pending_card_shop())
			return
		var before: Dictionary = match_state.snapshot()
		_queue_action_feedback(before, match_state.buy_pending_card(selected_card_id, discard_choice), "已购买「%s」" % _card_name(selected_card_id), "购买未提交", Color("f3d067"))
		_refresh(), func(): _present_card_shop(shop))

func _road_effect_preview(effect_id: String) -> String:
	var effect: Dictionary = match_state._rules.get_rules().get("road_effects",{}).get("effects",{}).get(effect_id,{})
	var player := _current_player_snapshot()
	if str(effect.get("kind","")) == "CARD":
		return "本次固定赠送「%s」。确认后按实际供给处理；手牌已满再选择替换或放弃。缺牌不会改抽现金或其他卡。" % _card_name(str(effect.get("card_id","")))
	var delta := int(effect.get("delta",0))
	var cash := int(player.get("cash",0))
	if delta < 0:
		var waived: bool = bool(match_state._character_talent(str(player.get("player_id",""))).get("negate_negative_cash_road_effect",false))
		if waived: return "原定费用 %d；%s的角色天赋免除，实际扣款 0。现金 %d → %d，存款不变。" % [absi(delta),str(player.get("player_id","")),cash,cash]
		var actual := mini(cash,absi(delta))
		return "原定费用 %d；实际扣款 %d。现金 %d → %d，存款不变。%s" % [absi(delta),actual,cash,cash-actual,"现金不足时只扣至0；本事件不按租金破产处理。" if actual < absi(delta) else ""]
	return "确认后现金 %d → %d，获得 %d；存款不变。" % [cash,cash+delta,delta]

func _present_magic_event(pending: Dictionary) -> void:
	var items: Array = []
	for raw_choice in Array(pending.get("choices", [])):
		var choice: Dictionary = Dictionary(raw_choice)
		items.append({"id":str(choice.get("effect_id", "")), "title":str(choice.get("label", "未知效果")), "summary":_road_effect_preview(str(choice.get("effect_id",""))), "badge":"%s" % ("任选其一" if str(pending.get("function_type", "")) == "MAGIC_HOUSE" else "本次随机事件")})
	var is_magic := str(pending.get("function_type", "")) == "MAGIC_HOUSE"
	_present_service({"kicker":"魔法屋" if is_magic else "随机事件", "title":"选择道路效果" if is_magic else "本次随机事件", "description":"先选择一项，再按确认；选中不会立即结算。" if is_magic else "本次事件已经确定。查看下方结果说明，再确认处理；暂不处理不会重新抽取。", "metrics":[{"text":"手牌 %d/%d" % [Array(pending.get("hand", [])).size(), int(pending.get("hand_limit", 0))]}], "items":items, "columns":1, "confirm_label":"确认效果", "cancel_label":"暂不处理", "feedback":_pending_feedback()}, func(effect_id):
		var before: Dictionary = match_state.snapshot()
		_queue_action_feedback(before, match_state.resolve_pending_magic_event(effect_id), _magic_effect_label(pending, effect_id), "道路效果未结算", Color("b889ff"))
		_refresh(), func(): _defer_current_service("道路效果尚未处理"))

func _new_card_fizzle(before: Dictionary) -> bool:
	for event in match_state.get_divine_events_after(int(before.get("divine_schedule",{}).get("event_seq",0))):
		if str(event.get("kind","")) == "CARD_FIZZLED": return true
	return false

func _queue_basic_card_result(before: Dictionary, after: Dictionary, card := "", choice := "") -> void:
	if _new_card_fizzle(before): return
	# The turtle SUPER_EDGE result is already owned by ControlPresentation.
	if before.get("pending_card_action",{}).get("type") == "SUPER_EDGE_CHOICE": return
	var seat := int(before.get("current_player_index",-1))
	if seat < 0 or seat != int(after.get("current_player_index",-2)): return
	if card.is_empty():
		for id in BasicCardResult.NAMES:
			if Array(before.players[seat].hand).count(id) > Array(after.players[seat].hand).count(id): card = id; break
	if card == "MACHINE_WORKER" and choice.is_empty():
		for id in after.properties:
			if after.properties[id] != before.properties.get(id,{}): choice = str(id); break
	var target_name := ""
	if card == "MACHINE_WORKER" and not choice.is_empty(): target_name = _machine_worker_target_name(choice)
	if card == "PORTAL": target_name = _function_target_name(choice if not choice.is_empty() else str(after.get("pending_landing",{}).get("function",{}).get("function_id","")))
	var result := BasicCardResult.from_transition(before,after,card,choice,target_name)
	if result.is_empty(): return
	MapFAudio.play_cue("card")
	result.key = str(match_state.get_instance_id())+":"+str(result.key)
	_journal_record_result(result, before)
	_divine_notices.append(result)

func _service_result_context(action := "") -> Dictionary:
	var landing: Dictionary = match_state.get_pending_landing()
	if landing.get("kind") == "FUNCTION" and landing.get("function",{}).get("type") == "BANK": return {"kind":"BANK","action":action}
	if landing.get("kind") != "PROPERTY": return {}
	var catalog: Dictionary = landing.get("property",{})
	var id := str(catalog.get("property_id",""))
	var large: bool = catalog.get("size") == "LARGE_TWO_TILE"
	if action.is_empty():
		var offer: Dictionary = match_state.get_pending_large_property_offer() if large else match_state.get_pending_standard_property_offer()
		action = str({"BUY_OFFER":"BUY_CONFIRM","BUY_AND_BUILD_OFFER":"BUY_AND_BUILD_CONFIRM","UPGRADE_OFFER":"UPGRADE_CONFIRM","RECLAIM_OFFER":"RECLAIM_CONFIRM"}.get(offer.get("outcome",""),""))
	return {"kind":"LARGE_PROPERTY" if large else "STANDARD_PROPERTY","property_id":id,"property_name":_machine_worker_target_name(id),"action":action}

func _queue_service_result(before: Dictionary, after: Dictionary, context: Dictionary) -> void:
	if context.is_empty(): return
	var request := context.duplicate(true)
	if request.get("kind") == "BANK" and str(request.get("action","")).is_empty():
		var seat := int(before.get("current_player_index",-1))
		if seat < 0: return
		request["action"] = "DEPOSIT" if int(after.players[seat].deposit) > int(before.players[seat].deposit) else "WITHDRAW"
	var result := ServiceResult.from_transition(before,after,request)
	if not result.is_empty():
		result["key"] = "%s:%s" % [str(match_state.get_instance_id()),str(result.key)]
		_journal_record_result(result, before)
		_pending_road_result = result

func _queue_rent_result(before: Dictionary, after: Dictionary, offer: Dictionary, choice := "") -> void:
	var result := RentResult.from_transition(before,after,offer,choice)
	if result.is_empty(): return
	result["key"] = "%s:%s" % [str(match_state.get_instance_id()),str(result.key)]
	_journal_record_result(result, before)
	_pending_road_result = result

func _queue_road_result(before: Dictionary, after: Dictionary) -> Dictionary:
	var result := EventResult.from_transition(before, after, CARD_LABELS)
	if not result.is_empty():
		result["key"] = "%s:%s" % [str(match_state.get_instance_id()), str(result.key)]
		_journal_record_result(result, before)
		_pending_road_result = result
	return result

func _present_card_grant(grant: Dictionary) -> void:
	var card_id := str(grant.get("card_id", ""))
	var hand: Array = Array(grant.get("hand", []))
	var full := hand.size() >= int(grant.get("hand_limit", 6))
	var items: Array = []
	var instance_ids: Array = Array(grant.get("hand_instance_ids", []))
	var allowed: Array = Array(grant.get("discardable_instance_ids", []))
	if not full:
		items.append({"id":"GRANT_KEEP", "title":"领取「%s」" % _card_name(card_id), "summary":_card_description(card_id)})
	else:
		for slot in range(mini(hand.size(), instance_ids.size())):
			if str(instance_ids[slot]) not in allowed: continue
			items.append({"id":str(instance_ids[slot]), "title":"替换第%d张 · %s" % [slot + 1, _card_name(str(hand[slot]))], "summary":"弃掉这张旧牌，领取「%s」" % _card_name(card_id)})
	items.append({"id":"FORGO", "title":"放弃这张新牌", "summary":"保留原有手牌；不会重抽，已完成的购买不退费"})
	var source := str(grant.get("source", ""))
	var kicker := "领取卡牌"
	if "FORTUNE" in source.to_upper(): kicker = "福神赠牌"
	elif "RESEARCH" in source.to_upper(): kicker = "研究所产卡"
	elif "SHOP" in source.to_upper(): kicker = "卡牌商店 · 领取"
	var description := "本次抽到的牌已固定。%s" % ("手牌已满，请选择替换哪张旧牌，或放弃新牌。" if full else "确认领取后加入手牌，也可以放弃。")
	var remaining := int(grant.get("batch_remaining", 1))
	if remaining > 1: description += "\n本批还有%d张待逐张处理。" % remaining
	_present_service({"kicker":kicker,"title":"获得「%s」" % _card_name(card_id),"description":description,"items":items,"columns":1 if not full else 2,"confirm_label":"确认领取方式","cancel_label":"稍后处理","metrics":[{"text":"手牌 %d/%d" % [hand.size(),int(grant.get("hand_limit",6))]}]},
		func(choice): _confirm_card_grant(str(grant.get("grant_id", "")), str(choice)),
		func(): _defer_current_service("还有卡牌等待领取；返回此窗口继续处理，不会重新抽牌。"))

func _confirm_card_grant(grant_id: String, choice: String) -> void:
	if _card_grant_confirm_locked or match_state == null: return
	if not _hotseat_pending.is_empty(): return
	var pending: Dictionary = match_state.get_pending_card_grant()
	if str(pending.get("grant_id", "")) != grant_id: return
	_card_grant_confirm_locked = true
	var owner_match_id: int = match_state.get_instance_id()
	var before: Dictionary = match_state.snapshot()
	var success: bool = match_state.resolve_pending_card_grant("" if choice == "GRANT_KEEP" else choice, grant_id)
	_queue_action_feedback(before, success, "已放弃新牌" if choice == "FORGO" else "卡牌已领取", "卡牌尚未领取")
	await get_tree().process_frame
	_card_grant_confirm_locked = false
	if match_state != null and match_state.get_instance_id() == owner_match_id: _refresh()

func _reset_divine_notices(ignore_history: bool = false) -> void:
	_divine_notices.clear(); _divine_auto_ack_key = ""; _divine_last_event_id = 0
	_divine_entrance_key = ""
	_divine_entrance_steps.clear(); _divine_entrance_total = 0
	if _divine_entrance != null: _divine_entrance.stop()
	_control_last_event_id = 0
	_utility_last_event_id = 0
	_estate_last_event_id = 0
	_turn_income_last_event_id = 0
	_day_close_last_event_id = 0
	_supply_seen_result_ids.clear()
	_divine_match_id = match_state.get_instance_id() if match_state != null else 0
	if ignore_history and match_state != null:
		for event in match_state.get_divine_events_after(0): _divine_last_event_id = maxi(_divine_last_event_id, int(event.get("id", 0)))
		if match_state.has_method("get_control_events_after"):
			for event in match_state.get_control_events_after(0): _control_last_event_id = maxi(_control_last_event_id, int(event.get("id", 0)))
		if match_state.has_method("get_utility_events_after"):
			for event in match_state.get_utility_events_after(0): _utility_last_event_id = maxi(_utility_last_event_id,int(event.get("id",0)))
		if match_state.has_method("get_estate_events_after"):
			for event in match_state.get_estate_events_after(0): _estate_last_event_id = maxi(_estate_last_event_id, int(event.get("id",0)))
		if match_state.has_method("get_card_supply_results"):
			for result in match_state.get_card_supply_results(): _supply_seen_result_ids[str(result.id)] = true
		if match_state.has_method("get_turn_income_results"):
			for event in match_state.get_turn_income_results(): _turn_income_last_event_id = maxi(_turn_income_last_event_id,int(event.id))
		if match_state.has_method("get_day_close_results"):
			for event in match_state.get_day_close_results(): _day_close_last_event_id = maxi(_day_close_last_event_id,int(event.id))

func _collect_divine_notices(state: Dictionary) -> void:
	if _divine_match_id != match_state.get_instance_id(): _reset_divine_notices()
	var journal_notice_start: int = _divine_notices.size()
	var events: Array = match_state.get_divine_events_after(_divine_last_event_id)
	for event in events: _divine_last_event_id = maxi(_divine_last_event_id, int(event.get("id", 0)))
	var utility_events: Array = match_state.get_utility_events_after(_utility_last_event_id) if match_state.has_method("get_utility_events_after") else []
	for event in utility_events: _utility_last_event_id = maxi(_utility_last_event_id,int(event.get("id",0)))
	var estate_events: Array = match_state.get_estate_events_after(_estate_last_event_id) if match_state.has_method("get_estate_events_after") else []
	for event in estate_events:
		_estate_last_event_id = maxi(_estate_last_event_id, int(event.get("id",0)))
		for change in Array(event.get("property_changes", [])):
			if not str(change.get("plot_id", "")).is_empty(): change["property_name"] = _machine_worker_target_name(str(change.plot_id))
	var linked_ids: Array[int] = UtilityPresentation.linked_divine_ids(utility_events)
	linked_ids.append_array(EstatePresentation.linked_divine_ids(estate_events))
	_divine_notices.append_array(DivineNotice.collect(events.filter(func(e): return int(e.get("id",0)) not in linked_ids), Array(state.get("players", [])), _divine_match_id))
	_divine_notices.append_array(UtilityPresentation.collect(utility_events,Array(state.get("players", [])),_divine_match_id,events))
	_divine_notices.append_array(EstatePresentation.collect(estate_events,Array(state.get("players", [])),_divine_match_id,events))
	if match_state.has_method("get_control_events_after"):
		var control_events: Array = match_state.get_control_events_after(_control_last_event_id)
		for event in control_events: _control_last_event_id = maxi(_control_last_event_id, int(event.get("id", 0)))
		_divine_notices.append_array(ControlPresentation.collect(control_events, Array(state.get("players", [])), _divine_match_id))
	if match_state.has_method("get_day_close_results"):
		var day_events: Array = match_state.get_day_close_results(_day_close_last_event_id)
		for event in day_events: _day_close_last_event_id = maxi(_day_close_last_event_id,int(event.id))
		_divine_notices.append_array(DayCloseResult.collect(day_events,Array(state.get("players",[])),_divine_match_id))
	if match_state.has_method("get_turn_income_results"):
		var income_events: Array = match_state.get_turn_income_results(_turn_income_last_event_id)
		var property_names := {}
		for event in income_events:
			_turn_income_last_event_id = maxi(_turn_income_last_event_id,int(event.id))
			for source in Array(event.get("energy_sources",[]))+Array(event.get("research_sources",[])):
				property_names[str(source.property_id)] = _machine_worker_target_name(str(source.property_id))
		var income_notices: Array = TurnIncomeResult.collect(income_events,Array(state.get("players",[])),_divine_match_id,property_names)
		for notice in income_notices:
			for id in notice.get("supply_result_ids",[]):
				if not str(id).is_empty(): _supply_seen_result_ids[str(id)] = true
		_divine_notices.append_array(income_notices)
	if match_state.has_method("get_card_supply_results"):
		# The road result already explains this exact gift or shortfall. Keep
		# unrelated research/visitor results available for their own notices.
		for result_id in _pending_road_result.get("supply_result_ids",[]): _supply_seen_result_ids[str(result_id)] = true
		var results: Array = match_state.get_card_supply_results(_supply_seen_result_ids)
		for result in results: _supply_seen_result_ids[str(result.id)] = true
		_divine_notices.append_array(SupplyPresentation.collect(results,Array(state.get("players",[])),_divine_match_id))
	# Freeze the current public date on presentation dictionaries, not Match.
	for journal_index in range(journal_notice_start, _divine_notices.size()):
		_divine_notices[journal_index]["journal_day"] = int(state.get("day", 1))

func _present_divine_notice() -> void:
	var notice := _divine_notices[0]
	_journal_record_notice(notice)
	var kind := str(notice.get("kind", ""))
	_present_service({"kicker":str(notice.get("kicker", "来访干员")), "title":notice.title, "description":notice.description, "portrait":DivinePortraits.deity_portrait(str(notice.profile)),
		"metrics":notice.get("public_metrics", []),
		"items":[{"id":"DIVINE_NOTICE_ACK", "title":"继续", "summary":"此处只确认提示，不会再次执行效果"}],
		"completion_action_id":"DIVINE_NOTICE_ACK", "confirm_label":"知道了 · 继续", "cancel_label":""},
		func(_choice): _ack_divine_notice(), func(): pass)
	if _divine_entrance_key != str(notice.key):
		_divine_entrance_key = str(notice.key)
		_divine_entrance_steps.clear()
		for value in Array(notice.get("entrances", [])):
			_divine_entrance_steps.append(Dictionary(value))
		if _divine_entrance_steps.is_empty() and kind in ["FIRST_ATTACHED", "ATTACHED", "TRANSFERRED", "RETIRED"]:
			_divine_entrance_steps.append({"profile":str(notice.profile),"kind":kind,"reason":str(notice.get("reason", "")),"source":""})
		_divine_entrance_total = _divine_entrance_steps.size()
		_start_next_divine_entrance()
	if _divine_entrance.visible:
		# The short encounter owns the stage; the full committed receipt remains
		# mounted and becomes readable as soon as the entrance fades away.
		service_panel.modulate.a = 0.0
		_service_backdrop.color = Color.TRANSPARENT
	if bool(notice.ai) and _divine_auto_ack_key != str(notice.key):
		_divine_auto_ack_key = str(notice.key)
		_auto_ack_divine_notice(str(notice.key),maxf(2.8,float(_divine_entrance_total)*1.65+0.8))

func _start_next_divine_entrance() -> void:
	if _divine_entrance_steps.is_empty(): return
	MapFAudio.play_cue("deity")
	var stage: Dictionary = _divine_entrance_steps.pop_front()
	_divine_entrance.play(str(stage.get("profile", "")),str(stage.get("kind", "")),str(stage.get("reason", "")),str(stage.get("source", "")))

func _on_divine_entrance_finished() -> void:
	if not _divine_entrance_steps.is_empty():
		_start_next_divine_entrance()
		return
	if service_panel != null: service_panel.modulate.a = 1.0
	if _service_backdrop != null and service_panel != null and service_panel.visible:
		_service_backdrop.color = Color(0.18, 0.22, 0.21, 0.42)

func _auto_ack_divine_notice(key: String, wait_seconds := 2.8) -> void:
	await get_tree().create_timer(wait_seconds, false).timeout
	if not _divine_notices.is_empty() and str(_divine_notices[0].key) == key: _ack_divine_notice()

func _ack_divine_notice() -> void:
	if _divine_notices.is_empty(): return
	_divine_notices.pop_front(); _divine_auto_ack_key = ""
	_divine_entrance_steps.clear(); _divine_entrance_total = 0
	if _divine_entrance != null: _divine_entrance.stop()
	_refresh()

func _present_road_result() -> void:
	var result := _pending_road_result
	_present_service({"kicker":result.kicker, "title":result.title, "description":result.description,
		"metrics":result.get("public_metrics", []),
		"items":[{"id":"ROAD_RESULT_ACK", "title":"继续", "summary":"结果已生效，继续不会再次结算"}],
		"completion_action_id":"ROAD_RESULT_ACK", "auto_select_single":true, "confirm_label":"知道了 · 继续", "cancel_label":""},
		func(_choice): _ack_road_result(), func(): pass)
	if bool(result.get("ai", false)) and _road_auto_ack_key != str(result.key):
		_road_auto_ack_key = str(result.key)
		_auto_ack_road_result(str(result.key))

func _auto_ack_road_result(key: String) -> void:
	await get_tree().create_timer(2.4, false).timeout
	if not _pending_road_result.is_empty() and str(_pending_road_result.get("key", "")) == key:
		_ack_road_result()

func _ack_road_result() -> void:
	if _pending_road_result.is_empty(): return
	_pending_road_result.clear()
	_road_auto_ack_key = ""
	_refresh()

func _present_magic_replacement(pending: Dictionary, effect_id: String) -> void:
	var items: Array = []
	for old_card in Array(pending.get("hand", [])): items.append({"id":str(old_card), "title":"替换「%s」" % _card_name(str(old_card)), "summary":"领取事件新牌"})
	items.append({"id":"FORGO", "title":"放弃新牌", "summary":"保留当前手牌"})
	_present_service({"kicker":"道路效果 · 第 2 步", "title":"手牌已满，选择替换", "description":"选择弃牌或放弃新牌后，才会提交该事件。", "items":items, "columns":2, "confirm_label":"确认事件", "cancel_label":"返回效果", "feedback":_pending_feedback()}, func(discard_choice):
		var before: Dictionary = match_state.snapshot()
		_queue_action_feedback(before, match_state.resolve_pending_magic_event(effect_id, discard_choice), _magic_effect_label(pending, effect_id), "道路效果未结算", Color("b889ff"))
		_refresh(), func(): _present_magic_event(pending))

func _present_hotseat_handoff() -> void:
	var next := _hotseat_pending
	var key := str(next.key)
	if key != _hotseat_presented_key:
		_hotseat_presented_key = key
		_hotseat_presented_frame = Engine.get_process_frames()
	var name := str(next.player_name)
	var team := str(next.get("team_label",""))
	_present_service({"kicker":"同机轮流 · 接手", "title":"请交给%s" % name, "portrait":_portrait_head(name),
		"description":"轮到%s%s操作\n请将手柄或键盘交给这位玩家。\n确认接手后显示自己的手牌；待领取的卡牌也会在接手后显示。" % [name," · "+team if not team.is_empty() else ""],
		"items":[{"id":"HOTSEAT_READY","title":"我是%s，开始操作" % name,"summary":"由接手玩家按 A / Enter 或点击确认"}],
		"completion_action_id":"HOTSEAT_READY","confirm_label":"确认接手","cancel_label":""},
		func(choice):
			if choice == "HOTSEAT_READY": _accept_hotseat_handoff(key), func(): pass)

func _accept_hotseat_handoff(key: String) -> void:
	if match_state == null or _hotseat_pending.is_empty(): return
	if Engine.get_process_frames() <= _hotseat_presented_frame: return
	if not _hotseat_gate.accept(key,match_state.get_instance_id(),match_state.snapshot()): return
	_hotseat_pending.clear()
	_refresh()

func _present_turn_banner(state: Dictionary, player: Dictionary) -> void:
	if _turn_banner == null: return
	var phase: String = str(state.get("phase", ""))
	if phase not in ["TURN_START_CARD_WINDOW", "ROLL_DIE"]: return
	var day: int = int(state.get("day", 1))
	var seat: int = int(state.get("current_player_index", 0))
	var key: String = "%d:%d:%d" % [match_state.get_instance_id(), day, seat]
	if key == _turn_banner_key: return
	_turn_banner_key = key
	var name: String = str(player.get("player_id", "角色"))
	var instruction: String = "电脑正在行动" if match_state.is_current_player_ai() else "可先用牌，再掷骰前进"
	if not match_state.is_current_player_ai() and phase == "ROLL_DIE":
		instruction = "按 GO 掷骰，路口先选方向再确认"
	var tint: Color = UiTheme.ACCENT
	_turn_banner.present("轮到 %s" % name, instruction, tint)

func _hud_balance_text(value: int) -> String:
	# Presentation only: normal match values stay exact and static. Very large
	# balances use explicit units; the label tooltip always retains exact digits.
	var magnitude := absf(float(value))
	if magnitude < 1000000000.0: return UiTheme.amount(value)
	var unit := "亿亿" if magnitude >= 10000000000000000.0 else "万亿" if magnitude >= 1000000000000.0 else "亿"
	var divisor := 10000000000000000.0 if unit == "亿亿" else 1000000000000.0 if unit == "万亿" else 100000000.0
	return "%.2f%s" % [float(value) / divisor, unit]

func _refresh_hud(state: Dictionary) -> void:
	if hud_day == null or hud_turn == null or hud_players == null: return
	_clear_children(hud_players); _clear_children(hud_hand)
	_divine_hud.hide()
	if state.is_empty():
		hud_day.text = "准备开始"
		hud_turn.text = "武陵 · 四号谷地\n1 至 4 名真人"
		return
	var players: Array = Array(state.get("players", [])); var current_index := int(state.get("current_player_index", 0))
	hud_day.text = "第 %d 日  /  %s" % [int(state.get("day", 0)), _preset_name(str(state.get("preset", selected_preset)))]
	hud_turn.text = "%s · %s" % [str(Dictionary(players[current_index]).get("player_id", "")) if current_index < players.size() else "", _phase_name(str(state.get("phase", "")))]
	for index in range(players.size()):
		var player: Dictionary = Dictionary(players[index])
		var current: bool = index == current_index
		var chip := _panel("e8ecec", "88939a", 0)
		chip.name = "PlayerHud_%d" % index
		chip.custom_minimum_size = Vector2(0, 36)
		var chip_style := UiTheme.panel(Color("f2e998") if current else Color("e1e6e7"), Color("f5db28") if current else Color("879299"), 0, Layout.SMALL_GAP)
		chip_style.content_margin_left = Layout.SMALL_GAP; chip_style.content_margin_right = Layout.SMALL_GAP
		chip.add_theme_stylebox_override("panel", chip_style)
		hud_players.add_child(chip)
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", Layout.SMALL_GAP); chip.add_child(row)
		var seat_tag := ColorRect.new()
		seat_tag.name = "SeatColorTag"
		seat_tag.color = Color.from_string(str(player.get("seat_color", "")), PLAYER_SEAT_COLORS[index % PLAYER_SEAT_COLORS.size()])
		seat_tag.custom_minimum_size = Vector2(5, 0)
		seat_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(seat_tag)
		var seat_number := Label.new(); seat_number.text = "%d" % (index + 1); seat_number.custom_minimum_size = Vector2(14, 0); seat_number.add_theme_font_size_override("font_size", 24); seat_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; row.add_child(seat_number)
		var face := TextureRect.new(); face.texture = _portrait_head(str(player.get("player_id", ""))); face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; face.custom_minimum_size = Vector2(20, 0); row.add_child(face)
		var copy := Label.new()
		copy.name = "PlayerIdentity"
		copy.custom_minimum_size = Vector2(96, 30)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		copy.add_theme_font_size_override("font_size", 24)
		copy.text = str(player.get("player_id", ""))
		if str(state.get("match_mode", "FFA")) == "TEAM_2V2":
			copy.text += " · %s队" % _team_name(int(Array(state.get("team_ids", []))[index]))
			copy.tooltip_text = "队友免租；资金与地产各自持有。地块颜色仍对应个人。"
		if bool(player.get("bankrupt", false)): copy.text += " · 破产"
		copy.clip_text = true
		copy.tooltip_text += "\n%s · 现金 %s · 存款 %s" % [str(player.get("player_id", "")), UiTheme.amount(int(player.get("cash",0))), UiTheme.amount(int(player.get("deposit",0)))]
		row.add_child(copy)
		for field in ["cash", "deposit"]:
			var value := Label.new()
			value.name = "PlayerCash" if field == "cash" else "PlayerDeposit"
			value.text = _hud_balance_text(int(player.get(field, 0)))
			value.custom_minimum_size = Vector2(136, 30)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			value.add_theme_font_size_override("font_size", 24)
			value.tooltip_text = ("现金 " if field == "cash" else "存款 ") + UiTheme.amount(int(player.get(field, 0)))
			row.add_child(value)
		if match_state.has_method("get_player_control_status"):
			var control_text := ControlPresentation.status_text(match_state.get_player_control_status(index))
			if not control_text.is_empty(): copy.tooltip_text += "\n" + control_text
		var mental_text := ControlPresentation.mental_text(_player_mental_status(index))
		if not mental_text.is_empty():
			copy.tooltip_text += "\n" + mental_text + "；期间不能用牌或主动经营。收租、研究、必须支付的租金和满手裁决仍正常处理。"
		# Public visitor state remains visible on each player's identity tooltip;
		# the active player's complete state remains in DivineStatusHud below.
		var visitor_count := 0
		for entity in Dictionary(Dictionary(state.get("divine_state", {})).get("entities", {})).values():
			if bool(entity.get("retired", false)) or int(entity.get("attached_seat", -1)) != index: continue
			var profile := str(entity.get("profile_id", ""))
			var remaining := DivinePortraits.countdown(int(entity.get("remaining_move_gates", 0)))
			copy.tooltip_text += "\n%s · %s · %s" % [DivinePortraits.display_name(profile), DivinePortraits.role(profile), remaining]
			if visitor_count == 0:
				var visitor := TextureRect.new()
				visitor.name = "DivineHudPortrait"
				visitor.texture = DivinePortraits.deity_portrait(profile)
				visitor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				visitor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				visitor.custom_minimum_size = Vector2(24, 24)
				visitor.tooltip_text = "%s · %s\n%s" % [DivinePortraits.display_name(profile), DivinePortraits.role(profile), remaining]
				row.add_child(visitor)
			visitor_count += 1
	var active_status: Array[String] = []
	var active_control := ControlPresentation.status_text(match_state.get_player_control_status(current_index))
	if not active_control.is_empty(): active_status.append(active_control)
	var active_mental := ControlPresentation.mental_text(_player_mental_status(current_index))
	if not active_mental.is_empty(): active_status.append(active_mental)
	for entity in Dictionary(Dictionary(state.get("divine_state", {})).get("entities", {})).values():
		if bool(entity.get("retired", false)) or int(entity.get("attached_seat", -1)) != current_index: continue
		var profile := str(entity.get("profile_id", ""))
		active_status.append("%s · %s\n%s" % [DivinePortraits.display_name(profile), DivinePortraits.role(profile), DivinePortraits.countdown(int(entity.get("remaining_move_gates", 0)))])
	if not active_status.is_empty():
		_divine_hud_text.text = "当前同行与状态\n" + "\n".join(active_status)
		_divine_hud.show()
	var active_hand: Array = []
	var current_is_ai: bool = match_state != null and match_state.is_current_player_ai()
	if current_index < players.size() and not current_is_ai and _hotseat_pending.is_empty(): active_hand = Array(Dictionary(players[current_index]).get("hand", []))
	var available_count := 0
	for card in active_hand:
		if _can_use_hand_card(str(card)): available_count += 1
	if hud_hand_title != null:
		hud_hand_title.text = "手牌 · 电脑已隐藏" if current_is_ai else ("手牌 · 尚未持有卡牌" if active_hand.is_empty() else "手牌 %d/6 · %s" % [active_hand.size(), "当前可用 %d 张" % available_count if available_count > 0 else "当前无可用牌"])
		hud_hand_title.tooltip_text = "电脑玩家的手牌不会展示。" if current_is_ai else "可在卡牌商店、研究所或事件中获得手牌。"
		if not _hotseat_pending.is_empty():
			hud_hand_title.text = "手牌 · 等待接手"
			hud_hand_title.tooltip_text = "确认接手后才显示自己的手牌。"
	hud_hand.visible = not active_hand.is_empty()
	for slot in range(active_hand.size()):
		var card_id := str(active_hand[slot])
		var can_use := _can_use_hand_card(card_id)
		var card_slot := _compact_hand_card(card_id, can_use)
		card_slot.name = "CardSlot_%d" % slot
		if can_use: card_slot.pressed.connect(func(choice = card_id): _use_hand_card(choice))
		hud_hand.add_child(card_slot)
	_layout_hand_tray(active_hand.size())
	_queue_hud_occlusion_refresh()

func _can_use_hand_card(card_id: String) -> bool:
	if match_state == null or match_state.is_current_player_ai(): return false
	if not _hotseat_pending.is_empty(): return false
	for option in match_state.get_turn_start_card_options():
		if str(Dictionary(option).get("card_id", "")) == card_id: return true
	return false

func _player_mental_status(seat: int) -> Dictionary:
	return match_state.get_player_mental_status(seat) if match_state != null and match_state.has_method("get_player_mental_status") else {}

func _hand_card_wait_hint(card_id: String) -> String:
	if match_state == null: return "回合开始用"
	var mental := _player_mental_status(int(match_state.snapshot().get("current_player_index", 0)))
	if bool(mental.get("denies_active", false)): return "冬眠中不可用" if bool(mental.get("skip_movement", false)) else "梦游中不可用"
	if not match_state.get_pending_research_card_grant().is_empty() or not match_state.get_pending_card_action().is_empty(): return "先完成选择"
	if card_id == "FREE": return "缴租时使用"
	if str(match_state.snapshot().phase) != "TURN_START_CARD_WINDOW": return "回合开始用"
	var control: Dictionary = match_state.get_player_control_status(int(match_state.snapshot().get("current_player_index", 0)))
	if bool(control.get("stay_pending", false)) and card_id in ["REMOTE_DIE", "SUPER_DIE", "PORTAL"]: return "本次停留不可用"
	if int(control.get("turtle_remaining", 0)) > 0 and card_id == "REMOTE_DIE": return "缓行时不可用"
	if card_id in ["TURTLE", "REVERSE", "STAY", "HIBERNATE", "SLEEPWALK"]:
		var targets: Array = match_state.get_control_card_targets(card_id)
		if targets.filter(func(target): return bool(target.get("legal", false))).is_empty(): return "无有效目标"
	if card_id in ["INVITE_GOD", "DISMISS_GOD", "RECOVERY", "DIVINE_FAVOR"] and match_state.has_method("get_utility_card_targets"):
		var targets: Array = match_state.get_utility_card_targets(card_id)
		if targets.filter(func(target): return bool(target.get("legal", false))).is_empty(): return "无有效目标"
	if card_id in ["PURCHASE", "SWAP_HOUSE", "CONVERT_LARGE"] and match_state.has_method("get_estate_card_targets"):
		var targets: Array = match_state.get_estate_card_targets(card_id)
		if targets.filter(func(target): return bool(target.get("legal", false))).is_empty(): return "无有效目标"
	if card_id == "MACHINE_WORKER" and match_state.get_machine_worker_targets().is_empty(): return "无升级目标"
	return "等待时机"

func _present_results(state: Dictionary) -> void:
	var audio_match_id: int = match_state.get_instance_id() if match_state != null else 0
	if _result_audio_match_id != audio_match_id:
		_result_audio_match_id = audio_match_id
		MapFAudio.play_cue("settlement")
	_clear_guide_sheet()
	FinalSettlement.decorate(_result_decor)
	_result_decor.show()
	(setup_overlay as ColorRect).color = UiTheme.BACKGROUND
	setup_title.add_theme_color_override("font_color", Color("edf1ef"))
	setup_message.add_theme_color_override("font_color", Color("b8c5cb"))
	if title_overlay != null: title_overlay.hide()
	setup_choices.show(); setup_config_host.hide(); _setup_selection_host.hide()
	UiTheme.place(setup_message, Rect2(Layout.PAGE_MARGIN, 112, Layout.PAGE_WIDTH, 120))
	UiTheme.place(setup_choices, Rect2(Layout.PAGE_MARGIN, 248, Layout.PAGE_WIDTH, 624))
	game_hud.hide(); setup_overlay.show(); _move_actions_to(setup_actions_host); _clear_children(actions); _clear_children(setup_choices); _clear_children(setup_config_host); _clear_children(setup_help_actions)
	var summary: Dictionary = Dictionary(state.get("result_summary", {}))
	var all_bankrupt: bool = bool(summary.get("all_bankrupt", false))
	setup_title.text = FinalSettlement.winner_heading(state)
	setup_message.text = FinalSettlement.summary_line(state, _result_reason_name(str(summary.get("reason", ""))))
	setup_choices.columns = 1
	setup_choices.add_child(FinalSettlement.build(state, Callable(self, "_portrait_full"), _preset_name(str(state.get("preset", selected_preset)))))
	status.text = "本局结果：无人获胜（全员破产）。" if all_bankrupt else "本局结果：已完成结算。"
	var back := _button("返回开局设置", _show_setup)
	back.name = "ReturnToSetupButton"
	back.reparent(setup_help_actions)
	back.custom_minimum_size = Vector2(320, 80)
	(back as ProtocolButton).set_emphasis(false, false, 24)
	var restart := _button("再来一局", _restart_finished_match)
	restart.name = "RestartFinishedMatchButton"
	restart.tooltip_text = "沿用角色、颜色、人数、配队与局长设置，开始全新的第1日。"
	restart.custom_minimum_size = Vector2(520, 80)
	(restart as ProtocolButton).set_emphasis(true, false, 30)
	restart.grab_focus()

func _restart_finished_match() -> void:
	if match_state == null or str(match_state.snapshot().get("phase", "")) != "MATCH_FINISHED": return
	_show_setup()
	# The existing replay action explicitly accepts the just-finished roster.
	for seat_index in range(selected_human_count):
		_setup_confirmed_ids[seat_index] = selected_player_ids[seat_index]
	_setup_editor_open = false
	_setup_preview_character = ""
	_start()

func _result_player(players: Array, entry: Dictionary) -> Dictionary:
	var player_index := int(entry.get("player_index", -1))
	return Dictionary(players[player_index]) if player_index >= 0 and player_index < players.size() else {}

func _result_hero_card(entry: Dictionary, player: Dictionary) -> Panel:
	var card := Panel.new(); card.name = "WinnerHeroCard"; card.custom_minimum_size = Vector2(576, 624); _decorate_panel(card, UiTheme.PANEL, UiTheme.ACCENT, 0)
	var portrait := TextureRect.new(); portrait.name = "CharacterPortrait"; portrait.texture = _portrait_full(str(entry.get("player_id", ""))); portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; portrait.set_anchors_preset(Control.PRESET_TOP_WIDE); portrait.offset_left = 18; portrait.offset_top = 12; portrait.offset_right = -18; portrait.offset_bottom = 352; card.add_child(portrait)
	var crown := Label.new(); crown.name = "WinnerLabel"; crown.text = "★ 本局胜者"; crown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; crown.set_anchors_preset(Control.PRESET_TOP_WIDE); crown.offset_top = 368; crown.offset_bottom = 412; crown.add_theme_font_size_override("font_size", 30); crown.add_theme_color_override("font_color", UiTheme.INK); card.add_child(crown)
	var name := Label.new(); name.name = "WinnerName"; name.text = str(entry.get("player_id", "")); name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; name.set_anchors_preset(Control.PRESET_TOP_WIDE); name.offset_top = 420; name.offset_bottom = 468; name.add_theme_font_size_override("font_size", 33); card.add_child(name)
	var total := Label.new(); total.name = "WinnerTotal"; total.text = "总资产 %d" % int(entry.get("score", 0)); total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; total.set_anchors_preset(Control.PRESET_TOP_WIDE); total.offset_top = 480; total.offset_bottom = 526; total.add_theme_font_size_override("font_size", 28); total.add_theme_color_override("font_color", UiTheme.INK); card.add_child(total)
	var money := Label.new(); money.name = "WinnerMoney"; money.text = "现金 %d · 存款 %d" % [int(player.get("cash", 0)), int(player.get("deposit", 0))]; money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; money.set_anchors_preset(Control.PRESET_TOP_WIDE); money.offset_top = 540; money.offset_bottom = 584; money.add_theme_font_size_override("font_size", 22); card.add_child(money)
	return card

func _result_standing_row(entry: Dictionary, player: Dictionary) -> Panel:
	var row := Panel.new(); row.name = "ResultStandingRow_%d" % int(entry.get("player_index", -1)); row.custom_minimum_size = Vector2(0, 176); _decorate_panel(row, UiTheme.PANEL, UiTheme.EDGE, 0)
	var content := HBoxContainer.new(); content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); content.offset_left = 10; content.offset_top = 8; content.offset_right = -10; content.offset_bottom = -8; content.add_theme_constant_override("separation", Layout.GAP); row.add_child(content)
	var rank := Label.new(); rank.name = "Rank"; rank.text = "第 %d 名" % int(entry.get("rank", 0)); rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; rank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; rank.custom_minimum_size = Vector2(68, 0); rank.add_theme_font_size_override("font_size", 26); content.add_child(rank)
	var portrait := TextureRect.new(); portrait.name = "CharacterPortrait"; portrait.texture = _portrait_full(str(entry.get("player_id", ""))); portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; portrait.custom_minimum_size = Vector2(70, 0); content.add_child(portrait)
	var identity := VBoxContainer.new(); identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL; identity.alignment = BoxContainer.ALIGNMENT_CENTER; content.add_child(identity)
	var name := Label.new(); name.name = "StandingName"; name.text = str(entry.get("player_id", "")); name.add_theme_font_size_override("font_size", 27); identity.add_child(name)
	var status_label := Label.new(); status_label.name = "StandingBankruptcy"; status_label.text = "已破产" if bool(entry.get("bankrupt", false)) else "未破产"; status_label.add_theme_font_size_override("font_size", 22); status_label.add_theme_color_override("font_color", Color("a84336") if bool(entry.get("bankrupt", false)) else Color("326c50")); identity.add_child(status_label)
	var money := VBoxContainer.new(); money.custom_minimum_size = Vector2(360, 0); money.alignment = BoxContainer.ALIGNMENT_CENTER; content.add_child(money)
	var total := Label.new(); total.name = "StandingTotal"; total.text = "总资产 %d" % int(entry.get("score", 0)); total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; total.add_theme_font_size_override("font_size", 24); money.add_child(total)
	var cash := Label.new(); cash.name = "StandingMoney"; cash.text = "现金 %d · 存款 %d" % [int(player.get("cash", 0)), int(player.get("deposit", 0))]; cash.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; cash.add_theme_font_size_override("font_size", 22); money.add_child(cash)
	return row

func _result_equal_card(entry: Dictionary, player: Dictionary, is_winner: bool, tied_winner: bool) -> Panel:
	var row := Panel.new(); row.name = "ResultRankCard_%d" % int(entry.get("player_index", -1)); row.custom_minimum_size = Vector2(432, 624); _decorate_panel(row, UiTheme.PANEL, UiTheme.ACCENT if is_winner else UiTheme.EDGE, 0)
	var portrait := TextureRect.new(); portrait.name = "CharacterPortrait"; portrait.texture = _portrait_full(str(entry.get("player_id", ""))); portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; portrait.set_anchors_preset(Control.PRESET_TOP_WIDE); portrait.offset_left = 10; portrait.offset_top = 10; portrait.offset_right = -10; portrait.offset_bottom = 326; row.add_child(portrait)
	var rank := Label.new(); rank.name = "Rank"; rank.text = "★ 并列胜者 · 第 1 名" if is_winner and tied_winner else "第 %d 名" % int(entry.get("rank", 0)); rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; rank.set_anchors_preset(Control.PRESET_TOP_WIDE); rank.offset_left = 8; rank.offset_top = 344; rank.offset_right = -8; rank.offset_bottom = 392; rank.add_theme_font_size_override("font_size", 28)
	if is_winner: rank.add_theme_color_override("font_color", UiTheme.INK)
	row.add_child(rank)
	if selected_match_mode == "TEAM_2V2":
		var seat := int(entry.get("player_index", 0))
		rank.text = "%s队 · %s" % [_team_name(selected_team_ids[seat]), "获胜成员" if is_winner else "本局结束"]
	var detail := Label.new(); detail.name = "ResultDetails"; detail.text = "%s\n总资产 %d\n现金 %d · 存款 %d%s" % [str(entry.get("player_id", "")), int(entry.get("score", 0)), int(player.get("cash", 0)), int(player.get("deposit", 0)), " · 已破产" if bool(entry.get("bankrupt", false)) else ""]; detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; detail.set_anchors_preset(Control.PRESET_TOP_WIDE); detail.offset_left = 8; detail.offset_top = 416; detail.offset_right = -8; detail.offset_bottom = -8; detail.add_theme_font_size_override("font_size", 24); row.add_child(detail)
	return row

func _button(label: String, call: Callable, tooltip := "") -> Button:
	var button := ProtocolButton.new()
	var primary: bool = label in ["进入掷骰", "结束回合", "开始对局", "再来一局"] or label.begins_with("确认前往")
	var symbol: String = "arrow" if primary else "return" if label.begins_with("返回") else ""
	button.configure(label, symbol, "", primary, false, 24)
	button.tooltip_text = tooltip
	button.custom_minimum_size = Vector2(176, 56)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if label in ["进入掷骰", "结束回合"]:
		button.custom_minimum_size = Vector2(248, 80)
		button.set_emphasis(true, false, 27)
	elif label == "保存":
		button.custom_minimum_size = Vector2(128, 88)
	elif label == "读取存档":
		button.custom_minimum_size = Vector2(176, 64)
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.pressed.connect(call)
	actions.add_child(button)
	return button

func _setup_seat_card(seat_index: int) -> Panel:
	var player_id := selected_player_ids[seat_index]
	var seat_color := Color.from_string(selected_player_colors[seat_index], PLAYER_SEAT_COLORS[seat_index % PLAYER_SEAT_COLORS.size()])
	var human := seat_index < selected_human_count
	var confirmed := _setup_seat_is_confirmed(seat_index)
	var card := Panel.new()
	card.name = "CharacterSeatCard_%d" % seat_index
	card.custom_minimum_size = Vector2(444, 144)
	card.add_theme_stylebox_override("panel", UiTheme.panel(Color("cdd6da"), UiTheme.EDGE, 0, 0))
	var pick := ProtocolButton.new()
	pick.name = "SeatSelect_%d" % seat_index
	pick.configure("", "", "", false, human and seat_index == _setup_active_seat, 20)
	pick.disabled = not human
	pick.tooltip_text = "点击修改 P%d 的角色；确认之前保留当前选择。" % (seat_index + 1) if human else "电脑从真人未确认占用的角色中自动补齐。"
	pick.pressed.connect(func(index = seat_index): _begin_setup_seat_selection(index))
	card.add_child(pick)
	UiTheme.place(pick, Rect2(0, 0, 444, 90))
	_protocol_rule(pick, Rect2(2, 2, 440, 4), seat_color)
	var portrait := TextureRect.new()
	portrait.name = "CharacterPortrait"
	portrait.texture = _portrait_head(player_id)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick.add_child(portrait)
	UiTheme.place(portrait, Rect2(18, 15, 56, 60))
	var role := "P%d  /  %s" % [seat_index + 1, "真人" if human else "电脑"]
	if selected_match_mode == "TEAM_2V2": role += " · %s队" % _team_name(selected_team_ids[seat_index])
	var seat_label := _protocol_label(pick, role, Rect2(90, 13, 220, 24), 18, UiTheme.MUTED)
	seat_label.name = "SeatRole"
	var character_name := _protocol_label(pick, player_id, Rect2(90, 40, 220, 34), 27, UiTheme.INK)
	character_name.name = "CharacterName"
	var ready_color := Color("235942") if confirmed else Color("775817") if human else UiTheme.MUTED
	var ready_icon := TextureRect.new()
	ready_icon.name = "SeatReadyIcon"
	ready_icon.texture = UiTheme.CONTROL_GLYPHS["check" if confirmed else "unchecked" if human else "grip"]
	ready_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ready_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ready_icon.modulate = ready_color
	ready_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick.add_child(ready_icon)
	UiTheme.place(ready_icon, Rect2(302, 21, 22, 26))
	var ready_label := _protocol_label(pick, "已确认" if confirmed else "待确认" if human else "自动补足", Rect2(330, 21, 96, 26), 20, ready_color)
	ready_label.name = "SeatReadyState"
	_protocol_label(pick, "点击修改" if confirmed else "点击选角" if human else "无需操作", Rect2(322, 51, 104, 22), 16, UiTheme.MUTED)
	var color_picker := OptionButton.new()
	color_picker.name = "SeatColorPicker_%d" % seat_index
	color_picker.tooltip_text = "只调整本席的归属颜色；已占颜色与对应席位互换，不改变角色确认。"
	color_picker.add_theme_font_size_override("font_size", 19)
	for color_index in range(PLAYER_SEAT_COLOR_NAMES.size()):
		var swatch := Image.create(20, 20, false, Image.FORMAT_RGBA8)
		swatch.fill(PLAYER_SEAT_COLORS[color_index])
		color_picker.add_icon_item(ImageTexture.create_from_image(swatch), "颜色  /  " + PLAYER_SEAT_COLOR_NAMES[color_index])
	var current_color := seat_color.to_html(false)
	for color_index in range(PLAYER_SEAT_COLORS.size()):
		if PLAYER_SEAT_COLORS[color_index].to_html(false) == current_color: color_picker.select(color_index)
	color_picker.item_selected.connect(func(choice_index, index = seat_index): _select_seat_color(index, choice_index))
	card.add_child(color_picker)
	UiTheme.place(color_picker, Rect2(12, 98, 420, 38))
	return card

func _build_setup_character_selection() -> void:
	var instruction := "P%d 选角  /  点击人物预览，再在右侧确认" % (_setup_active_seat + 1) if _setup_editor_open else "角色档案  /  点击上方真人席位或下方人物，可重新选择"
	_protocol_label(_setup_selection_host, instruction, Rect2(0, 0, 1264, 30), 23, Color("e6edf0"))
	var roster := GridContainer.new()
	roster.name = "SetupCharacterRoster"
	roster.columns = 4
	roster.add_theme_constant_override("h_separation", Layout.GAP)
	roster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setup_selection_host.add_child(roster)
	UiTheme.place(roster, Rect2(0, 48, 1264, 336))
	for index in range(CHARACTER_ROSTER.size()):
		var character_id := CHARACTER_ROSTER[index]
		var owner := selected_player_ids.find(character_id)
		var locked := owner != _setup_active_seat and _setup_seat_is_confirmed(owner)
		var selected := _setup_editor_open and _setup_preview_character == character_id
		var tile := ProtocolButton.new()
		tile.name = "SetupCharacterPreview_%d" % index
		tile.configure("", "", "", false, selected, 22)
		tile.custom_minimum_size = Vector2(304, 336)
		tile.tooltip_text = "%s\n%s\n%s" % [character_id, str(CHARACTER_TALENT_TEXT.get(character_id, "")), _setup_character_block_reason(_setup_active_seat, character_id) if locked else "点击只预览；在右侧确认后入席。"]
		tile.pressed.connect(func(choice = character_id): _select_seat_character(_setup_active_seat, choice))
		roster.add_child(tile)
		var owner_confirmed := _setup_seat_is_confirmed(owner)
		var owner_human := owner >= 0 and owner < selected_human_count
		var badge := "P%d · 真人已确认" % (owner + 1) if owner_confirmed else "P%d · 自动补足" % (owner + 1) if not owner_human else "P%d · 尚待确认" % (owner + 1)
		var badge_color := Color("235942") if owner_confirmed else Color("775817") if owner_human else UiTheme.MUTED
		var badge_icon := TextureRect.new()
		badge_icon.name = "CharacterOccupationIcon"
		badge_icon.texture = UiTheme.CONTROL_GLYPHS["check" if owner_confirmed else "unchecked" if owner_human else "grip"]
		badge_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge_icon.modulate = badge_color
		badge_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(badge_icon)
		UiTheme.place(badge_icon, Rect2(18, 12, 20, 24))
		_protocol_label(tile, badge, Rect2(46, 12, 240, 24), 18, badge_color)
		var portrait := TextureRect.new()
		portrait.name = "CharacterPortrait"
		portrait.texture = _portrait_full(character_id)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(portrait)
		UiTheme.place(portrait, Rect2(16, 43, 272, 199))
		var name_label := _protocol_label(tile, character_id, Rect2(18, 251, 268, 36), 28, UiTheme.INK)
		name_label.name = "CharacterName"
		_protocol_rule(tile, Rect2(18, 291, 268, 1), Color("94a3ab"))
		_protocol_label(tile, "正在预览" if selected else "已被确认 · 可查看" if locked else "点击预览", Rect2(18, 301, 268, 25), 19, UiTheme.INK if selected else UiTheme.MUTED)
	var detail := Panel.new()
	detail.name = "SetupCharacterDetail"
	detail.add_theme_stylebox_override("panel", UiTheme.panel(Color("e2e8ea"), UiTheme.EDGE, 0, 0))
	_setup_selection_host.add_child(detail)
	UiTheme.place(detail, Rect2(1280, 0, 544, 384))
	var character_id := _setup_preview_character if _setup_editor_open else selected_player_ids[_setup_active_seat]
	_protocol_rule(detail, Rect2(0, 0, 544, 4), UiTheme.ACCENT)
	_protocol_label(detail, "P%d  /  %s" % [_setup_active_seat + 1, "角色预览" if _setup_editor_open else "已选角色"], Rect2(Layout.PANEL_PADDING, 16, 496, 25), 18, UiTheme.MUTED)
	_protocol_label(detail, character_id, Rect2(Layout.PANEL_PADDING, 48, 496, 40), 34, UiTheme.INK)
	var information_scroll := ScrollContainer.new()
	information_scroll.name = "SetupCharacterDetailsScroll"
	information_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(information_scroll)
	UiTheme.place(information_scroll, Rect2(Layout.PANEL_PADDING, 104, 496, 152))
	var detail_copy := VBoxContainer.new()
	detail_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_copy.add_theme_constant_override("separation", Layout.GAP)
	information_scroll.add_child(detail_copy)
	var talent := _protocol_label(detail_copy, str(CHARACTER_TALENT_TEXT.get(character_id, "")), Rect2(0, 0, 496, 0), 24, UiTheme.INK)
	talent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talent.name = "SetupPreviewTalent"
	talent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var reason := _setup_character_block_reason(_setup_active_seat, character_id)
	var occupation := ""
	var owner := selected_player_ids.find(character_id)
	if not _setup_editor_open:
		occupation = "该席位已确认，可开始对局或点击修改。" if _setup_seat_is_confirmed(_setup_active_seat) else "该席位尚未确认，请点击修改并确认角色。"
	elif not reason.is_empty():
		occupation = reason
	elif owner == _setup_active_seat:
		occupation = "确认后由 P%d 使用此角色；其他席位保持原分配。" % (_setup_active_seat + 1)
	else:
		occupation = "确认后 %s 加入 P%d；%s 将补到 P%d（%s）。" % [character_id, _setup_active_seat + 1, selected_player_ids[_setup_active_seat], owner + 1, "电脑" if owner >= selected_human_count else "尚未确认的真人"]
	var ownership := _protocol_label(detail_copy, occupation, Rect2(0, 0, 496, 0), 21, UiTheme.MUTED)
	ownership.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ownership.name = "SetupCharacterAvailability"
	ownership.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var confirm := ProtocolButton.new()
	confirm.name = "ConfirmSeatCharacterButton"
	confirm.configure("确认 P%d 使用 %s" % [_setup_active_seat + 1, character_id] if _setup_editor_open else "修改 P%d 角色" % (_setup_active_seat + 1), "arrow", "", true, false, 23)
	confirm.disabled = _setup_editor_open and not reason.is_empty()
	confirm.tooltip_text = reason if confirm.disabled else occupation
	confirm.pressed.connect(func():
		if _setup_editor_open: _confirm_setup_character_preview()
		else: _begin_setup_seat_selection(_setup_active_seat)
	)
	detail.add_child(confirm)
	UiTheme.place(confirm, Rect2(Layout.PANEL_PADDING, 272, 496, Layout.COMPACT_HEIGHT))
	var cancel := ProtocolButton.new()
	cancel.name = "CancelSeatCharacterPreviewButton"
	cancel.configure("取消预览 · 保留原选择", "return", "", false, false, 20)
	cancel.disabled = not _setup_editor_open
	cancel.tooltip_text = "Esc / 手柄 B：返回席位，不修改已经确认的选择。"
	cancel.pressed.connect(_cancel_setup_character_preview)
	detail.add_child(cancel)
	UiTheme.place(cancel, Rect2(Layout.PANEL_PADDING, 328, 496, 40))

func _build_setup_config() -> void:
	var settings := _panel("e8ecec", "88939a", 0)
	settings.name = "SetupRuleControls"
	settings.custom_minimum_size = Vector2(0, 190)
	setup_config_host.add_child(settings)
	var rows := HBoxContainer.new()
	rows.add_theme_constant_override("separation", Layout.GAP)
	settings.add_child(rows)
	var preset_group := VBoxContainer.new()
	preset_group.name = "MatchLengthOptions"
	preset_group.custom_minimum_size = Vector2(528, 0)
	preset_group.add_theme_constant_override("separation", Layout.SMALL_GAP)
	rows.add_child(preset_group)
	var preset_label := Label.new(); preset_label.text = "01  /  对局时长"; preset_label.add_theme_font_size_override("font_size", 21); preset_label.add_theme_color_override("font_color", UiTheme.MUTED); preset_group.add_child(preset_label)
	var preset_buttons := HBoxContainer.new(); preset_buttons.add_theme_constant_override("separation", Layout.SMALL_GAP); preset_group.add_child(preset_buttons)
	for preset in ["QUICK", "STANDARD", "LONG"]:
		var day_limit: int = int({"QUICK":15, "STANDARD":30, "LONG":50}.get(preset, 0))
		var option := _setup_choice_button(preset_buttons, "%s · %d日" % [_preset_name(preset), day_limit], "Preset_%s" % preset, selected_preset == preset, func(choice = preset): selected_preset = choice; _show_setup())
		option.custom_minimum_size = Vector2(170, 54)
	var length_hint := Label.new(); length_hint.text = "到达日限后，按总资产结算。"; length_hint.add_theme_font_size_override("font_size", 18); length_hint.add_theme_color_override("font_color", UiTheme.MUTED); preset_group.add_child(length_hint)
	var human_group := VBoxContainer.new()
	human_group.name = "HumanCountOptions"
	human_group.custom_minimum_size = Vector2(360, 0)
	human_group.add_theme_constant_override("separation", Layout.SMALL_GAP)
	rows.add_child(human_group)
	var human_label := Label.new(); human_label.text = "02  /  真人人数"; human_label.add_theme_font_size_override("font_size", 21); human_label.add_theme_color_override("font_color", UiTheme.MUTED); human_group.add_child(human_label)
	var human_buttons := HBoxContainer.new(); human_buttons.add_theme_constant_override("separation", Layout.SMALL_GAP); human_group.add_child(human_buttons)
	for human_count in range(1, 5):
		var option := _setup_choice_button(human_buttons, "%d 人" % human_count, "Humans_%d" % human_count, selected_human_count == human_count, func(count = human_count): _select_setup_human_count(count))
		option.custom_minimum_size = Vector2(84, 54)
	var human_hint := Label.new(); human_hint.text = "前 N 席真人，其余电脑补齐。"; human_hint.add_theme_font_size_override("font_size", 18); human_hint.add_theme_color_override("font_color", UiTheme.MUTED); human_group.add_child(human_hint)
	var mode_group := VBoxContainer.new()
	mode_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_group.add_theme_constant_override("separation", Layout.SMALL_GAP)
	rows.add_child(mode_group)
	var mode_label := Label.new(); mode_label.text = "03  /  对战与队伍"; mode_label.add_theme_font_size_override("font_size", 21); mode_label.add_theme_color_override("font_color", UiTheme.MUTED); mode_group.add_child(mode_label)
	var mode_row := HBoxContainer.new(); mode_row.name = "TeamModeOptions"; mode_row.add_theme_constant_override("separation", Layout.SMALL_GAP); mode_group.add_child(mode_row)
	_setup_choice_button(mode_row, "个人对战", "Mode_FFA", selected_match_mode == "FFA", func(): _select_setup_match_mode("FFA")).custom_minimum_size = Vector2(240, 54)
	_setup_choice_button(mode_row, "双队对抗 2v2", "Mode_TEAM_2V2", selected_match_mode == "TEAM_2V2", func(): _select_setup_match_mode("TEAM_2V2")).custom_minimum_size = Vector2(280, 54)
	if selected_match_mode == "TEAM_2V2":
		var teams := OptionButton.new()
		teams.name = "TeamAssignment"
		teams.custom_minimum_size = Vector2(520, 44)
		teams.add_theme_font_size_override("font_size", 20)
		teams.add_item("1、3号一队 / 2、4号一队")
		teams.add_item("1、2号一队 / 3、4号一队")
		teams.add_item("1、4号一队 / 2、3号一队")
		var arrangements := [[0,1,0,1], [0,0,1,1], [0,1,1,0]]
		teams.select(max(0, arrangements.find(selected_team_ids)))
		teams.item_selected.connect(func(index: int): _select_setup_team_arrangement(arrangements[index]))
		teams.tooltip_text = "队友免租 · 钱包独立 · 全队破产才出局"
		mode_group.add_child(teams)
	else:
		var hint := Label.new(); hint.text = "每位玩家独立经营，比较最终总资产。"; hint.add_theme_font_size_override("font_size", 18); hint.add_theme_color_override("font_color", UiTheme.MUTED); mode_group.add_child(hint)

func _team_name(team_id: int) -> String:
	return "A" if team_id == 0 else "B"

func _setup_choice_button(host: Container, label: String, node_name: String, selected: bool, call: Callable) -> Button:
	var button := ProtocolButton.new()
	button.name = node_name
	button.configure(label, "", "", false, selected, 22)
	button.custom_minimum_size = Vector2(156, 54)
	button.set_meta("selected", selected)
	button.pressed.connect(call)
	host.add_child(button)
	return button

func _setup_secondary_button(label: String, call: Callable) -> Button:
	var button := ProtocolButton.new()
	button.name = "%sButton" % label
	var symbol: String = str({"教学":"manual", "玩法与卡牌":"manual", "画面与声音":"settings", "返回标题":"return"}.get(label, ""))
	button.configure(label, symbol, "", false, false, 22)
	button.custom_minimum_size = Vector2(248, 64)
	button.pressed.connect(call)
	setup_help_actions.add_child(button)
	return button

func _style_flow_button(button: Button, fill: Color, border: Color, font_size: int) -> void:
	var primary := fill.r > 0.7 and fill.g > 0.3 and fill.b < 0.4
	var selected := border.r > 0.8 and border.g > 0.65 and border.b < 0.6
	var label_size := maxi(22, roundi(float(font_size) * 1.4))
	if button is ProtocolButton:
		(button as ProtocolButton).set_emphasis(primary, selected, label_size)
	else:
		UiTheme.button(button, primary, selected, label_size)

func _go_button(forced_die: int) -> void:
	var go := ProtocolButton.new()
	go.name = "GoRollButton"
	go.detail_font_size = 18
	go.configure("GO", "die", "掷 %d · 前进" % forced_die if forced_die > 0 else "掷骰前进", true, false, 40)
	var device_hint := "手柄 A 可在此时 GO。" if _last_input_device == "GAMEPAD" else "键盘 G 可在此时 GO。"
	go.tooltip_text = ("按下后使用固定结果 %d 并前进。" % forced_die if forced_die > 0 else "按下后关闭回合开始窗口、掷骰并前进。") + device_hint
	var mental := _player_mental_status(int(match_state.snapshot().get("current_player_index", 0))) if match_state != null else {}
	if bool(mental.get("skip_movement", false)):
		go.configure("冬眠", "die", "跳过行走", true, false, 38)
		go.tooltip_text = "本次不会掷骰、移动或再次触发脚下地块。冬眠按一次正常行动计时。" + device_hint
	elif bool(mental.get("auto_route", false)):
		go.configure("梦游", "die", "掷骰前进", true, false, 38)
		go.tooltip_text = "照常掷骰，路口由系统选择合法路线；不能主动经营，必须支付的租金照常。" + device_hint
	go.custom_minimum_size = Vector2(256, 96)
	go.pressed.connect(_go_pressed)
	actions.add_child(go)

func _process(delta: float) -> void:
	if game_hud == null or not game_hud.visible: return
	_hud_occlusion_elapsed += delta
	if _hud_occlusion_elapsed >= 0.15:
		_hud_occlusion_elapsed = 0.0
		_refresh_hud_occlusion_rects()

func _queue_hud_occlusion_refresh() -> void:
	call_deferred("_refresh_hud_occlusion_rects")

func _refresh_hud_occlusion_rects() -> void:
	if preview_panel == null or not preview_panel.has_method("set_hud_occlusion_rects"): return
	if game_hud == null or not game_hud.visible:
		if not _hud_occlusion_cache.is_empty():
			_hud_occlusion_cache = []
			preview_panel.set_hud_occlusion_rects(_hud_occlusion_cache)
		return
	var rects: Array[Rect2] = []
	for node_name in ["TopHud/MatchInfoHud", "TopHud/PlayerStatusHud", "DivineStatusHud", "CardHandHud", "ContextOverlay", "ActionHud", "MatchJournalHud"]:
		var control := game_hud.get_node_or_null(node_name) as Control
		if control != null and control.visible and control.size.x > 0.0 and control.size.y > 0.0: rects.append(control.get_global_rect())
	for overlay in [service_panel, action_toast]:
		if overlay is Control and (overlay as Control).visible and (overlay as Control).size.x > 0.0 and (overlay as Control).size.y > 0.0: rects.append((overlay as Control).get_global_rect())
	if rects == _hud_occlusion_cache: return
	_hud_occlusion_cache = rects
	preview_panel.set_hud_occlusion_rects(rects)

func _journal_record_result(result: Dictionary, public_state: Dictionary) -> void:
	if match_journal == null or result.is_empty(): return
	var title: String = str(result.get("title", "结果已公开"))
	var text: String = title
	var kind: String = str(result.get("kind", ""))
	var receipt: Dictionary = Dictionary(result.get("receipt", {}))
	var effect: Dictionary = Dictionary(receipt.get("effect", {}))
	# Road gifts contain recipient-only identities/discards in descriptions.
	# Only their already generic title enters shared history.
	var public_detail: bool = kind in ["BASIC_CARD_RESULT", "STANDARD_PROPERTY_RESULT", "LARGE_PROPERTY_RESULT", "BANK_RESULT", "RENT_RESULT"] or str(effect.get("kind", "")) == "CASH"
	if public_detail:
		var lines: PackedStringArray = str(result.get("description", "")).split("\n", false)
		var limit: int = mini(4, lines.size())
		for line_index in range(limit):
			text += " · " + str(lines[line_index]).strip_edges()
	var names: String = _journal_public_names(str(result.get("description", "")))
	if names.is_empty(): names = _journal_actor_name(public_state)
	var key: String = str(result.get("key", "")) + ":" + title
	match_journal.append_entry(int(public_state.get("day", 1)), names, text, key)

func _journal_record_notice(notice: Dictionary) -> void:
	if match_journal == null: return
	# Basic played-card notices were recorded from their frozen transaction.
	if str(notice.get("kind", "")) == "BASIC_CARD_RESULT": return
	var title: String = str(notice.get("title", "结果已公开"))
	var description: String = str(notice.get("description", ""))
	var names: String = _journal_public_names(description + "\n" + title)
	var day: int = int(notice.get("journal_day", 1))
	# Day-close titles and owner-turn descriptions carry their own public day.
	var dated_line: String = title if title.begins_with("第") else description.get_slice("\n", 0)
	if dated_line.begins_with("第") and dated_line.contains("日"):
		var declared_day: int = dated_line.trim_prefix("第").get_slice("日", 0).strip_edges().to_int()
		if declared_day > 0: day = declared_day
	var key: String = str(notice.get("key", "")) + ":" + title
	# Other notice descriptions can combine multiple reward sources. Keep
	# the committed public title and involved public names, never inventories.
	match_journal.append_entry(day, names, title, key)

func _journal_actor_name(public_state: Dictionary) -> String:
	var players: Array = Array(public_state.get("players", []))
	var seat: int = int(public_state.get("current_player_index", -1))
	if seat < 0 or seat >= players.size(): return ""
	return str(Dictionary(players[seat]).get("player_id", ""))

func _journal_public_names(public_copy: String) -> String:
	var names: PackedStringArray = []
	for name_value in CHARACTER_ROSTER:
		var public_name: String = str(name_value)
		if public_copy.contains(public_name): names.append(public_name)
	return "、".join(names)

func _journal_record_shop_purchase(before: Dictionary, after: Dictionary) -> void:
	if match_journal == null: return
	var seat: int = int(before.get("current_player_index", -1))
	var old_players: Array = Array(before.get("players", []))
	var new_players: Array = Array(after.get("players", []))
	if seat < 0 or seat >= old_players.size() or seat >= new_players.size(): return
	var old_player: Dictionary = Dictionary(old_players[seat])
	var player: Dictionary = Dictionary(new_players[seat])
	var paid: int = maxi(0, int(old_player.get("cash", 0)) - int(player.get("cash", 0)))
	match_journal.append_entry(int(before.get("day", 1)), str(old_player.get("player_id", "")), "卡牌商店购买完成 · 实际支付 %d" % paid)

func _layout_hand_tray(card_count: int) -> void:
	if hud_hand_panel == null or context_panel == null: return
	var count := clampi(card_count, 0, Layout.HAND_CAPACITY)
	# Capacity, not the current/private card count, owns both outer edges.
	hud_hand_panel.offset_left = Layout.SAFE_MARGIN
	hud_hand_panel.offset_right = Layout.SAFE_MARGIN + Layout.HAND_WIDTH
	hud_hand_panel.offset_top = -Layout.SAFE_MARGIN - (Layout.EMPTY_HAND_HEIGHT if count == 0 else Layout.HAND_HEIGHT)
	hud_hand_panel.offset_bottom = -Layout.SAFE_MARGIN
	_sync_hand_prompt_layout()

func _sync_hand_prompt_layout() -> void:
	if hud_hand_panel == null or context_panel == null: return
	context_panel.offset_left = hud_hand_panel.offset_left
	context_panel.offset_right = hud_hand_panel.offset_right
	# A wrapped prompt grows upward, leaving a fixed gap above the tray.
	var prompt_height := maxf(float(Layout.PROMPT_MIN_HEIGHT), context_panel.get_combined_minimum_size().y)
	context_panel.offset_bottom = hud_hand_panel.offset_top - Layout.SMALL_GAP
	context_panel.offset_top = context_panel.offset_bottom - prompt_height

func _compact_hand_card(card_id: String, can_use: bool) -> Button:
	# Compose the existing icon-only card renderer with native, unscaled text.
	# The direct child of HudHand remains a Button for all current input locks.
	var card := ProtocolButton.new()
	card.configure("", "", "", false, false, 20)
	card.custom_minimum_size = Layout.HAND_CARD_SIZE
	card.disabled = not can_use
	var wait_hint := _hand_card_wait_hint(card_id)
	var availability := "可立即使用" if can_use else wait_hint if not wait_hint.is_empty() else "等待时机"
	card.tooltip_text = "%s\n%s\n%s" % [_card_name(card_id), _card_description(card_id), availability]
	var glyph := CardTile.new()
	glyph.name = "CardGlyph"
	glyph.icon_only = true
	glyph.configure(card_id, _card_name(card_id), "", false)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.focus_mode = Control.FOCUS_NONE
	card.add_child(glyph)
	glyph.position = Vector2(10, 23)
	glyph.size = Vector2(80, 80)
	glyph.scale = Vector2(0.45, 0.45)
	var ink := UiTheme.INK if can_use else UiTheme.MUTED
	var name_label := _protocol_label(card, _card_name(card_id), Rect2(52, 17, 92, 46), 20, ink)
	name_label.name = "CardName"
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_protocol_rule(card, Rect2(10, 66, 134, 1), Color("929da2"))
	var status_label := _protocol_label(card, availability, Rect2(10, 73, 134, 22), 17, UiTheme.MUTED)
	status_label.name = "CardAvailability"
	status_label.clip_text = true
	return card

func _on_preview_toggled(show_debug_grid: bool) -> void:
	if board_scroll != null: board_scroll.visible = show_debug_grid
	if preview_panel != null: preview_panel.visible = not show_debug_grid
	if preview_toggle != null: preview_toggle.text = "返回 3D 棋盘" if show_debug_grid else "开发格网"

func _panel(fill: String, border: String, radius: int) -> PanelContainer:
	var panel := PanelContainer.new(); _decorate_panel(panel, Color(fill), Color(border), radius); return panel

func _decorate_panel(panel: Control, _fill: Color, border: Color, radius := 18) -> void:
	var edge := border if panel is Panel else UiTheme.EDGE
	panel.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL, edge, radius, Layout.PANEL_PADDING))

func _move_actions_to(target: Control) -> void:
	if actions.get_parent() != target: actions.reparent(target)

func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _apply_player_theme() -> void:
	# REBUILD02_A_MIGRATION
	theme = UiTheme.build()

func _camera_overview() -> void:
	if map_focus_label != null: map_focus_label.hide()
	_overview_hidden_service = _overview_hidden_service or (service_panel != null and service_panel.visible)
	if service_panel != null: service_panel.hide()
	_set_overview_ui(true)
	if preview_panel != null: preview_panel.set_camera_mode("OVERVIEW")

func _open_map_guide() -> void:
	if display_settings != null and display_settings.visible: return
	if match_state == null or map_guide == null or _busy or _ai_turn_pending or match_state.is_current_player_ai(): return
	var state: Dictionary = match_state.snapshot()
	if str(state.get("phase", "")) == "MATCH_FINISHED": return
	_map_guide_service_was_visible = service_panel != null and service_panel.visible
	if service_panel != null: service_panel.hide()
	map_guide.present(_map_guide_rows(state), int(state.current_player_index))

func _on_map_guide_closed() -> void:
	if _map_guide_service_was_visible and service_panel != null: service_panel.show()
	_map_guide_service_was_visible = false
	_queue_hud_occlusion_refresh()

func _on_map_guide_focus(cell_id: String) -> void:
	if match_state == null or map_guide == null or not map_guide.visible: return
	# Only one of the public catalog rows may move the camera; this cannot move a pawn.
	var target_is_public := false
	var target_name := ""
	for row in _map_guide_rows(match_state.snapshot()):
		if str(row.cell_id) == cell_id:
			target_is_public = true
			target_name = str(row.title)
			break
	if not target_is_public: return
	map_guide.hide_guide()
	_camera_overview()
	if preview_panel != null: preview_panel.focus_cell(cell_id)
	map_focus_label.text = "正在查看：" + target_name + "\n角色不动 · 点跟随玩家返回"
	if _overview_bar != null:
		var detail := _overview_bar.find_child("OverviewLegend", true, false) as Label
		if detail != null: detail.text = "正在查看：%s · 角色未移动 · 地块颜色对应所属席位" % target_name
	map_focus_label.show()
	_queue_hud_occlusion_refresh()

func _is_display_diagnostic() -> bool:
	# Scripted internal checks must not switch the user's desktop to fullscreen.
	return DisplayServer.get_name() == "headless" or OS.get_cmdline_args().has("--script") or OS.get_cmdline_args().has("-s")

func _valid_display_options(options: Dictionary) -> bool:
	for key in ["music_volume_db", "sfx_volume_db"]:
		var value = options.get(key, 0.0)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or float(value) not in [0.0, -3.0, -8.0, -18.0]: return false
	return typeof(options.get("fullscreen")) == TYPE_BOOL and typeof(options.get("fps")) == TYPE_INT and int(options.fps) in [30, 60] and float(options.get("animation_speed", 1.5)) in [1.0, 1.5, 2.0] and float(options.get("audio_volume_db", 0.0)) in [0.0, -3.0, -8.0, -18.0] and typeof(options.get("audio_enabled", true)) == TYPE_BOOL

func _initialize_display_options() -> void:
	for argument in OS.get_cmdline_args():
		if argument == "--max-fps" or argument.begins_with("--max-fps="): _display_fps_locked = true
	_display_options = {"fullscreen":false, "fps":60, "animation_speed":1.5, "audio_volume_db":0.0, "audio_enabled":true, "music_volume_db":0.0, "sfx_volume_db":0.0}
	_display_config_warning = ""
	# Isolated fixtures may read their own file; never read a player's preferences in a probe.
	if not _is_display_diagnostic() or display_settings_path != DEFAULT_DISPLAY_PATH:
		var config := ConfigFile.new()
		var loaded := config.load(display_settings_path)
		if loaded == OK:
			var candidate := {"fullscreen":config.get_value("display", "fullscreen", false), "fps":config.get_value("display", "fps", 60), "animation_speed":config.get_value("presentation", "animation_speed", 1.5), "audio_volume_db":config.get_value("audio", "volume_db", 0.0), "audio_enabled":config.get_value("audio", "enabled", true), "music_volume_db":config.get_value("audio", "music_volume_db", 0.0), "sfx_volume_db":config.get_value("audio", "sfx_volume_db", 0.0)}
			if _valid_display_options(candidate): _display_options = candidate
			else: _display_config_warning = "显示设置格式不正确，已使用默认值；应用后可重新保存。"
		elif loaded != ERR_FILE_NOT_FOUND:
			_display_config_warning = "显示设置未能读取，已使用默认值；游戏存档不受影响。"
	_apply_display_runtime()

func _apply_display_runtime() -> void:
	ProjectSettings.set_setting("production/animation_speed", float(_display_options.animation_speed))
	MapFAudio.set_volume_db(float(_display_options.audio_volume_db))
	MapFAudio.set_music_volume_db(float(_display_options.get("music_volume_db", 0.0)))
	MapFAudio.set_sfx_volume_db(float(_display_options.get("sfx_volume_db", 0.0)))
	MapFAudio.set_enabled(bool(_display_options.audio_enabled))
	if not _display_fps_locked: Engine.max_fps = int(_display_options.fps)
	if not _is_display_diagnostic():
		get_window().mode = Window.MODE_FULLSCREEN if bool(_display_options.fullscreen) else Window.MODE_WINDOWED

func _open_display_settings() -> void:
	if display_settings == null or _busy or _ai_turn_pending: return
	if match_state != null and match_state.is_current_player_ai(): return
	if map_guide != null and map_guide.visible: return
	_display_service_was_visible = service_panel != null and service_panel.visible
	if service_panel != null: service_panel.hide()
	var shown_options: Dictionary = _display_options.duplicate(true)
	if _display_fps_locked and Engine.max_fps in [30, 60]: shown_options.fps = Engine.max_fps
	display_settings.present(shown_options, _display_fps_locked)
	if _display_fps_locked: display_settings.show_feedback("本次启动限制为 %d 帧；保留启动设置。" % Engine.max_fps)
	if not _display_config_warning.is_empty(): display_settings.show_feedback(_display_config_warning)

func _on_display_options_applied(options: Dictionary) -> void:
	if display_settings == null or not display_settings.visible: return
	if not _valid_display_options(options):
		display_settings.show_feedback("请选择有效的显示模式和帧率上限。")
		return
	var candidate: Dictionary = _display_options.duplicate(true)
	candidate.merge(options, true)
	candidate["music_volume_db"] = float(candidate.get("music_volume_db", 0.0))
	candidate["sfx_volume_db"] = float(candidate.get("sfx_volume_db", 0.0))
	if _display_fps_locked: candidate.fps = _display_options.fps
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", candidate.fullscreen)
	config.set_value("display", "fps", candidate.fps)
	config.set_value("presentation", "animation_speed", candidate.animation_speed)
	config.set_value("audio", "volume_db", candidate.audio_volume_db)
	config.set_value("audio", "enabled", candidate.audio_enabled)
	config.set_value("audio", "music_volume_db", candidate.music_volume_db)
	config.set_value("audio", "sfx_volume_db", candidate.sfx_volume_db)
	var saved := config.save(display_settings_path)
	if saved != OK:
		display_settings.show_feedback("设置保存失败（%d），当前显示未改变。" % saved)
		return
	_display_options = candidate
	_display_config_warning = ""
	_apply_display_runtime()
	MapFAudio.play_cue("button_confirm")
	display_settings.show_feedback("已保存显示模式；本次仍按启动设置限制为 %d 帧。" % Engine.max_fps if _display_fps_locked else "已应用并保存。返回后继续当前操作。")
	_queue_hud_occlusion_refresh()

func _on_display_settings_closed() -> void:
	if _display_return_pause:
		_display_return_pause = false
		_open_pause_menu()
	if _display_service_was_visible and service_panel != null: service_panel.show()
	_display_service_was_visible = false
	_queue_hud_occlusion_refresh()

func _map_guide_rows(state: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var raw_rules: Dictionary = match_state._rules.get_rules()
	var counters: Dictionary = {}
	for property_id in match_state._graph.get_property_ids():
		var lot: Dictionary = match_state._graph.get_property(property_id)
		var runtime: Dictionary = Dictionary(state.properties.get(property_id, {}))
		var building: Dictionary = Dictionary(runtime.get("building_state", {}))
		var owner := int(runtime.get("owner_id", -1))
		var owner_name := "无人拥有" if owner < 0 else str(state.players[owner].player_id)
		var region := str(lot.get("zone", "地图F"))
		if not bool(ProjectSettings.get_setting("production/use_legacy_scenery", false)):
			var centre: Array = lot.get("center", [])
			if centre.size() == 3:
				region = "武陵" if float(centre[0]) < 0.0 else "四号谷地"
		var large := str(lot.size) == "LARGE_TWO_TILE"
		var kind_name := "大型地产" if large else "普通地产"
		var key := region + kind_name
		counters[key] = int(counters.get(key, 0)) + 1
		var title := "%s · %s %02d" % [region, kind_name, int(counters[key])]
		var level := int(building.get("level", 0))
		var lines: Array[String] = []
		if large:
			var rules: Dictionary = raw_rules.large_property
			if building.is_empty():
				lines.append("当前是2×2四格空地，没有预设建筑；可建商业中心、能源中心、研究所或公园。")
				if owner < 0:
					lines.append("无人拥有：购买 %d ＋ 初建 %d ＝ %d。" % [int(rules.purchase), int(rules.build), int(rules.purchase) + int(rules.build)])
				elif owner == int(state.current_player_index):
					lines.append("你的地权仍保留：落到这里自选建筑，只付建造 %d，不再支付购地费。" % int(rules.build))
				else:
					lines.append("%s的地权仍保留：只有地主落地时可自选建筑，只付建造 %d；你不能在此购买或建造。" % [owner_name,int(rules.build)])
			else:
				var type := str(building.get("type", ""))
				lines.append("%s · %d级" % [_large_building_name(type), level])
				lines.append(_large_effect_description(type, level))
				if owner < 0: lines.append("原建筑保留；接管支付 %d，不重新选型或重建。" % int(rules.purchase))
				if level < int(rules.max_level): lines.append("下次升级费用：%d" % int(rules.upgrade[level - 1]))
			lines.append("两格道路对应同一产权，只能沿实际道路移动后处理落点。")
		else:
			var tier: String = match_state._property_resolver.tier_for_property_id(property_id)
			var prices: Dictionary = raw_rules.standard_property.tiers[tier]
			if building.is_empty():
				if owner < 0: lines.append("无主普通空地：购买 %d，即建为1级据点。" % int(prices.purchase))
				elif owner == int(state.current_player_index): lines.append("你的普通空地：地权保留，落地花费 %d 重建1级据点，不重新购地。" % int(prices.purchase))
				else: lines.append("%s的普通空地：仅地主可花费 %d 重建1级据点；当前没有建筑，不收租金。" % [owner_name,int(prices.purchase)])
			else:
				lines.append("普通据点 · %d级；基础租金 %d。" % [level, int(prices.rent[level - 1])])
				if owner < 0: lines.append("原等级保留；接管购买价 %d。" % int(prices.purchase))
				if level < int(raw_rules.standard_property.max_level): lines.append("下次升级费用：%d" % int(prices.upgrade[level - 1]))
			lines.append("实际租金受角色、卡牌与建筑效果影响，以落点账单为准。")
		lines.append("此处只查看资料；购买、升级和收费仍由实际落点触发。")
		rows.append({"id":str(property_id),"title":title,"region":region,"kind":"LARGE" if large else "STANDARD","owner_index":owner,"owner_name":owner_name,"description":"\n\n".join(lines),"cell_id":str(lot.landing_cell_ids[0]),"building_preview":{"mode":"CURRENT","current":BuildingPreview.for_property(_property_preview_lot(lot), building, not bool(ProjectSettings.get_setting("production/use_legacy_scenery", false))),"empty_text":"空地 · 尚未建造" if building.is_empty() else "当前建筑外观资料不可用"}})
	for function_id in match_state._graph.get_function_ids():
		var item: Dictionary = match_state._graph.get_function(function_id)
		var type := str(item.type)
		var title := _function_target_name(function_id)
		var description := ""
		match type:
			"START":
				title = "武陵起点" if str(function_id) == "FN-START-L" else "四号谷地起点"
				if bool(ProjectSettings.get_setting("production/use_legacy_scenery", false)):
					title = "四号谷地起点" if str(function_id) == "FN-START-L" else "武陵起点"
				description = "开局出生不发补助；正常掷骰经过起点获得 %d。" % int(raw_rules.spawn.normal_die_pass_start_grant)
			"BANK": description = "每次到访可存入、取出各一次，金额为合法正整数。存款每完成 %d 日结息 %d%%。缴租不会自动提款，不贷款。" % [int(raw_rules.bank_service.interest_every_completed_days), int(raw_rules.bank_service.interest_percent)]
			"CARD_SHOP": description = "用现金购买本局卡牌，每次到访最多购买2张；受实际库存限制，满手时选择替换旧牌或放弃新牌。购买优惠是角色天赋，不改变商店职责。"
			"MAGIC_HOUSE": description = "从到访时显示的效果中选择，确认后只结算一次；未确认可以返回。"
			"RANDOM_EVENT": description = "按本次抽取的道路事件结算一次，处理完毕后继续回合。"
		rows.append({"id":str(function_id),"title":title,"region":"道路功能格","kind":"FUNCTION","owner_index":-1,"owner_name":"公共设施","description":description + "\n\n功能格在道路上，不是可购买地产。查看和定位不会触发效果。","cell_id":str(item.landing_cell_id)})
	return rows

func _sync_service_chrome() -> void:
	if service_panel == null or _service_backdrop == null: return
	var showing: bool = service_panel.visible
	_service_backdrop.visible = showing
	for path in ["TopHud", "ContextOverlay", "CardHandHud", "ActionHud"]:
		var item := game_hud.get_node_or_null(path) as Control
		if item != null: item.visible = not showing
	if match_journal != null: match_journal.visible = not showing
	if showing:
		_divine_hud.hide()
		if _turn_banner != null: _turn_banner.hide_banner()
	_queue_hud_occlusion_refresh()

func _set_overview_ui(enabled: bool) -> void:
	if game_hud == null: return
	if _overview_bar == null:
		_overview_bar = PanelContainer.new()
		_overview_bar.name = "OverviewNavigation"
		_overview_bar.add_theme_stylebox_override("panel", UiTheme.panel())
		game_hud.add_child(_overview_bar)
		UiTheme.place(_overview_bar, Rect2(32, 28, 1856, 80))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Layout.GAP)
		_overview_bar.add_child(row)
		var back := ProtocolButton.new()
		back.configure("返回玩家 · F2", "return", "", false, false, 22)
		back.custom_minimum_size = Vector2(272, 48)
		back.pressed.connect(_camera_follow_player)
		row.add_child(back)
		var legend := Label.new()
		legend.name = "OverviewLegend"
		legend.text = "双城总览  ·  左：武陵 / 右：四号谷地    地块颜色：所属席位    金色：功能设施"
		legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		legend.add_theme_font_size_override("font_size", 22)
		row.add_child(legend)
	_overview_bar.visible = enabled
	if match_journal != null: match_journal.visible = not enabled
	if enabled and _turn_banner != null: _turn_banner.hide_banner()

	for path in ["TopHud","ContextOverlay","CardHandHud","ActionHud"]:
		var panel := game_hud.get_node_or_null(path) as Control
		if panel != null: panel.visible = not enabled
	_queue_hud_occlusion_refresh()

func _camera_follow_player() -> void:
	if match_state == null or preview_panel == null: return
	if map_focus_label != null: map_focus_label.hide()
	_set_overview_ui(false)
	var state: Dictionary = match_state.snapshot()
	var index := int(state.get("current_player_index", 0))
	var players: Array = Array(state.get("players", []))
	if index >= 0 and index < players.size():
		var path: Array[String] = match_state.get_movement_visual_path()
		var cell_id := str(path.back()) if not path.is_empty() else str(Dictionary(players[index]).get("current_cell_id", ""))
		preview_panel.focus_cell(cell_id)
	if _overview_hidden_service and service_panel != null:
		service_panel.show()
		preview_panel.set_interaction_focus(true)
	_overview_hidden_service = false
	_queue_hud_occlusion_refresh()

func _portrait_head(player_id: String) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = CHARACTER_PORTRAITS.get(player_id)
	atlas.region = Rect2(96, 18, 320, 286)
	return atlas

func _portrait_full(player_id: String) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	var source := CHARACTER_PORTRAITS.get(player_id) as Texture2D
	atlas.atlas = source
	if source != null:
		var used := source.get_image().get_used_rect()
		atlas.region = Rect2(used.position, used.size)
	return atlas

func _card_name(card_id: String) -> String: return str(CARD_LABELS.get(card_id, "未知卡牌"))
func _card_description(card_id: String) -> String: return str(CARD_DESCRIPTIONS.get(card_id, "本卡说明尚未配置。"))
func _large_building_name(building_type: String) -> String: return str(LARGE_BUILDING_LABELS.get(building_type, "未知大型建筑"))
func _function_target_name(function_id: String) -> String: return str(FUNCTION_TARGET_LABELS.get(function_id, "未知功能点"))
func _talent_trigger_name(trigger: String) -> String: return str(TALENT_TRIGGER_LABELS.get(trigger, "角色天赋已生效"))
func _phase_name(phase: String) -> String: return str(PHASE_LABELS.get(phase, "进行中"))
func _preset_name(preset: String) -> String: return str(PRESET_LABELS.get(preset, "标准局"))
func _result_reason_name(reason: String) -> String: return str(RESULT_REASON_LABELS.get(reason, "对局结束"))

func _context_summary(full_context: String) -> String:
	var first_line := full_context.get_slice("\n", 0)
	var segments := first_line.split(" · ")
	var summary := first_line if segments.size() <= 2 else "%s · %s" % [segments[0], segments[1]]
	var result_marker := "\n结果："
	var result_index := full_context.find(result_marker)
	if result_index >= 0:
		var result := full_context.substr(result_index + result_marker.length()).get_slice(" · ", 0)
		if not result.is_empty(): summary += " · " + result
	return summary

func _context_prompt(state: Dictionary, player: Dictionary) -> String:
	var phase := str(state.get("phase", ""))
	var base := "轮到 %s · %s" % [str(player.get("player_id", "")), _phase_name(phase)]
	var mental := _player_mental_status(int(state.get("current_player_index", 0)))
	if phase in ["TURN_START_CARD_WINDOW", "ROLL_DIE"] and bool(mental.get("denies_active", false)):
		return "%s · %s\n%s" % [str(player.get("player_id", "")), ControlPresentation.mental_text(mental), "按跳过行走继续本次冬眠，不会掷骰。" if bool(mental.get("skip_movement", false)) else "按GO掷骰，系统选择梦游路线；暂不能用牌或主动经营。"]
	if phase == "RESOLVE_FINAL_LANDING": return _landing_prompt(player)
	if phase == "WAIT_ROUTE_CHOICE": return "前方出现岔路 · 请选择行进方向"
	if phase == "ROLL_DIE": return "%s · 按 GO 掷骰前进" % base
	if phase == "TURN_START_CARD_WINDOW": return "%s · 可点击下方手牌，或按 GO 掷骰前进" % base
	return base

func _landing_prompt(player: Dictionary) -> String:
	var standard: Dictionary = match_state.get_pending_standard_property_offer()
	if not standard.is_empty():
		match str(standard.get("outcome", "")):
			"BUY_OFFER": return "无主普通据点 · 购买一级需 %d · 当前现金 %d" % [int(standard.get("price", 0)), int(player.get("cash", 0))]
			"RECLAIM_OFFER": return "中立 %d 级据点 · 接管需 %d · 当前现金 %d" % [int(standard.get("retained_level", 0)), int(standard.get("price", 0)), int(player.get("cash", 0))]
			"UPGRADE_OFFER": return "自有据点当前 %d 级 · 升至 %d 级需 %d · 当前现金 %d" % [int(standard.get("from_level", 0)), int(standard.get("from_level", 0)) + 1, int(standard.get("price", 0)), int(player.get("cash", 0))]
			"RENT_DUE": return "进入他人 %d 级据点 · 应付租金 %d · 当前现金 %d" % [int(standard.get("level", 0)), int(standard.get("rent_due", 0)), int(player.get("cash", 0))]
	var large: Dictionary = match_state.get_pending_large_property_offer()
	if not large.is_empty():
		if str(large.get("outcome", "")) == "BUY_AND_BUILD_OFFER": return "大型建筑空地 · 建造总价 %d · 当前现金 %d" % [int(large.get("total_price", 0)), int(player.get("cash", 0))]
		if str(large.get("outcome", "")) == "UPGRADE_OFFER": return "%s当前 %d 级 · 升级需 %d" % [_large_building_name(str(large.get("building_type", ""))), int(large.get("from_level", 0)), int(large.get("price", 0))]
	var bank: Dictionary = match_state.get_pending_bank_visit()
	if not bank.is_empty(): return "银行 · 现金 %s · 存款 %s · 选择存入或取出，并输入金额" % [UiTheme.amount(int(player.get("cash", 0))), UiTheme.amount(int(player.get("deposit", 0)))]
	var shop: Dictionary = match_state.get_pending_card_shop()
	if not shop.is_empty():
		var offers: Array[String] = []
		for card_id in Array(shop.get("offers", [])): offers.append("%s %d" % [_card_name(str(card_id)), int(Dictionary(shop.get("prices", {})).get(card_id, 0))])
		return "卡牌商店 · 现金 %s · 可购买：%s" % [UiTheme.amount(int(player.get("cash", 0))), " / ".join(offers)]
	var effect: Dictionary = match_state.get_pending_magic_event()
	if not effect.is_empty(): return "%s · 请选择本次效果" % _function_target_name(str(effect.get("function_id", "")))
	return "落点已确认 · 请选择下一步操作"

func _route_label(target_cell: String, player: Dictionary) -> String:
	var path: Array[String] = match_state.get_movement_visual_path()
	var origin_id := str(path.back()) if not path.is_empty() else str(player.get("current_cell_id", ""))
	return _edge_direction_label(origin_id, target_cell)

func _edge_direction_label(origin_id: String, target_cell: String) -> String:
	var origin: Dictionary = match_state._graph.get_cell(origin_id)
	var target: Dictionary = match_state._graph.get_cell(target_cell)
	var dx := int(target.get("col", 0)) - int(origin.get("col", 0))
	var dy := int(target.get("row", 0)) - int(origin.get("row", 0))
	var direction := "向东" if dx > 0 else ("向西" if dx < 0 else ("向南" if dy > 0 else "向北"))
	var function_data: Dictionary = match_state._graph.get_function_at_landing(target_cell)
	if not function_data.is_empty(): direction += " · 通向" + str(FUNCTION_TYPE_LABELS.get(str(function_data.get("type", "")), "功能点"))
	return direction
func _player_location_name(state: Dictionary) -> String:
	var landing: Dictionary = Dictionary(state.get("pending_landing", {}))
	if str(landing.get("kind", "")) == "FUNCTION": return str(FUNCTION_TYPE_LABELS.get(str(Dictionary(landing.get("function", {})).get("type", "")), "功能点"))
	if str(landing.get("kind", "")) == "PROPERTY": return "普通据点地块" if str(Dictionary(landing.get("property", {})).get("size", "")) == "STANDARD" else "大型建筑空地"
	return "道路格"

func _can_prepare_pre_roll_save() -> bool:
	if match_state == null or _busy or match_state.is_current_player_ai(): return false
	if str(match_state.snapshot().get("phase", "")) != "TURN_START_CARD_WINDOW": return false
	return match_state.get_pending_research_card_grant().is_empty() and match_state.get_pending_card_action().is_empty()

func _prepare_pre_roll_save() -> bool:
	return _can_prepare_pre_roll_save() and match_state.close_turn_start_card_window()

func _save_before_roll() -> void:
	if _prepare_pre_roll_save(): _save_match()

func _save_match() -> void:
	if match_state == null or _busy or match_state.is_current_player_ai(): return
	var save: Dictionary = match_state.create_save()
	if save.is_empty(): return
	if SaveStore.write_atomic(save, save_path) != OK:
		_refresh()
		status.text = "存档未写入，可以重试保存或继续对局。"
		return
	_refresh()
	status.text = "已保存；读档后将从当前掷骰前或回合结束处继续。"

func _load_match() -> void:
	if _busy or _ai_turn_pending: return
	var save: Dictionary = {}
	if _title_save_payload_ready and _title_save_payload_path == save_path and (match_state == null or (title_overlay != null and title_overlay.visible)):
		save = _title_save_payload
		_title_save_payload = {}
		_title_save_payload_ready = false
	else:
		save = SaveStore.read_payload(save_path)
	if save.is_empty():
		_show_load_error("存档内容无法读取，原文件保留。" if FileAccess.file_exists(save_path) else "尚未找到可读取的存档。")
		return
	var graph := Graph.new(); var rules := Rules.new()
	if not graph.load_from_path("res://data/map-f-v3.json") or not rules.load_from_path("res://data/map_f_first_match_rules.json"):
		_show_load_error("地图或规则读取失败，存档没有被改动。")
		return
	var restored = Match.new(graph, rules)
	if not restored.restore_save(save):
		_show_load_error("存档与当前地图不兼容或内容有误，原文件及当前对局保留。")
		return
	match_state = restored
	_pending_road_result.clear(); _road_auto_ack_key = ""
	_reset_divine_notices(true)
	var state: Dictionary = match_state.snapshot()
	_hotseat_gate.reset(match_state.get_instance_id(),state,true)
	selected_preset = str(state.get("preset", selected_preset))
	selected_match_mode = str(state.get("match_mode", "FFA"))
	if selected_match_mode == "TEAM_2V2": selected_team_ids.assign(Array(state.get("team_ids", [0,1,0,1])))
	selected_human_count = 0
	for index in range(4):
		var player: Dictionary = state.players[index]
		selected_player_ids[index] = str(player.player_id)
		selected_player_colors[index] = Color.from_string(str(player.get("seat_color", "")), PLAYER_SEAT_COLORS[index % PLAYER_SEAT_COLORS.size()]).to_html(false)
		if not bool(player.is_ai): selected_human_count += 1
	_enter_match_view()

func _show_load_error(message: String) -> void:
	status.text = message
	status.tooltip_text = message
	if title_overlay != null and title_overlay.visible and _title_save_summary != null:
		_title_save_summary.show_feedback(message)
	if setup_overlay.visible: setup_message.text = message
	elif action_toast != null: action_toast.show_feedback(message, false)

func _request_load_match() -> void:
	if match_state == null: _load_match(); return
	if not FileAccess.file_exists(save_path): _show_load_error("尚未找到可读取的存档。"); return
	_request_session_change("LOAD")

func _request_return_setup() -> void:
	_request_session_change("RETURN")

func _request_session_change(action: String) -> void:
	if action not in ["LOAD", "RETURN"] or _session_action == "QUIT": return
	if match_state == null or _busy or _ai_turn_pending or match_state.is_current_player_ai(): return
	_session_match = match_state
	_session_action = action
	_session_dialog.title = "读取已保存的对局" if action == "LOAD" else "返回开局设置"
	_session_dialog.dialog_text = "读取后将替换当前进度，未保存的操作会丢失。\n确定继续吗？" if action == "LOAD" else "返回设置将离开当前对局，未保存的操作会丢失。\n已有存档保留，不会自动覆盖。"
	_session_dialog.get_ok_button().text = "确认读取" if action == "LOAD" else "确认返回"
	_session_backdrop.show()
	_session_dialog.popup_centered(Vector2i(500, 200))
	_session_dialog.get_cancel_button().grab_focus()

func _cancel_session_change() -> void:
	_session_action = ""
	_session_match = null
	if _session_dialog != null: _session_dialog.hide()
	if _session_backdrop != null: _session_backdrop.hide()
	if _save_exit_button != null: _save_exit_button.hide()
	if _session_holds_pause:
		get_tree().paused = _session_previous_pause
		_session_holds_pause = false

func _confirm_session_change() -> void:
	var action := _session_action
	var same_match: bool = match_state != null and match_state == _session_match
	if action == "QUIT" and same_match:
		_complete_application_exit()
		return
	_cancel_session_change()
	if not same_match or _busy or _ai_turn_pending: return
	if action == "LOAD": _load_match()
	elif action == "RETURN": _show_setup()

func _request_application_close() -> void:
	if _quit_committed: return
	if match_state == null or str(match_state.snapshot().get("phase", "")) == "MATCH_FINISHED":
		_complete_application_exit()
		return
	if _session_action == "QUIT" and _session_dialog.visible: return
	_cancel_session_change()
	_session_match = match_state
	_session_action = "QUIT"
	_session_previous_pause = get_tree().paused
	_session_holds_pause = true
	get_tree().paused = true
	_session_dialog.title = "退出游戏"
	_session_dialog.get_ok_button().text = "不保存，退出"
	_session_dialog.get_cancel_button().text = "继续当前对局"
	_save_exit_button.show()
	_save_exit_button.disabled = _exit_save_payload().is_empty()
	var save_note := "可保存当前进度后退出；已有存档将被本局覆盖。"
	if _save_exit_button.disabled:
		save_note = "当前正在行动或处理选择，暂不能保存。\n可返回完成操作，在掷骰前或回合结束时保存。"
	elif _can_prepare_pre_roll_save():
		save_note += "\n保存会结束本回合用卡，续玩从掷骰前开始。"
	_session_dialog.dialog_text = "对局已暂时停住。直接退出会丢失未保存进度。\n不保存退出会保留原存档。\n\n" + save_note
	_session_backdrop.show()
	_session_dialog.popup_centered(Vector2i(590, 265))
	_session_dialog.get_cancel_button().grab_focus()

func _exit_save_payload() -> Dictionary:
	if match_state == null or _busy or _ai_turn_pending or match_state.is_current_player_ai(): return {}
	return match_state.create_save(_can_prepare_pre_roll_save())

func _on_session_custom_action(action: StringName) -> void:
	if action != &"SAVE_EXIT" or _session_action != "QUIT" or match_state == null or match_state != _session_match or _quit_committed: return
	var payload: Dictionary = _exit_save_payload()
	if payload.is_empty():
		_save_exit_button.disabled = true
		_session_dialog.dialog_text = "当前操作尚未完成，不能保存。\n请选择继续当前对局，或不保存退出；原存档保留。"
		return
	var error := SaveStore.write_atomic(payload, save_path)
	if error != OK:
		_session_dialog.dialog_text = "存档写入失败（%d），本次没有退出。\n当前对局仍停在原处，原存档未替换。\n可重试保存、继续当前对局，或不保存退出。" % error
		return
	_complete_application_exit()

func _complete_application_exit() -> void:
	if _quit_committed: return
	_quit_committed = true
	_cancel_session_change()
	_exit_application()

func _exit_application() -> void:
	get_tree().quit()

func _exit_tree() -> void:
	if _session_holds_pause: get_tree().paused = _session_previous_pause
	get_tree().auto_accept_quit = _previous_auto_accept_quit

func _advance_ai_turn() -> void:
	await get_tree().create_timer(0.65, false).timeout
	if match_state == null:
		_ai_turn_pending = false
		return
	if match_state != null and match_state.is_current_player_ai():
		var before: Dictionary = match_state.snapshot()
		var phase := str(before.get("phase", ""))
		var player_index := int(before.get("current_player_index", 0))
		var rent_offer: Dictionary = match_state.get_pending_standard_property_offer() if phase == "RESOLVE_FINAL_LANDING" else {}
		var service_context := _service_result_context() if phase == "RESOLVE_FINAL_LANDING" else {}
		var mental_before := _player_mental_status(player_index)
		_busy = true
		_set_action_buttons_disabled(true)
		if not match_state.drive_current_ai_turn(1):
			_busy = false
			_ai_turn_pending = false
			status.text = "电脑回合暂未完成，请重新读取存档后继续。"
			_button("读取存档", _load_match)
			return
		var stayed := phase == "ROLL_DIE" and (bool(Dictionary(Dictionary(before.get("control_state", {})).get("players", {})).get(str(player_index), {}).get("stay_pending", false)) or bool(mental_before.get("skip_movement", false)))
		if stayed: last_roll_value = 0
		if phase == "ROLL_DIE" and not stayed:
			# Reuse the committed die result; never ask the AI to choose or roll twice.
			last_roll_value = maxi(0, match_state.get_movement_visual_path().size() - 1) + match_state.get_remaining_movement_steps()
			await _play_dice_reveal(last_roll_value, int(Dictionary(before.get("card_effect_state", {})).get("forced_die", 0)) > 0)
		if phase in ["ROLL_DIE", "WAIT_ROUTE_CHOICE"] and preview_panel != null:
			var path: Array[String] = match_state.get_movement_visual_path()
			if path.size() > 1: await _present_movement_path(player_index, path)
		var after: Dictionary = match_state.snapshot()
		if phase == "TURN_START_CARD_WINDOW": _queue_basic_card_result(before,after)
		if rent_offer.get("outcome") == "RENT_DUE": _queue_rent_result(before,after,rent_offer)
		else: _queue_service_result(before,after,service_context)
		_queue_road_result(before, after)
		if phase in ["TURN_START_CARD_WINDOW", "RESOLVE_FINAL_LANDING"] and int(after.get("current_player_index", -1)) == player_index:
			var old_player: Dictionary = before.players[player_index]
			var new_player: Dictionary = after.players[player_index]
			if old_player != new_player or before.properties != after.properties:
				var label := "%s · 完成落点操作" % str(old_player.player_id)
				if _pending_road_result.get("kind") == "RENT_RESULT": label = str(_pending_road_result.title)
				if phase == "TURN_START_CARD_WINDOW":
					label = "%s · 完成回合操作" % str(old_player.player_id)
					for old_card in old_player.get("hand", []):
						if Array(old_player.get("hand", [])).count(old_card) > Array(new_player.get("hand", [])).count(old_card):
							label = "%s · 使用%s" % [str(old_player.player_id), str(CARD_LABELS.get(str(old_card), "手牌"))]
							break
				_queue_action_feedback(before, true, label, "电脑操作未完成")
		_busy = false
	_ai_turn_pending = false
	_refresh()


func _open_public_player_book() -> void:
	if match_state == null or handbook == null or not _open_pause_menu(): return
	var state: Dictionary = match_state.snapshot()
	var players: Array = Array(state.get("players",[]))
	var rows: Array[Dictionary] = []
	var public_properties: Dictionary = {}
	for guide_row in _map_guide_rows(state):
		if str(guide_row.get("kind","")) in ["STANDARD","LARGE"]:
			public_properties[str(guide_row.get("id",""))] = guide_row
	for seat in range(players.size()):
		var player: Dictionary = Dictionary(players[seat])
		var holdings: Array[String] = []
		var properties: Dictionary = Dictionary(state.get("properties",{}))
		var property_ids: Array = properties.keys()
		property_ids.sort()
		for property_id in property_ids:
			var property: Dictionary = Dictionary(properties[property_id])
			if int(property.get("owner_id",-1)) != seat: continue
			var public_lot: Dictionary = Dictionary(public_properties.get(str(property_id),{}))
			holdings.append("%s\n%s\n" % [str(public_lot.get("title","名下地产")),str(public_lot.get("description","暂无公开说明"))])
		var public_status: Array[String] = []
		var control_text: String = ControlPresentation.status_text(match_state.get_player_control_status(seat))
		if not control_text.is_empty(): public_status.append(control_text)
		var mental_text: String = ControlPresentation.mental_text(_player_mental_status(seat))
		if not mental_text.is_empty(): public_status.append(mental_text)
		for raw in Dictionary(Dictionary(state.get("divine_state",{})).get("entities",{})).values():
			var entity: Dictionary = Dictionary(raw)
			if bool(entity.get("retired",false)) or int(entity.get("attached_seat",-1)) != seat: continue
			public_status.append("同行：%s · %s" % [DivinePortraits.display_name(str(entity.get("profile_id",""))),DivinePortraits.countdown(int(entity.get("remaining_move_gates",0)))])
		var team: String = ""
		var teams: Array = Array(state.get("team_ids",[]))
		if str(state.get("match_mode","FFA")) == "TEAM_2V2" and seat < teams.size(): team = _team_name(int(teams[seat]))
		rows.append({"seat":seat,"name":str(player.get("player_id","")),"active":seat==int(state.get("current_player_index",-1)),"cash":int(player.get("cash",0)),"deposit":int(player.get("deposit",0)),"bankrupt":bool(player.get("bankrupt",false)),"team":team,"status":"\n".join(public_status),"holdings":holdings})
	_handbook_return_origin = "PAUSE"
	_handbook_return_focus = null
	pause_menu.hide()
	handbook.present(preload("res://scripts/map_f_public_player_book.gd").pages(rows,int(state.get("day",0)),"组队对战" if str(state.get("match_mode","FFA")) == "TEAM_2V2" else "自由对战"),"玩家公开资产与状态","返回暂停")
