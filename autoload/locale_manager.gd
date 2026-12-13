extends Node

signal locale_changed(locale: String)

const SETTINGS_PATH: String = "user://workshop_settings.cfg"
const LOCALES: Array[String] = ["ru", "en"]
const ROOM_THEMES: Array[String] = ["polar", "amber", "violet"]
const ROOM_LAYOUTS: Array[String] = ["workshop", "operations_hall", "clean_lab"]
const STRINGS: Dictionary = {
	"settings": ["Настройки", "Settings"],
	"language": ["Язык", "Language"],
	"russian": ["Русский", "Russian"],
	"english": ["Английский", "English"],
	"mouse_sensitivity": ["Чувствительность мыши", "Mouse sensitivity"],
	"touch_sensitivity": ["Чувствительность сенсорного обзора", "Touch look sensitivity"],
	"settings_hint": ["Настройки сохраняются автоматически.", "Settings are saved automatically."],
	"close": ["Закрыть", "Close"],
	"settings_button": ["НАСТРОЙКИ", "SETTINGS"],
	"graphics_button": ["ГРАФИКА", "GRAPHICS"],
	"move_hint": ["WASD — движение  |  Shift — бег  |  мышь — обзор  |  E — взаимодействие", "WASD — move  |  Shift — sprint  |  mouse — look  |  E — interact"],
	"pick_up": ["[E/F] взять: ", "[E/F] pick up: "],
	"put_down": ["[E/F] положить: ", "[E/F] put down: "],
	"walk": ["WASD — ходить", "WASD — move"],
	"sprint": ["Бег", "Sprint"],
	"interact": ["ВЗЯТЬ", "INTERACT"],
	"mode_subtitle": ["Выберите свой профиль запуска", "Choose your operation profile"],
	"mode_free_title": ["СВОБОДНАЯ СЕТЬ", "OPEN NETWORK"],
	"mode_free_description": ["Свободная работа с комплектующими, заказами и серверными стойками.", "Work freely with components, contracts, and server racks."],
	"mode_supply_title": ["ЦЕНТРАЛЬНЫЙ СКЛАД", "SUPPLY HUB"],
	"mode_supply_description": ["Экономическая система поставок, резерваций и расширения торговой сети.", "Manage supply contracts, reservations, and vendor expansion."],
	"mode_home_title": ["ДОМАШНЯЯ ФАБРИКА", "HOME CLOUD"],
	"mode_home_description": ["Стройте серверы, стойки и цифровую инфраструктуру у себя дома.", "Build servers, racks, and digital infrastructure at home."],
	"mode_sandbox_title": ["ТИХАЯ МАСТЕРСКАЯ", "WORKSHOP SANDBOX"],
	"mode_sandbox_description": ["Песочница для сборки и тестов без ограничений экономики.", "Assemble and test freely without economic limits."],
	"mode_activated": ["Режим активирован: ", "Operation started: "],
	"mode_free_name": ["Свободная сеть", "Open network"],
	"mode_supply_name": ["Центральный склад", "Supply hub"],
	"mode_home_name": ["Домашняя фабрика", "Home cloud"],
	"mode_sandbox_name": ["Тихая мастерская", "Workshop sandbox"],
	"station_shop": ["Каталог поставщика", "Parts supplier"],
	"station_bench": ["Сборочный стол", "Assembly workbench"],
	"station_terminal": ["Терминал заказов", "Contract terminal"],
	"station_rack": ["Стойка / диагностика", "Rack / diagnostics"],
	"contract_terminal": ["ТЕРМИНАЛ ЗАКАЗОВ", "CONTRACT TERMINAL"],
	"workshop_console": ["КОНСОЛЬ МАСТЕРСКОЙ", "WORKSHOP CONSOLE"],
	"assembly_bay": ["СБОРОЧНАЯ ЗОНА", "ASSEMBLY BAY"],
	"supply_network": ["СЕТЬ ПОСТАВОК", "SUPPLY NETWORK"],
	"rack_telemetry": ["ТЕЛЕМЕТРИЯ СТОЙКИ", "RACK TELEMETRY"],
	"fabric_routing": ["СЕТЕВАЯ КОММУТАЦИЯ", "FABRIC ROUTING"],
	"operation_select": ["DATACORE  //  ВЫБОР РЕЖИМА", "DATACORE  //  SELECT OPERATION"],
	"settings_saved": ["Настройки сохранены", "Settings saved"],
	"mouse_value": ["%.2f×", "%.2f×"],
	"touch_value": ["%.2f×", "%.2f×"],
	"talk_prompt": ["[E] поговорить", "[E] talk"],
	"client_title": ["СТОЙКА ВЫДАЧИ", "CLIENT HANDOFF"],
	"client_welcome": ["«Здравствуйте! Я %s. Жду систему по заказу „%s“.»", "“Hello! I'm %s. I'm here to collect the system for “%s”.”"],
	"client_offer_available": ["«Здравствуйте! Я %s. У нас есть предложение „%s“. Примите контракт в терминале, чтобы начать.»", "“Hello! I'm %s. We have a work order: “%s”. Accept it at the terminal to begin.”"],
	"client_contract_not_accepted": ["Сначала примите контракт в терминале заказов.", "Accept the work order at the terminal first."],
	"client_no_order": ["«Пока нет активного заказа. Посмотрите доступные контракты в терминале.»", "“There isn't an active contract yet. Browse available work at the terminal.”"],
	"client_delivered": ["«Отлично, сервер прошёл проверку. Спасибо за работу!»", "“Excellent, the server passed inspection. Thank you for the great work!”"],
	"client_contracts": ["Обсудить контракты", "Review contracts"],
	"client_deliver": ["Передать готовый сервер", "Hand over completed server"],
	"client_leave": ["Вернуться в мастерскую", "Back to workshop"],
	"client_delivered_status": ["Заказ передан клиенту: ", "Order handed over to client: "],
	"client_order_failed": ["Пока не могу принять сервер: ", "I can't accept the server yet: "],
	"room_finish": ["Оформление мастерской", "Workshop finish"],
	"room_polar": ["Полярный техноцентр", "Polar operations"],
	"room_amber": ["Тёплый индустриальный", "Warm industrial"],
	"room_violet": ["Ночная лаборатория", "Night laboratory"],
	"room_layout": ["Планировка помещения", "Room layout"],
	"layout_workshop": ["Мастерская", "Workshop"],
	"layout_operations_hall": ["Серверный зал", "Server hall"],
	"layout_clean_lab": ["Чистая лаборатория", "Clean laboratory"],
	"room_variations_hint": ["Планировка меняет расположение рабочих зон и архитектурные элементы зала.", "Layout changes workstation positions and room architecture."],
	"shop_catalog": ["Каталог оборудования", "Equipment catalogue"],
	"shop_available": ["Доступно %s cr  /  Новые детали добавляются в инвентарь после покупки.", "%s cr available  /  New parts are added to your inventory after purchase."],
	"shop_search": ["Поиск по названию или характеристикам…", "Search name or specifications…"],
	"shop_all_categories": ["Все категории", "All categories"],
	"shop_results": ["Найдено: %s  /  показано: %s", "Found: %s  /  showing: %s"],
	"shop_empty": ["По этому запросу ничего не найдено.", "No parts match this search."],
	"shop_show_more": ["Показать ещё", "Show more"],
	"shop_buy": ["%s CR  /  КУПИТЬ", "%s CR  /  BUY"],
	"shop_in_stock": ["В инвентаре: %s", "In inventory: %s"],
	"category_cpu": ["Процессоры", "Processors"],
	"category_motherboard": ["Материнские платы", "Motherboards"],
	"category_ram": ["Память", "Memory"],
	"category_storage": ["Накопители", "Storage"],
	"category_gpu": ["Ускорители", "Accelerators"],
	"category_nic": ["Сетевые карты", "Network cards"],
	"category_psu": ["Блоки питания", "Power supplies"],
	"category_chassis": ["Корпуса", "Chassis"],
	"category_cooler": ["Охлаждение", "Cooling"],
	"category_fan": ["Вентиляторы", "Fans"],
	"category_cable": ["Кабели", "Cables"],
	"category_switch": ["Коммутаторы", "Switches"],
	"category_ups": ["ИБП", "UPS"],
	"category_pdu": ["PDU", "PDU"],
	"category_rack": ["Стойки", "Racks"],
	"build_configuration": ["Конфигурация сервера", "Server configuration"],
	"build_hint": ["Выбери компонент в каждом слоте. Совместимость и лимиты питания проверяются автоматически.", "Choose a component for each slot. Compatibility and power limits are checked automatically."],
	"apply_thermal_paste": ["Нанести термопасту (%s)", "Apply thermal paste (%s)"],
	"fasteners": ["Закрепить крепёж (%s)", "Install fasteners (%s)"],
	"assembly_steps": ["Этапы: ", "Assembly steps: "],
	"empty_case": ["корпус не собран", "chassis not assembled"],
	"empty_slot": ["ПУСТО", "EMPTY"],
	"install_from_inventory": ["Установить из инвентаря", "Install from inventory"],
	"remove_part": ["Снять", "Remove"],
	"build_status": ["Текущий статус: ", "Current status: "],
	"compatible": ["совместимо", "compatible"],
	"needs_validation": ["нужна проверка; ошибок: %s", "needs attention; errors: %s"],
	"run_build_test": ["ТЕСТИРОВАТЬ СБОРКУ", "TEST BUILD"],
	"install_rack": ["УСТАНОВИТЬ СЕРВЕР В СТОЙКУ", "INSTALL SERVER IN RACK"],
	"orders_title": ["Контракты и техническое задание", "Contracts and work orders"],
	"available_contracts": ["ДОСТУПНЫЕ КОНТРАКТЫ", "AVAILABLE CONTRACTS"],
	"order_locked": ["Откроется с уровня %s", "Unlocks at level %s"],
	"no_contracts": ["Нет доступных контрактов.", "No contracts available."],
	"accept_contract": ["ПРИНЯТЬ КОНТРАКТ  /  %s", "ACCEPT CONTRACT  /  %s"],
	"submit_server": ["Проверить и сдать сервер", "Validate and submit server"],
	"contract_accepted": ["Контракт принят: ", "Contract accepted: "],
	"contract_active": ["КОНТРАКТ В РАБОТЕ", "CONTRACT IN PROGRESS"],
	"contract_progress": ["Срок: %s дн.  /  Закупки: %s из %s CR", "Deadline: %s days  /  Purchases: %s of %s CR"],
	"end_workday": ["ЗАВЕРШИТЬ РАБОЧИЙ ДЕНЬ", "END WORKDAY"],
	"contract_day_advanced": ["День завершён. Осталось дней: %s", "Workday ended. Days remaining: %s"],
	"contract_expired": ["Срок контракта истёк: %s. Репутация снижена на 5.", "Contract expired: %s. Reputation decreased by 5."],
	"contract_accept_failed": ["Не удалось принять контракт.", "Could not accept this contract."],
	"contract_budget_exceeded": ["Покупка превышает бюджет активного контракта.", "Purchase exceeds the active contract budget."],
	"finance_summary": ["Дней: %s  /  Расходы всего: %s CR  /  Следующий счёт: ~%s CR", "Days worked: %s  /  Total expenses: %s CR  /  Next bill: ~%s CR"],
	"finance_receipt": ["Счёт за день: %s CR (аренда %s + электричество %s)", "Daily bill: %s CR (rent %s + electricity %s)"],
	"workday_insufficient_funds": ["Нужно %s CR на аренду и электричество. День и срок заказа не продвинуты.", "Need %s CR for rent and electricity. The day and contract deadline did not advance."],
	"req_cpu": ["CPU оценка %s+   /   RAM %s ГБ+   /   Диск %s ГБ+   /   Сеть %s Мбит/с+", "CPU score %s+   /   RAM %s GB+   /   Disk %s GB+   /   Network %s Mbps+"],
	"req_memory_bandwidth": ["\nПропускная способность памяти %s ГБ/с+", "\nMemory bandwidth %s GB/s+"],
	"req_accelerator": ["\nУскоритель HBM %s ГБ+   /   AI-производительность %s TFLOPS+", "\nAccelerator HBM %s GB+   /   AI compute %s TFLOPS+"],
	"contract_details": ["%s\nКлиент: %s\n\n%s\n\n%s\nЛимит питания %s Вт   /   Бюджет %s CR\nНаграда %s CR   /   XP %s   /   Репутация +%s   /   Срок %s дн.", "%s\nClient: %s\n\n%s\n\n%s\nPower cap %s W   /   Budget %s CR\nReward %s CR   /   XP %s   /   Reputation +%s   /   Due in %s days"],
	"diagnostics_title": ["СТОЙКА / диагностика", "RACK / diagnostics"],
	"diagnostics_explain": ["Установи сервер на рабочем столе и запусти POST и нагрузочный тест. После успешной проверки можно сдавать заказ в терминале.", "Place a server on the workbench and run POST and stress tests. Submit the order after it passes."],
	"start_diagnostics": ["ЗАПУСТИТЬ ДИАГНОСТИКУ", "RUN DIAGNOSTICS"]
}

var locale: String = "ru"
var room_theme: String = "polar"
var room_layout: String = "workshop"
var mouse_sensitivity: float = 0.002
var touch_sensitivity: float = 0.004

func _ready() -> void:
	var config: ConfigFile = ConfigFile.new()
	var error: Error = config.load(SETTINGS_PATH)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_warning("Could not read settings file: %s" % error_string(error))
	if error == OK:
		var saved_locale: String = str(config.get_value("accessibility", "locale", "ru"))
		if saved_locale in LOCALES:
			locale = saved_locale
		var saved_theme: String = str(config.get_value("appearance", "room_theme", "polar"))
		if saved_theme in ROOM_THEMES:
			room_theme = saved_theme
		var saved_layout: String = str(config.get_value("appearance", "room_layout", "workshop"))
		if saved_layout in ROOM_LAYOUTS:
			room_layout = saved_layout
		mouse_sensitivity = _clamp_sensitivity(config.get_value("controls", "mouse_sensitivity", 0.002), 0.002)
		touch_sensitivity = _clamp_sensitivity(config.get_value("controls", "touch_sensitivity", 0.004), 0.004)

func text(key: String) -> String:
	var entry: Variant = STRINGS.get(key)
	if not entry is Array or entry.size() != LOCALES.size():
		push_warning("Missing locale string: " + key)
		return key
	return str(entry[LOCALES.find(locale)])

func set_locale(value: String) -> bool:
	if value not in LOCALES:
		push_error("Unsupported locale: " + value)
		return false
	locale = value
	_save()
	locale_changed.emit(locale)
	return true

func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.0005, 0.006)

func set_touch_sensitivity(value: float) -> void:
	touch_sensitivity = clampf(value, 0.001, 0.012)

func save_settings() -> void:
	_save()

func set_room_theme(value: String) -> bool:
	if value not in ROOM_THEMES:
		push_error("Unsupported room finish: " + value)
		return false
	room_theme = value
	_save()
	return true

func set_room_layout(value: String) -> bool:
	if value not in ROOM_LAYOUTS:
		push_error("Unsupported room layout: " + value)
		return false
	room_layout = value
	_save()
	return true

func _save() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("accessibility", "locale", locale)
	config.set_value("appearance", "room_theme", room_theme)
	config.set_value("appearance", "room_layout", room_layout)
	config.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("controls", "touch_sensitivity", touch_sensitivity)
	var error: Error = config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Could not save settings: %s" % error_string(error))

func _clamp_sensitivity(value: Variant, fallback: float) -> float:
	if not (value is float or value is int):
		return fallback
	var number: float = float(value)
	if not is_finite(number):
		return fallback
	return clampf(number, 0.0005, 0.012)
