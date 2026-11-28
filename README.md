# SysPulse

Учебная утилита Go для вывода сведений из /proc и диагностики Linux. Версия определяется константой в main.go.

Workflow ветки release выполняет сборку Go 1.21.13 для Linux amd64, упаковку dpkg-deb, загрузку пакета в Nexus и его установку в новом контейнере Ubuntu 22.04. Для запуска нужен изолированный Windows runner с меткой practice5-syspulse, Docker Desktop в режиме Linux containers и PowerShell 7 в PATH runner.

Для запуска Nexus используется nexus/compose.yml. Hosted APT syspulse настраивается для stable с разрешением повторной загрузки. Nexus генерирует компонент main и подписывает метаданные. Публичный ключ находится в nexus/syspulse.gpg. Закрытый ключ хранится отдельно.

GitHub Actions получает адрес хоста 127.0.0.1:8081, имя и пароль deployer из NEXUS_HOST, NEXUS_USER и NEXUS_PASSWORD. Верификатор обращается к practice5-nexus по внутренней сети practice5-network. Для проверки подписи apt использует signed-by, а для чтения — отдельный файл auth.conf внутри одноразового контейнера.

При публикации проверяются HTTP-статус, метаданные APT и SHA-256 скачанного из Nexus пакета. Установка закреплена за версией, извлечённой из main.go. Workflow сохраняет .deb как syspulse-deb на семь дней.
