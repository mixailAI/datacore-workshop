extends Node

const ClientRankDataScript = preload("res://scripts/data/client_rank_data.gd")
const RANKS_PATH: String = "res://resources/client_ranks"

var ranks: Array[ClientRankDataScript] = []

func _ready() -> void:
	load_ranks()

func load_ranks() -> void:
	if not DirAccess.dir_exists_absolute(RANKS_PATH):
		push_error("Client rank catalog folder is missing: " + RANKS_PATH)
		return
	var directory: DirAccess = DirAccess.open(RANKS_PATH)
	if directory == null:
		push_error("Cannot open client rank catalog '%s': %s" % [RANKS_PATH, error_string(DirAccess.get_open_error())])
		return
	var begin_error: Error = directory.list_dir_begin()
	if begin_error != OK:
		push_error("Cannot list client rank catalog '%s': %s" % [RANKS_PATH, error_string(begin_error)])
		return
	var name: String = directory.get_next()
	while name != "":
		if name.ends_with(".tres") or name.ends_with(".res"):
			_load_rank(RANKS_PATH + "/" + name)
		name = directory.get_next()
	directory.list_dir_end()
	ranks.sort_custom(func(a: ClientRankDataScript, b: ClientRankDataScript) -> bool:
		return a.min_reputation < b.min_reputation
	)
	if ranks.is_empty() or ranks[0].min_reputation != 0:
		push_error("Client rank catalog must include a rank starting at zero reputation")
		return
	for index: int in range(1, ranks.size()):
		if ranks[index].min_reputation <= ranks[index - 1].min_reputation:
			push_error("Client rank reputation thresholds must be unique and increasing")

func _load_rank(resource_path: String) -> void:
	var resource: Resource = load(resource_path)
	if not resource is ClientRankDataScript:
		push_error("Client rank Resource failed to load or has the wrong type: " + resource_path)
		return
	var rank: ClientRankDataScript = resource as ClientRankDataScript
	if rank.id.strip_edges().is_empty() or rank.display_name_ru.strip_edges().is_empty() or rank.display_name_en.strip_edges().is_empty():
		push_error("Client rank Resource has an empty ID or display name: " + resource_path)
		return
	if rank.min_reputation < 0:
		push_error("Client rank Resource has a negative reputation threshold: " + resource_path)
		return
	for existing: ClientRankDataScript in ranks:
		if rank.id == existing.id or rank.min_reputation == existing.min_reputation:
			push_error("Duplicate client rank ID or reputation threshold: " + resource_path)
			return
	ranks.append(rank)

func get_current_rank(reputation: int) -> ClientRankDataScript:
	var current: ClientRankDataScript
	for rank: ClientRankDataScript in ranks:
		if reputation < rank.min_reputation:
			break
		current = rank
	if current == null:
		push_error("No client rank is available for reputation: %s" % reputation)
	return current

func get_next_rank(reputation: int) -> ClientRankDataScript:
	for rank: ClientRankDataScript in ranks:
		if reputation < rank.min_reputation:
			return rank
	return null

func progress(reputation: int) -> Dictionary:
	var current: ClientRankDataScript = get_current_rank(reputation)
	if current == null:
		return {}
	var next: ClientRankDataScript = get_next_rank(reputation)
	if next == null:
		return {
			"current": current,
			"next": null,
			"points_to_next": 0,
			"fraction": 1.0
		}
	var tier_span: int = next.min_reputation - current.min_reputation
	return {
		"current": current,
		"next": next,
		"points_to_next": next.min_reputation - reputation,
		"fraction": clampf(float(reputation - current.min_reputation) / float(tier_span), 0.0, 1.0)
	}
