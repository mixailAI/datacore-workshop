extends Node

signal locale_changed(locale: String)

const SETTINGS_PATH: String = "user://workshop_settings.cfg"
const LOCALES: Array[String] = ["ru", "en"]
const ROOM_THEMES: Array[String] = ["polar", "amber", "violet"]
const ROOM_LAYOUTS: Array[String] = ["workshop", "operations_hall", "clean_lab"]
const DIAGNOSTIC_ERROR_KEYS: Dictionary = {
	"No server build was provided": "diag_no_build",
	"Component database is unavailable": "diag_database_unavailable",
	"CPU socket does not match motherboard": "diag_cpu_socket",
	"Motherboard PCIe generation is below CPU capability": "diag_cpu_pcie",
	"Cooler socket does not match motherboard": "diag_cooler_socket",
	"Cooler capacity is below CPU thermal design power": "diag_cooler_capacity",
	"Thermal paste has not been applied": "diag_thermal_paste",
	"All 8 chassis fasteners have not been installed": "diag_fasteners",
	"RAM type does not match motherboard": "diag_ram_type",
	"Installed memory exceeds motherboard capacity": "diag_ram_capacity",
	"ECC memory requires an ECC-capable motherboard": "diag_ecc",
	"Motherboard form factor does not fit chassis": "diag_form_factor",
	"Motherboard PCIe generation is below accelerator requirement": "diag_gpu_pcie",
	"No active order": "diag_no_order",
	"No accepted contract": "diag_contract_not_accepted",
	"Contract deadline is invalid": "diag_invalid_deadline",
	"CPU performance is too low": "diag_cpu_slow",
	"Insufficient RAM": "diag_ram_low",
	"Insufficient storage": "diag_storage_low",
	"Network speed is insufficient": "diag_network_slow",
	"Memory bandwidth is insufficient": "diag_memory_bandwidth",
	"A compute accelerator is required": "diag_gpu_required",
	"Accelerator memory capacity is insufficient": "diag_gpu_memory",
	"Accelerator compute performance is insufficient": "diag_gpu_compute",
	"Power budget exceeded": "diag_order_power",
	"Rack electrical capacity exceeded": "diag_rack_power",
	"Power connection to the PDU is missing": "diag_pdu_missing",
	"Fabric link bandwidth is below the contract requirement": "diag_fabric_bandwidth",
	"Cable endpoints must be distinct and non-empty": "cable_invalid_endpoints",
	"Unknown cable": "cable_unknown",
	"Selected component is not a cable": "cable_not_a_cable",
	"Cable type does not match these endpoints": "cable_wrong_type",
	"Cable has an invalid length": "cable_invalid_length",
	"Cable is not in inventory": "cable_not_in_inventory"
}
const STRINGS: Dictionary = {
	"settings": ["Настройки", "Settings"],
	"language": ["Язык", "Language"],
	"russian": ["Русский", "Russian"],
	"english": ["Английский", "English"],
	"mouse_sensitivity": ["Чувствительность мыши", "Mouse sensitivity"],
	"touch_sensitivity": ["Чувствительность сенсорного обзора", "Touch look sensitivity"],
	"settings_hint": ["Настройки сохраняются автоматически.", "Settings are saved automatically."],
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
	"client_diagnostics_required": ["Сначала запустите успешную диагностику.", "Run a successful diagnostics pass first."],
	"order_submission_failed": ["Заказ не принят: ", "Work order rejected: "],
	"order_completed": ["Заказ выполнен! Получено %s CR.", "Work order complete! Received %s CR."],
	"order_completion_failed": ["Не удалось завершить заказ.", "Could not complete the work order."],
	"purchase_component_missing": ["Покупка не выполнена: компонент отсутствует в каталоге.", "Purchase failed: component is not in the catalogue."],
	"purchase_failed": ["Покупка не выполнена: недостаточно средств или неизвестная деталь.", "Purchase failed: insufficient funds or unknown part."],
	"purchase_complete": ["Куплено: %s", "Purchased: %s"],
	"purchase_model_missing": ["Компонент куплен и добавлен в инвентарь, но его модель недоступна.", "Part purchased and added to inventory, but its model is unavailable."],
	"component_not_installable": ["Эта деталь не устанавливается через сборочный стол.", "This part cannot be installed at the workbench."],
	"assembly_slot_missing": ["Сборочный слот не найден.", "Assembly slot was not found."],
	"component_not_over_slot": ["Деталь не над слотом %s.", "Part is not over the %s slot."],
	"inventory_missing": ["Деталь отсутствует в инвентаре.", "Part is not in the inventory."],
	"component_installed": ["Установлено на сборочный стол: %s", "Placed on the workbench: %s"],
	"thermal_paste_already_applied": ["Термопаста уже нанесена.", "Thermal paste has already been applied."],
	"install_cpu_cooler_first": ["Сначала установите процессор и кулер.", "Install the processor and cooler first."],
	"thermal_paste_empty": ["Термопаста закончилась.", "No thermal paste remaining."],
	"thermal_paste_applied": ["Термопаста нанесена ровным слоем.", "Thermal paste applied evenly."],
	"fasteners_already_installed": ["Все крепёжные фиксаторы установлены.", "All chassis fasteners are installed."],
	"chassis_fasteners_complete": ["Корпус собран и закреплён.", "Chassis assembled and secured."],
	"fastener_progress": ["Закреплён фиксатор %s из 8.", "Fastener %s of 8 installed."],
	"rack_install_incompatible": ["Сервер нельзя установить: ", "Server cannot be installed: "],
	"rack_units_full": ["В стойке недостаточно свободных юнитов.", "Not enough rack units available."],
	"rack_power_limit": ["Лимит питания стойки превышен: %s / %s W.", "Rack power limit exceeded: %s / %s W."],
	"rack_connections_required": ["Перед установкой нужны силовой PDU и сетевой Fabric кабель.", "Connect the PDU power lead and Fabric network cable before installation."],
	"rack_server_installed": ["Сервер установлен в стойку на 2U.", "Server installed in the rack using 2U."],
	"component_wrong_slot": ["Выбранная деталь больше не подходит этому слоту.", "The selected part no longer fits this slot."],
	"inventory_return_failed": ["Не удалось вернуть деталь в инвентарь.", "Could not return the part to inventory."],
	"diagnostics_status": ["POST: %s  |  %s °C  |  Производительность: %s", "POST: %s  |  %s °C  |  Performance: %s"],
	"diagnostics_post_ok": ["НОРМА", "PASS"],
	"diagnostics_post_failed": ["ОШИБКА", "FAIL"],
	"diagnostics_handoff_required": ["Сначала запустите успешную диагностику.", "Run diagnostics successfully before handoff."],
	"diagnostics_report_title": ["Отчёт диагностики", "Diagnostics report"],
	"diagnostics_report": ["POST   %s\n\nТемпература   %s °C\nПотребление   %s W\nBenchmark   %s", "POST   %s\n\nTemperature   %s °C\nPower draw   %s W\nBenchmark   %s"],
	"diagnostics_cooling": ["\nОхлаждение   %s  /  %s W  /  +%s °C airflow", "\nCooling   %s  /  %s W  /  +%s °C airflow"],
	"diagnostics_details": ["\nВентиляторы   %s об/мин\nУзлы стойки   %s / 12\nЮниты   %s / %s\nМощность стойки   %s / %s W\nЛиния питания   %s\nFabric   %s (%s Мбит/с)", "\nFans   %s RPM\nRack nodes   %s / 12\nRack units   %s / %s\nRack power   %s / %s W\nPower link   %s\nFabric   %s (%s Mbps)"],
	"diagnostics_issues": ["\n\nПРОБЛЕМЫ\n— ", "\n\nISSUES\n— "],
	"diagnostics_passed": ["\n\nВсе проверки пройдены. Сервер готов к сдаче.", "\n\nAll checks passed. Server is ready for handoff."],
	"diagnostics_submit": ["Сдать заказ  /  SUBMIT CONTRACT", "Submit work order"],
	"return_to_assembly": ["Вернуться к сборке", "Return to assembly"],
	"close": ["Закрыть", "Close"],
	"cabling_title": ["Схема проводки / PDU и Fabric", "Cabling / PDU and Fabric"],
	"cabling_summary": ["Питание: %s  /  Сеть: %s  /  Активных линий: %s", "Power: %s  /  Network: %s  /  Active links: %s"],
	"connected": ["подключено", "connected"],
	"disconnected": ["нет", "disconnected"],
	"cabling_empty": ["Нет кабелей в инвентаре. Купите C13/C19 или сетевой кабель в каталоге поставщика.", "No cables in inventory. Buy a C13/C19 power or network cable from the supplier."],
	"cable_to_pdu": ["К PDU", "To PDU"],
	"cable_to_switch": ["К Switch", "To Switch"],
	"remove_cable": ["Снять", "Disconnect"],
	"connector_diagnostics": ["ДИАГНОСТИКА РАЗЪЁМОВ", "TEST CABLING"],
	"cable_routed": ["Прокладка выполнена: %s -> %s", "Cable routed: %s -> %s"],
	"cable_removed": ["Провод снят и возвращён в инвентарь.", "Cable removed and returned to inventory."],
	"cable_invalid_endpoints": ["Выберите разные начальную и конечную точки.", "Choose two distinct cable endpoints."],
	"cable_unknown": ["Выбранный кабель не найден.", "The selected cable was not found."],
	"cable_not_a_cable": ["Выбранный компонент не является кабелем.", "The selected component is not a cable."],
	"cable_unsupported_type": ["Тип кабеля не поддерживается: %s.", "Unsupported cable type: %s."],
	"cable_wrong_type": ["Тип кабеля не подходит для выбранных разъёмов.", "Cable type does not match these endpoints."],
	"cable_invalid_length": ["У кабеля указана недопустимая длина.", "Cable has an invalid length."],
	"cable_not_in_inventory": ["Этого кабеля нет в инвентаре.", "Cable is not in inventory."],
	"save_success": ["Сохранение успешно.", "Game saved."],
	"save_failed": ["Не удалось сохранить игру.", "Could not save the game."],
	"load_success": ["Загрузка успешна.", "Game loaded."],
	"load_failed": ["Сейв не найден или его нельзя загрузить.", "Save not found or could not be loaded."],
	"save_button": ["Сохранить", "Save"],
	"load_button": ["Загрузить", "Load"],
	"hud_level": ["УР.%s  /  XP %s/500  /  РЕП %s", "LV.%s  /  XP %s/500  /  REP %s"],
	"hud_rank": ["РАНГ КЛИЕНТОВ: %s", "CLIENT TIER: %s"],
	"client_rank_status": ["Статус клиентов: %s  /  Репутация %s", "Client standing: %s  /  Reputation %s"],
	"client_rank_next": ["До ранга «%s» осталось %s репутации.", "%s reputation until %s rank."],
	"client_rank_max": ["Достигнут высший ранг клиентов.", "Highest client tier reached."],
	"hud_parts": ["ДЕТАЛИ %s", "PARTS %s"],
	"power_missing": ["ОТСУТСТВУЕТ", "MISSING"],
	"power_ok": ["НОРМА", "OK"],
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
	"shop_licenses": ["ЛИЦЕНЗИИ ПОСТАВЩИКА", "SUPPLIER LICENSES"],
	"licenses_title": ["ЛИЦЕНЗИИ И ДОПУСКИ", "LICENSES & CERTIFICATIONS"],
	"license_requirements": ["Требования: уровень %s / репутация %s", "Requirements: level %s / reputation %s"],
	"license_owned": ["ЛИЦЕНЗИЯ АКТИВНА", "LICENSE ACTIVE"],
	"license_buy": ["ПРИОБРЕСТИ  /  %s CR", "PURCHASE  /  %s CR"],
	"license_required": ["ОТКРЫТЬ ЛИЦЕНЗИЮ", "VIEW LICENSE"],
	"license_locked": ["НЕДОСТУПНО: нужны уровень, репутация и средства", "UNAVAILABLE: level, reputation, and funds required"],
	"license_purchased": ["Получен допуск: %s", "License acquired: %s"],
	"license_purchase_failed": ["Не удалось приобрести лицензию: проверьте требования и баланс.", "Could not purchase license: check requirements and balance."],
	"license_requires": ["Требуется допуск: %s", "Requires license: %s"],
	"license_back_to_shop": ["ВЕРНУТЬСЯ В КАТАЛОГ", "BACK TO CATALOG"],
	"shop_available": ["Доступно %s cr  /  Новые детали добавляются в инвентарь после покупки.", "%s cr available  /  New parts are added to your inventory after purchase."],
	"shop_search": ["Поиск по названию или характеристикам…", "Search name or specifications…"],
	"shop_all_categories": ["Все категории", "All categories"],
	"shop_results": ["Найдено: %s  /  показано: %s", "Found: %s  /  showing: %s"],
	"shop_empty": ["По этому запросу ничего не найдено.", "No parts match this search."],
	"shop_show_more": ["Показать ещё", "Show more"],
	"shop_buy": ["%s CR  /  КУПИТЬ", "%s CR  /  BUY"],
	"shop_market_price": ["Рынок сегодня: %s CR  /  База: %s CR", "Market today: %s CR  /  Base: %s CR"],
	"shop_in_stock": ["В инвентаре: %s", "In inventory: %s"],
	"condition_new": ["НОВОЕ", "NEW"],
	"condition_refurbished": ["ВОССТАНОВЛЕНО", "REFURBISHED"],
	"condition_used": ["Б/У", "USED"],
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
	"contract_rotation_hint": ["Новые предложения появятся через %s раб. дн.", "New offers arrive in %s workdays"],
	"order_locked": ["Откроется: уровень %s / репутация %s", "Unlocks at level %s / reputation %s"],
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
	"facility_cooling_summary": ["Охлаждение: %s  /  Потребление: %s W  /  Электричество в день: %s CR", "Cooling: %s  /  Draw: %s W  /  Daily electricity: %s CR"],
	"finance_receipt": ["Счёт за день: %s CR (аренда %s + электричество %s)", "Daily bill: %s CR (rent %s + electricity %s)"],
	"workday_insufficient_funds": ["Нужно %s CR на аренду и электричество. День и срок заказа не продвинуты.", "Need %s CR for rent and electricity. The day and contract deadline did not advance."],
	"req_cpu": ["CPU оценка %s+   /   RAM %s ГБ+   /   Диск %s ГБ+   /   Сеть %s Мбит/с+", "CPU score %s+   /   RAM %s GB+   /   Disk %s GB+   /   Network %s Mbps+"],
	"req_memory_bandwidth": ["\nПропускная способность памяти %s ГБ/с+", "\nMemory bandwidth %s GB/s+"],
	"req_accelerator": ["\nУскоритель HBM %s ГБ+   /   AI-производительность %s TFLOPS+", "\nAccelerator HBM %s GB+   /   AI compute %s TFLOPS+"],
	"contract_details": ["%s\nКлиент: %s\n\n%s\n\n%s\nЛимит питания %s Вт   /   Бюджет %s CR\nНаграда %s CR   /   XP %s   /   Репутация +%s   /   Срок %s дн.", "%s\nClient: %s\n\n%s\n\n%s\nPower cap %s W   /   Budget %s CR\nReward %s CR   /   XP %s   /   Reputation +%s   /   Due in %s days"],
	"diagnostics_title": ["СТОЙКА / диагностика", "RACK / diagnostics"],
	"diagnostics_explain": ["Установи сервер на рабочем столе и запусти POST и нагрузочный тест. После успешной проверки можно сдавать заказ в терминале.", "Place a server on the workbench and run POST and stress tests. Submit the order after it passes."],
	"cooling_mode_eco": ["ЭКОНОМ", "ECO"],
	"cooling_mode_balanced": ["ШТАТНЫЙ", "BALANCED"],
	"cooling_mode_boost": ["УСИЛЕННЫЙ", "BOOST"],
	"cooling_status": ["Охлаждение: %s  /  Поток воздуха: +%s °C  /  Потребление: %s W", "Cooling: %s  /  Airflow: +%s °C  /  Draw: %s W"],
	"cooling_cycle": ["ИЗМЕНИТЬ ОХЛАЖДЕНИЕ", "CHANGE COOLING"],
	"cooling_changed": ["Режим охлаждения: %s", "Cooling profile: %s"],
	"start_diagnostics": ["ЗАПУСТИТЬ ДИАГНОСТИКУ", "RUN DIAGNOSTICS"],
	"diag_no_build": ["Сборка сервера не задана.", "No server build was provided."],
	"diag_database_unavailable": ["Каталог компонентов недоступен.", "Component database is unavailable."],
	"diag_cpu_socket": ["Сокет процессора не совпадает с материнской платой.", "CPU socket does not match the motherboard."],
	"diag_cpu_pcie": ["Версия PCIe платы ниже возможностей процессора.", "Motherboard PCIe generation is below CPU capability."],
	"diag_cooler_socket": ["Кулер не совместим с сокетом платы.", "Cooler socket does not match the motherboard."],
	"diag_cooler_capacity": ["Мощности охлаждения недостаточно для процессора.", "Cooler capacity is below CPU thermal design power."],
	"diag_thermal_paste": ["Не нанесена термопаста.", "Thermal paste has not been applied."],
	"diag_fasteners": ["Не установлены все 8 крепёжных фиксаторов.", "All 8 chassis fasteners have not been installed."],
	"diag_ram_type": ["Тип памяти не совпадает с материнской платой.", "RAM type does not match the motherboard."],
	"diag_ram_capacity": ["Объём памяти превышает лимит платы.", "Installed memory exceeds motherboard capacity."],
	"diag_ecc": ["Для ECC-памяти нужна плата с поддержкой ECC.", "ECC memory requires an ECC-capable motherboard."],
	"diag_form_factor": ["Форм-фактор платы не подходит корпусу.", "Motherboard form factor does not fit the chassis."],
	"diag_gpu_pcie": ["Версия PCIe платы ниже требований ускорителя.", "Motherboard PCIe generation is below accelerator requirements."],
	"diag_no_order": ["Нет активного контракта.", "No active work order."],
	"diag_contract_not_accepted": ["Сначала примите контракт в терминале.", "Accept a work order at the terminal first."],
	"diag_invalid_deadline": ["У контракта некорректный срок.", "The work order has an invalid deadline."],
	"diag_cpu_slow": ["Производительности процессора недостаточно.", "CPU performance is too low."],
	"diag_ram_low": ["Недостаточно оперативной памяти.", "Insufficient RAM."],
	"diag_storage_low": ["Недостаточно места на накопителе.", "Insufficient storage."],
	"diag_network_slow": ["Скорость сетевой карты ниже требования.", "Network speed is insufficient."],
	"diag_memory_bandwidth": ["Недостаточна пропускная способность памяти.", "Memory bandwidth is insufficient."],
	"diag_gpu_required": ["Для контракта нужен вычислительный ускоритель.", "A compute accelerator is required."],
	"diag_gpu_memory": ["Недостаточно памяти ускорителя.", "Accelerator memory capacity is insufficient."],
	"diag_gpu_compute": ["Производительности ускорителя недостаточно.", "Accelerator compute performance is insufficient."],
	"diag_order_power": ["Сервер превышает лимит мощности контракта.", "Server exceeds the contract power budget."],
	"diag_rack_power": ["Превышена общая электрическая мощность стойки.", "Rack electrical capacity exceeded."],
	"diag_pdu_missing": ["Не подключён силовой кабель к PDU.", "Power connection to the PDU is missing."],
	"diag_fabric_bandwidth": ["Пропускной способности Fabric-линии недостаточно.", "Fabric link bandwidth is below the contract requirement."],
	"diag_missing_component": ["Не установлена обязательная деталь: %s.", "Required component is missing: %s."],
	"diag_unknown_component": ["Неизвестная деталь в слоте %s: %s.", "Unknown component in %s slot: %s."],
	"diag_wrong_component_type": ["Деталь %s не подходит для слота %s.", "Component %s has the wrong type for slot %s."],
	"diag_psu_capacity": ["Блок питания недостаточен: требуется %s W.", "PSU capacity is insufficient: %s W required."],
	"diag_thermal_limit": ["Температура выше лимита: %s.", "Thermal limit exceeded: %s."],
	"diag_thermal_limit_dynamic": ["Превышен тепловой лимит: %s °C > %s °C.", "Thermal limit exceeded: %s °C > %s °C."],
	"diag_thermal_limit_short": ["Температура превышает допустимый лимит.", "Temperature is above the allowed limit."],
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

func diagnostic_error(message: String) -> String:
	if message.contains("\n"):
		var localized_lines: Array[String] = []
		for line: String in message.split("\n", false):
			localized_lines.append(diagnostic_error(line))
		return "\n".join(localized_lines)
	if DIAGNOSTIC_ERROR_KEYS.has(message):
		return text(str(DIAGNOSTIC_ERROR_KEYS[message]))
	if message.begins_with("Unsupported cable type: "):
		return text("cable_unsupported_type") % message.trim_prefix("Unsupported cable type: ")
	if message.begins_with("Missing component: "):
		return text("diag_missing_component") % message.trim_prefix("Missing component: ")
	if message.begins_with("Unknown component in ") and message.contains(": "):
		var unknown_parts: PackedStringArray = message.trim_prefix("Unknown component in ").split(": ", false, 1)
		if unknown_parts.size() == 2:
			return text("diag_unknown_component") % [unknown_parts[0].trim_suffix(" slot"), unknown_parts[1]]
	if message.begins_with("Component type does not match ") and message.contains(" slot: "):
		var type_parts: PackedStringArray = message.trim_prefix("Component type does not match ").split(" slot: ", false, 1)
		if type_parts.size() == 2:
			return text("diag_wrong_component_type") % [type_parts[1], type_parts[0]]
	if message.begins_with("PSU capacity is insufficient: need "):
		return text("diag_psu_capacity") % message.trim_prefix("PSU capacity is insufficient: need ").trim_suffix(" W")
	if message.begins_with("Thermal limit exceeded: ") and message.contains(" > "):
		var thermal_parts: PackedStringArray = message.trim_prefix("Thermal limit exceeded: ").trim_suffix(" C").split(" C > ", false, 1)
		if thermal_parts.size() == 2:
			return text("diag_thermal_limit_dynamic") % [thermal_parts[0], thermal_parts[1]]
	if message == "Thermal limit exceeded":
		return text("diag_thermal_limit_short")
	return message

func cooling_mode_label(mode: int) -> String:
	match mode:
		0: return text("cooling_mode_eco")
		1: return text("cooling_mode_balanced")
		2: return text("cooling_mode_boost")
		_:
			push_error("Unsupported cooling mode: %s" % mode)
			return ""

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
