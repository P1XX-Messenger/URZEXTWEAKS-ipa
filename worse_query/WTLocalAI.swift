import Foundation

// MARK: - Local AI (offline answers about this app)

/// One thing the offline assistant knows. English is shown unless the
/// app language is Russian.
struct LocalAIEntry: Identifiable {
    let id: Int
    let question: String
    let questionRu: String
    let keywords: [String]
    let answer: String
    let answerRu: String

    func question(russian: Bool) -> String { russian ? questionRu : question }
    func answer(russian: Bool) -> String { russian ? answerRu : answer }
}

/// The offline knowledge base: no model, no network — questions are
/// matched against the keywords of every entry. It knows the app's own
/// menus and tools, not general iOS tinkering.
enum LocalAIBrain {
    static var suggestions: [LocalAIEntry] { Array(entries.prefix(6)) }

    /// The best matching entry for a typed question, if any.
    static func answer(to question: String) -> LocalAIEntry? {
        let text = question.lowercased()
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var best: (entry: LocalAIEntry, score: Int)?
        for entry in entries {
            var score = 0
            for keyword in entry.keywords where text.contains(keyword) {
                score += 1
            }
            if score > 0, score > (best?.score ?? 0) {
                best = (entry, score)
            }
        }
        return best?.entry
    }

    static let entries: [LocalAIEntry] = [
        LocalAIEntry(
            id: 1,
            question: "How do I turn on a tweak?",
            questionRu: "Как включить твик?",
            keywords: ["turn on", "apply", "enable", "включ", "примен"],
            answer: "Open the Tweaks tab, open a category or search for the tweak, flip its switch on, then tap Apply Tweaks at the bottom of the page. After applying, choose Respring or Restart Device.",
            answerRu: "Откройте вкладку Tweaks, выберите категорию или найдите твик, включите переключатель и нажмите Apply Tweaks внизу страницы. После применения выберите Respring или Restart Device."
        ),
        LocalAIEntry(
            id: 2,
            question: "Why is the Tweaks tab locked?",
            questionRu: "Почему вкладка Tweaks заблокирована?",
            keywords: ["locked", "unlock", "start tweaks", "заблок", "разблокир", "start tweaks"],
            answer: "The Tweaks tab unlocks after you turn on Start Tweaks Feature in the Menu tab. Tweaks only work on iOS 27.0 beta 1 through iOS 27.3 beta 1 — the escape they use is patched after that, so on newer iOS the tab stays locked.",
            answerRu: "Вкладка Tweaks открывается после включения Start Tweaks Feature на вкладке «Меню». Твики работают только на iOS 27.0 beta 1 – iOS 27.3 beta 1: на более новых версиях используемый ими эксплойт закрыт, поэтому вкладка остаётся заблокированной."
        ),
        LocalAIEntry(
            id: 3,
            question: "How do I undo all tweaks?",
            questionRu: "Как отменить все твики?",
            keywords: ["revert", "undo", "отмен", "вернуть всё", "сброс"],
            answer: "Tweaks tab → Revert Tweaks restores the MobileGestalt backup saved on the first launch. The change takes effect after a full restart.",
            answerRu: "Вкладка Tweaks → Revert Tweaks восстанавливает резервную копию MobileGestalt, сохранённую при первом запуске. Изменение вступит в силу после полной перезагрузки."
        ),
        LocalAIEntry(
            id: 4,
            question: "What is MobileGestalt?",
            questionRu: "Что такое MobileGestalt?",
            keywords: ["mobilegestalt", "gestalt", "cacheextra", "гештальт"],
            answer: "MobileGestalt is iOS's hidden settings plist. Tweaks here edit its CacheExtra values (for example to reveal hidden features) and the app backs up the original before the first change.",
            answerRu: "MobileGestalt — скрытый plist настроек iOS. Твики здесь меняют его значения CacheExtra (например, чтобы открыть скрытые функции), а приложение перед первым изменением сохраняет исходную копию."
        ),
        LocalAIEntry(
            id: 5,
            question: "PosterBoard says it is unavailable",
            questionRu: "PosterBoard пишет «недоступен»",
            keywords: ["posterboard", "unavailable", "container", "недоступ", "контейнер"],
            answer: "Open Menu → Wallpapers & icons → PosterBoard and tap Try Again. This build reads the container identity the way iOS 27.2 and newer store it, so the PosterBoard container is found again. If it still fails, make sure the app was signed with an App Group.",
            answerRu: "Откройте «Меню» → «Обои и значки» → PosterBoard и нажмите «Попробовать снова». В этой сборке идентификатор контейнера читается так, как его хранит iOS 27.2 и новее, поэтому контейнер PosterBoard снова находится. Если всё равно не выходит — проверьте, что приложение подписано с App Group."
        ),
        LocalAIEntry(
            id: 6,
            question: "How do I add a wallpaper?",
            questionRu: "Как добавить обои?",
            keywords: ["wallpaper", "tendies", "обои", "обоев", "заставк"],
            answer: "Menu → Wallpapers & icons → PosterBoard. Import a .tendies package or use Create Wallpaper with your own photo or video, then respring to see it in the wallpaper gallery. Photos made here get the depth effect: the subject iOS finds is placed in front of the Lock Screen clock.",
            answerRu: "Меню → «Обои и значки» → PosterBoard. Импортируйте пакет .tendies или создайте обои из своего фото/видео через Create Wallpaper, затем сделайте respring — обои появятся в галерее. Фото, созданные здесь, получают эффект глубины: найденный iOS объект оказывается поверх часов на экране блокировки."
        ),
        LocalAIEntry(
            id: 7,
            question: "How do I free up storage?",
            questionRu: "Как освободить память?",
            keywords: ["free", "space", "storage", "cache", "cleaner", "память", "место", "кэш", "очист"],
            answer: "Menu → Storage & cleanup. Cache Data Cleaner empties app cache folders, and Splash Ad Cache Lock locks the splash-ad caches so they stop filling up again.",
            answerRu: "Меню → «Память и очистка». Cache Data Cleaner очищает папки кэша приложений, а Splash Ad Cache Lock блокирует кэш рекламы на запуске, чтобы он снова не разрастался."
        ),
        LocalAIEntry(
            id: 8,
            question: "Where are my app files?",
            questionRu: "Где файлы приложений?",
            keywords: ["app data", "files", "container", "файл", "контейнер"],
            answer: "Menu → Files & Sharing → App Data. It lists every app container on the device; you can browse, edit text, plists and databases, and add files.",
            answerRu: "Меню → «Файлы и обмен» → App Data. Там список контейнеров всех приложений: можно смотреть, править текст, plist и базы данных, добавлять файлы."
        ),
        LocalAIEntry(
            id: 9,
            question: "How do backups work?",
            questionRu: "Как работают резервные копии?",
            keywords: ["backup", "snapshot", "резерв", "бэкап", "копи"],
            answer: "The Backup tab keeps snapshots of MobileGestalt: one is saved on first read, one automatically after Apply Tweaks, and you can make or restore a snapshot at any time — as a whole, per tweak or per key.",
            answerRu: "Вкладка «Резервная копия» хранит снимки MobileGestalt: один сохраняется при первом чтении, ещё один — автоматически после Apply Tweaks; снимок можно сделать или восстановить в любой момент — целиком, по твику или по ключу."
        ),
        LocalAIEntry(
            id: 10,
            question: "What is Save Vault?",
            questionRu: "Что такое Save Vault?",
            keywords: ["vault", "zip", "хранилищ", "сейв"],
            answer: "Menu → Files & Sharing → Save Vault stages app data into a ZIP vault so you can put it back later, for example after reinstalling an app.",
            answerRu: "Меню → «Файлы и обмен» → Save Vault сохраняет данные приложения в ZIP-хранилище, чтобы потом вернуть их — например, после переустановки приложения."
        ),
        LocalAIEntry(
            id: 11,
            question: "What is Pairing and Airlift?",
            questionRu: "Что такое Pairing и Airlift?",
            keywords: ["pairing", "airlift", "pair", "пейринг", "сопряж", "туннел"],
            answer: "Menu → Pairing & Airlift. Get Pairing File creates the pairing file on the iPhone itself; Airlift then writes wallpapers and passcode themes through the pairing + VPN tunnel, without the sandbox escape.",
            answerRu: "Меню → «Pairing и Airlift». Get Pairing File создаёт pairing-файл прямо на iPhone, а Airlift записывает обои и темы код-пароля через pairing-туннель и VPN, без песочницы."
        ),
        LocalAIEntry(
            id: 12,
            question: "How do I send files over Wi-Fi?",
            questionRu: "Как передать файлы по Wi-Fi?",
            keywords: ["wi-fi", "wifi", "sharing", "browser", "вайфай", "вай фай"],
            answer: "Menu → Files & Sharing → Wi-Fi File Sharing starts a small web server; open the address it shows in a browser on the computer to download and upload files from the app's folder.",
            answerRu: "Меню → «Файлы и обмен» → Wi-Fi File Sharing запускает мини-сервер: откройте показанный адрес в браузере на компьютере, чтобы скачивать и загружать файлы из папки приложения."
        ),
        LocalAIEntry(
            id: 13,
            question: "What does the iOS 18 Icon Pack do?",
            questionRu: "Что делает iOS 18 Icon Pack?",
            keywords: ["icon pack", "icon", "значк", "иконк"],
            answer: "Menu → Wallpapers & icons → iOS 18 Icon Pack adds iOS 18-style Home Screen bookmarks for the apps you pick. Your real apps stay installed; the bookmarks open them with the new icon.",
            answerRu: "Меню → «Обои и значки» → iOS 18 Icon Pack добавляет на домашний экран закладки в стиле iOS 18 для выбранных приложений. Сами приложения остаются на месте — закладки открывают их с новой иконкой."
        ),
        LocalAIEntry(
            id: 14,
            question: "What does Disable Thermal do?",
            questionRu: "Что делает Disable Thermal?",
            keywords: ["thermal", "throttl", "перегрев", "троттл", "нагрев"],
            answer: "Menu → System tweaks → Disable Thermal turns off thermal throttling so the device keeps full speed when it gets warm. Enable Thermal puts the original state back. Both are marked HIGH RISK — read the page before applying.",
            answerRu: "Меню → «Системные твики» → Disable Thermal отключает тепловой троттлинг, чтобы устройство не снижало скорость при нагреве. Enable Thermal возвращает исходное состояние. Оба помечены HIGH RISK — прочитайте страницу перед применением."
        ),
        LocalAIEntry(
            id: 15,
            question: "What does Disable Dynamic Island do?",
            questionRu: "Что делает Disable Dynamic Island?",
            keywords: ["dynamic island", "динамик"],
            answer: "Menu → System tweaks → Disable Dynamic Island hides the Dynamic Island. You can bring it back later with Enable Dynamic Island on the same page.",
            answerRu: "Меню → «Системные твики» → Disable Dynamic Island скрывает Dynamic Island. Вернуть его можно кнопкой Enable Dynamic Island на той же странице."
        ),
        LocalAIEntry(
            id: 16,
            question: "What does Disable OTA do?",
            questionRu: "Что делает Disable OTA?",
            keywords: ["ota", "update", "обновлен"],
            answer: "Menu → System tweaks → Disable OTA stops iOS from nagging you about new software updates.",
            answerRu: "Меню → «Системные твики» → Disable OTA отключает напоминания iOS о новых обновлениях."
        ),
        LocalAIEntry(
            id: 17,
            question: "How do I turn on Apple Intelligence?",
            questionRu: "Как включить Apple Intelligence?",
            keywords: ["apple intelligence", "siri", "интеллект", "сири"],
            answer: "Tweaks tab → Apple Intelligence. Turn on the tweak, set the Spoofing picker to a supported iPhone model if asked, then Apply, respring and restart. Siri AI also needs the manual cache patch described on its card.",
            answerRu: "Вкладка Tweaks → Apple Intelligence. Включите твик, при необходимости выберите в Spoofing поддерживаемую модель iPhone, затем Apply, respring и перезагрузка. Для Siri AI ещё нужен ручной патч кэша, описанный на карточке."
        ),
        LocalAIEntry(
            id: 18,
            question: "Why should I restart after applying?",
            questionRu: "Зачем перезагружать после применения?",
            keywords: ["restart", "respring", "reboot", "перезагруз", "перезапуск", "respring"],
            answer: "Some values are read only when SpringBoard or the system starts. Respring is enough for most tweaks; Apple Intelligence and restore actions need a full restart of the device.",
            answerRu: "Некоторые значения читаются только при запуске SpringBoard или системы. Для большинства твиков хватает respring; для Apple Intelligence и восстановления нужна полная перезагрузка устройства."
        ),
        LocalAIEntry(
            id: 19,
            question: "How do I change the language or the look?",
            questionRu: "Как поменять язык или оформление?",
            keywords: ["language", "sound", "mascot", "язык", "звук", "маскот", "оформлен"],
            answer: "The Language row is on the first card of the Menu tab. Sound Effects, Mascots and the Tweaks UI style live right under it in the Settings card.",
            answerRu: "Строка «Язык» — в первой карточке вкладки «Меню». Звуки, маскоты и стиль интерфейса Tweaks — сразу под ней, в карточке «Настройки»."
        ),
        LocalAIEntry(
            id: 20,
            question: "What do the diagnostics pages show?",
            questionRu: "Что показывают разделы диагностики?",
            keywords: ["battery", "jetsam", "crash", "diagnostic", "батаре", "диагност", "сбой", "падени"],
            answer: "Menu → Diagnostics: Battery & Thermal reads the battery health, cycle count and temperature history; Jetsam & Crash lists the reports iOS writes when it terminates or crashes an app; Configuration Profiles shows the profiles installed on the device.",
            answerRu: "Меню → «Диагностика»: Battery & Thermal показывает состояние батареи, число циклов и историю температуры; Jetsam & Crash — отчёты iOS о сбоях и нехватке памяти; Configuration Profiles — установленные на устройстве профили."
        ),
        LocalAIEntry(
            id: 21,
            question: "What is in the Developer section?",
            questionRu: "Что в разделе «Разработчик»?",
            keywords: ["sandbox", "escape", "enumeration", "developer", "песочниц", "разработчик"],
            answer: "Menu → Developer holds the low-level tools the app itself runs on: Sandbox Escape grants access to one path, Path Enumeration lists folders by inode (pathleak), and App Group sets the group identifier used for signing.",
            answerRu: "Меню → «Разработчик» — низкоуровневые инструменты, на которых работает само приложение: Sandbox Escape выдаёт доступ к одному пути, Path Enumeration перечисляет папки по inode (pathleak), App Group задаёт идентификатор группы для подписи."
        ),
        LocalAIEntry(
            id: 22,
            question: "Why does the app say unsupported iOS?",
            questionRu: "Почему приложение пишет «неподдерживаемая iOS»?",
            keywords: ["unsupported", "not supported", "поддержк", "не поддерж", "неподдерж"],
            answer: "The app checks the exact iOS build at launch and only runs on the builds listed in License & Credits. If your build is not on the list, the Unsupported screen explains which ones are supported.",
            answerRu: "Приложение проверяет точную сборку iOS при запуске и работает только на сборках из списка в License & Credits. Если вашей сборки там нет, экран Unsupported покажет поддерживаемые."
        ),
        LocalAIEntry(
            id: 23,
            question: "How do I turn off Liquid Glass everywhere?",
            questionRu: "Как полностью отключить Liquid Glass?",
            keywords: ["liquid glass", "glass", "solarium", "refraction", "стекл", "жидк", "прозрачност"],
            answer: "Menu → Appearance → Liquid Glass. Tap Turn off Liquid Glass everywhere: it writes the glass flags and turns the Solarium feature flags off, so glass elements fall back to the classic look. The switch Solid grey backgrounds (Reduce Transparency) additionally makes every material opaque grey. Respring or restart to apply. Restore Liquid Glass puts the previous settings back.",
            answerRu: "Меню → «Оформление» → Liquid Glass. Нажмите «Отключить Liquid Glass везде»: запишутся флаги стекла и отключатся feature-флаги Solarium, так что стеклянные элементы вернутся к классическому виду. Переключатель «Сплошной серый фон (Уменьшение прозрачности)» дополнительно делает все материалы непрозрачно-серыми. Для применения сделайте respring или перезагрузку. «Вернуть Liquid Glass» возвращает прежние настройки."
        ),
        LocalAIEntry(
            id: 24,
            question: "How do I make animations faster?",
            questionRu: "Как ускорить анимации?",
            keywords: ["animation", "animations", "faster", "speed", "reduce motion", "анимац", "быстр", "уменьшение движения"],
            answer: "Menu → SpringBoard & Status Bar → Animation Speed. Pick Normal, 2×, 4× or Almost instant, optionally turn Reduce Motion on, tap Apply and respring. It writes UIAnimationDragCoefficient to the global preferences and ReduceMotionEnabled to the accessibility preferences.",
            answerRu: "Меню → «SpringBoard и строка состояния» → «Скорость анимаций». Выберите Обычная, 2×, 4× или «Почти мгновенно», при желании включите «Уменьшение движения», нажмите «Применить» и сделайте respring. Приложение пишет UIAnimationDragCoefficient в глобальные настройки, а ReduceMotionEnabled — в настройки «Универсального доступа»."
        ),
        LocalAIEntry(
            id: 25,
            question: "Where are the SpringBoard and status bar tweaks?",
            questionRu: "Где твики SpringBoard и строки состояния?",
            keywords: ["springboard", "status bar", "build", "rssi", "parallax", "metal hud", "строка состояния", "спрингборд", "параллакс"],
            answer: "Menu → SpringBoard & Status Bar → SpringBoard Tweaks. There are switches for the build number in the status bar, numeric signal strength, low-battery alerts, breadcrumbs, parallax, icon fly-in, the Clock icon second hand, Metal HUD and Accessory Developer Mode. Each writes its flag to the global preferences — tap Apply and respring.",
            answerRu: "Меню → «SpringBoard и строка состояния» → «Твики SpringBoard». Там переключатели: номер сборки в строке состояния, цифровой уровень сигнала, предупреждения о низком заряде, ссылка «назад», параллакс, влёт иконок, секундная стрелка на иконке часов, Metal HUD и режим разработчика для аксессуаров. Каждый пишет свой флаг в глобальные настройки — нажмите «Применить» и сделайте respring."
        ),
        LocalAIEntry(
            id: 26,
            question: "How do I change the screen resolution?",
            questionRu: "Как изменить разрешение экрана?",
            keywords: ["resolution", "canvas", "screen size", "разрешени", "масштаб"],
            answer: "Menu → System tweaks → Custom Resolution. Pick a preset (85–110%) or enter a width and height, tap Apply and respring. It writes canvas_width and canvas_height into com.apple.iokit.IOMobileGraphicsFamily.plist; Restore Default puts the native canvas back.",
            answerRu: "Меню → «Системные твики» → «Своё разрешение». Выберите пресет (85–110%) или введите ширину и высоту, нажмите «Применить» и сделайте respring. Приложение пишет canvas_width и canvas_height в com.apple.iokit.IOMobileGraphicsFamily.plist; «Вернуть по умолчанию» возвращает родной холст."
        ),
        LocalAIEntry(
            id: 27,
            question: "How do I save battery by disabling daemons?",
            questionRu: "Как сэкономить батарею, отключив демонов?",
            keywords: ["daemon", "daemons", "optimizer", "демон", "батаре", "эконом"],
            answer: "Menu → System tweaks → Daemons / Battery Optimizer. Search or scroll the daemon list, tick what you want to disable (Suggested picks safe analytics and diagnostics daemons), then apply through partial restore. It writes disabled.plist together with Thermal and OTA. Restart the iPhone afterwards.",
            answerRu: "Меню → «Системные твики» → «Демоны / оптимизация батареи». Найдите или пролистайте список демонов, отметьте нужные («Рекомендуемые» выбирает безопасные аналитику и диагностику) и примените через partial restore. Выбор пишется в disabled.plist вместе с Thermal и OTA. После — перезагрузка iPhone."
        ),
        LocalAIEntry(
            id: 28,
            question: "How do I bring the Dynamic Island back?",
            questionRu: "Как вернуть Dynamic Island?",
            keywords: ["dynamic island", "enable dynamic", "thermal backup", "динамик", "остров", "вернуть"],
            answer: "Menu → System tweaks → Enable Dynamic Island (partial restore). It sets SBSuppressDynamicIslandCompletely to false, so the island comes back after Disable Dynamic Island. If you reinstalled the app, import your Thermal backup file in the Disable Thermal page first.",
            answerRu: "Меню → «Системные твики» → «Включить Dynamic Island» (partial restore). Ставит SBSuppressDynamicIslandCompletely в false, и остров возвращается после «Отключить Dynamic Island». Если переустанавливали приложение, сначала импортируйте файл бэкапа Thermal на странице «Отключить Thermal»."
        ),
    ]
}
