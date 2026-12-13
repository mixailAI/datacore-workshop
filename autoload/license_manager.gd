extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const LicenseDataScript = preload("res://scripts/data/license_data.gd")
const LICENSES_PATH: String = "res://resources/licenses"

var licenses: Dictionary = {}

func _ready() -> void:
	load_licenses()

func load_licenses() -> void:
	if not DirAccess.dir_exists_absolute(LICENSES_PATH):
		push_error("License catalog folder is missing: " + LICENSES_PATH)
		return
	var directory: DirAccess = DirAccess.open(LICENSES_PATH)
	if directory == null:
		push_error("Cannot open license catalog '%s': %s" % [LICENSES_PATH, error_string(DirAccess.get_open_error())])
		return
	var begin_error: Error = directory.list_dir_begin()
	if begin_error != OK:
		push_error("Cannot list license catalog '%s': %s" % [LICENSES_PATH, error_string(begin_error)])
		return
	var name: String = directory.get_next()
	while name != "":
		if name.ends_with(".tres") or name.ends_with(".res"):
			_load_license(LICENSES_PATH + "/" + name)
		name = directory.get_next()
	directory.list_dir_end()
	if licenses.is_empty():
		push_error("License catalog is empty")

func _load_license(resource_path: String) -> void:
	var resource: Resource = load(resource_path)
	if not resource is LicenseDataScript:
		push_error("License Resource failed to load or has the wrong type: " + resource_path)
		return
	var license: LicenseDataScript = resource as LicenseDataScript
	if license.id.strip_edges().is_empty() or license.display_name_ru.strip_edges().is_empty() or license.display_name_en.strip_edges().is_empty():
		push_error("License Resource has an empty ID or display name: " + resource_path)
		return
	if license.price < 0 or license.required_level < 1 or license.required_reputation < 0 or license.component_types.is_empty():
		push_error("License Resource has invalid requirements or no component categories: " + resource_path)
		return
	if licenses.has(license.id):
		push_error("Duplicate license ID '%s' in %s" % [license.id, resource_path])
		return
	for component_type: int in license.component_types:
		if component_type < 0 or component_type >= ComponentDataScript.ComponentType.size():
			push_error("License Resource references an unknown component category: " + resource_path)
			return
		for existing: LicenseDataScript in licenses.values():
			if component_type in existing.component_types:
				push_error("Component category %s is assigned to multiple licenses" % component_type)
				return
	licenses[license.id] = license

func get_license(license_id: String) -> LicenseDataScript:
	return licenses.get(license_id) as LicenseDataScript

func get_all_licenses() -> Array[LicenseDataScript]:
	var result: Array[LicenseDataScript] = []
	for license: LicenseDataScript in licenses.values():
		result.append(license)
	result.sort_custom(func(a: LicenseDataScript, b: LicenseDataScript) -> bool:
		return a.id < b.id
	)
	return result

func get_license_for_component(component_type: int) -> LicenseDataScript:
	for license: LicenseDataScript in licenses.values():
		if component_type in license.component_types:
			return license
	return null

func is_component_allowed(component: ComponentDataScript) -> bool:
	if component == null:
		return false
	var license: LicenseDataScript = get_license_for_component(component.component_type)
	return license == null or GameState.owned_licenses.has(license.id)

func can_purchase(license_id: String) -> bool:
	var license: LicenseDataScript = get_license(license_id)
	if license == null or GameState.owned_licenses.has(license_id):
		return false
	if GameState.level < license.required_level or GameState.reputation < license.required_reputation:
		return false
	return GameState.money >= license.price

func purchase(license_id: String) -> bool:
	var license: LicenseDataScript = get_license(license_id)
	if license == null:
		push_error("Cannot purchase unknown license: " + license_id)
		return false
	if not can_purchase(license_id):
		return false
	GameState.money -= license.price
	GameState.owned_licenses.append(license_id)
	EventBus.finance_changed.emit()
	return true
