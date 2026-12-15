# NetMeter 1.1.7

## English

- Fixed a resource leak during continuous CPU and memory monitoring.
- Network history now stays intact when you switch between automatic and manual monitoring of the same interface.
- Traffic totals stay cleared after a reset. The menu bar tooltip updates immediately.
- Disconnected ports show as offline. A physical port with only a local IPv6 address remains available for manual monitoring.
- Resource graphs show gaps for missing samples. If a counter resets, the other direction stays visible on network and disk graphs.
- Graph windows that have moved apart no longer drag each other along. Windows reopen on the display that contained most of the window.
- Improved diagnostics after launch and wake.

Requires macOS 13 or later. Universal for Apple Silicon and Intel.

## Русский

- Устранена утечка системных ресурсов при длительном мониторинге процессора и памяти.
- История трафика сохраняется при переключении между «Авто» и ручным выбором того же интерфейса.
- После сброса итогов прежние данные больше не возвращаются. Подсказка в строке меню обновляется сразу.
- Для отключённого порта отображается «Нет подключения». Физический порт только с локальным адресом IPv6 можно выбрать вручную.
- Пропуски измерений видны на графиках. При сбросе одного счётчика на графиках сети и диска сохраняются данные второго направления.
- Разошедшиеся окна больше не тянут друг друга при перемещении. При восстановлении выбирается экран, на котором была бо́льшая часть окна.
- Улучшена диагностика при запуске и после выхода из сна.

Требуется macOS 13 или новее. Общая сборка для Apple Silicon и Intel.
