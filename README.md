<p align="center">
  <img src="https://img.shields.io/badge/mode-read--only-1f6feb?style=for-the-badge" alt="Read-only mode">
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11-0078d4?style=for-the-badge" alt="Windows 10 and 11">
  <img src="https://img.shields.io/badge/license-not%20yet%20specified-lightgrey?style=for-the-badge" alt="License not yet specified">
</p>

# HDD Recovery Kit

**Безопасный первый шаг для SATA HDD с бывшей Windows-разметкой.** Проект помогает понять состояние диска, не записывая в него, а затем выбрать правильный путь: создать образ, восстанавливать файлы из копии или безопасно остановиться.

> [!CAUTION]
> Исходный диск нельзя форматировать, инициализировать, «исправлять» через `chkdsk`, дефрагментировать или использовать как место для сохранения файлов. Сначала — образ, потом любые эксперименты только с его копией.

## Быстрый старт

1. **Подключите один диск.** Для 3,5″ нужен адаптер с внешними 12 В: USB-кабель с дополнительным питанием даёт только 5 В и его недостаточно.
2. Запустите [`Run-Disk-Triage.bat`](Run-Disk-Triage.bat) двойным щелчком.
3. Выберите номер диска, сверяя модель и размер, затем введите защитное подтверждение.
4. Сохраните результат локально и действуйте по рекомендации. Каталог `evidence/` намеренно не попадает в Git.

Никаких Python, Java или установщика не требуется: запускатель использует PowerShell 7, а если его нет — встроенный Windows PowerShell 5.1.

## Что делает утилита

| Режим | Время | Что проверяет | Чего **не делает** |
| --- | ---: | --- | --- |
| `List` | секунды | Модель, размер, шина, статус Windows | Не выбирает диск и не пишет отчёт |
| `Quick` | до ~2 минут | Разметку, тома и SMART при наличии `smartctl` | Не читает поверхность, не запускает ремонт |
| `Deep` | до ~5 минут | Расширенный отчёт по тем же read-only данным | Не делает поверхностный скан и не изменяет диск |

`smartctl` из [smartmontools](https://github.com/smartmontools/smartmontools/releases) необязателен. Если USB-SATA-переходник передаёт SMART, отчёт добавит его; если нет, утилита продолжит работу и прямо укажет это в отчёте.

## Как принимается решение

Эта схема показывает единственный безопасный маршрут: оригинал никогда не является объектом ремонта или местом сохранения результата.

```mermaid
flowchart LR
  accTitle: Safe HDD recovery decision flow
  accDescr: A source disk is checked read-only. Physical symptoms lead to stopping or imaging with ddrescue. A stable disk is still imaged before logical recovery. Recovery tools work only with the image.

  classDef source fill:#90caf9,stroke:#1565c0,color:#0d47a1
  classDef check fill:#81c784,stroke:#2e7d32,color:#1b5e20
  classDef decision fill:#ffcc80,stroke:#ef6c00,color:#bf360c
  classDef danger fill:#ef9a9a,stroke:#c62828,color:#7f0000
  classDef image fill:#b39ddb,stroke:#5e35b1,color:#311b92
  classDef recovery fill:#80deea,stroke:#00838f,color:#004d40

  Source["Исходный HDD"]:::source
  Triage["Read-only triage"]:::check
  Alert{"Есть физические ошибки или диск нестабилен?"}:::decision
  Stop["Остановить питание и обратиться в лабораторию"]:::danger
  Image["Создать образ GNU ddrescue"]:::image
  Recover["TestDisk / PhotoRec / DMDE только на образе"]:::recovery

  Source --> Triage
  Triage --> Alert
  Alert -->|Да: щелчки, I/O errors, отключения| Stop
  Alert -->|Нет или неясно| Image
  Image --> Recover
```

Полный исходник схемы: [`docs/recovery-decision-flow.mmd`](docs/recovery-decision-flow.mmd).

## Когда остановиться

Не продолжайте самостоятельное восстановление, если диск щёлкает, скрипит, пахнет гарью, определяется с нулевым размером или исчезает во время чтения. Повторные попытки могут уменьшить шанс профессионального восстановления.

Если данные точно не нужны, форматирование возможно **только после отдельного явного решения владельца**. Эта утилита никогда не форматирует диск сама.

## Инструменты для следующего этапа

| Задача | Инструмент | Правило |
| --- | --- | --- |
| Образ с повреждённого носителя | [GNU ddrescue](https://www.gnu.org/software/ddrescue/) через [SystemRescue](https://www.system-rescue.org/Download/) | Образ и mapfile — на другой диск |
| Поиск разделов и файлов | [TestDisk / PhotoRec](https://www.cgsecurity.org/wiki/TestDisk_Download) | Работать с образом, не с оригиналом |
| Дополнительный анализ файловых систем | DMDE | Проверить лицензию и сохранять данные на третий диск |

Перед созданием загрузочной флешки SystemRescue сверяйте опубликованный проектом SHA-256 или подпись ISO.

## Структура

```text
Run-Disk-Triage.bat              # запускатель для Windows
scripts/Invoke-DiskTriage.ps1   # read-only диагностика
docs/SAFE_WORKFLOW_RU.md         # подробный порядок действий
docs/TOOLS.md                    # официальные источники утилит
docs/recovery-decision-flow.mmd  # схема принятия решения
```

## Конфиденциальность

Не публикуйте образ диска, SMART-логи с серийными номерами, логи triage, списки файлов, фотографии личных данных или восстановленные файлы. Для этого в `.gitignore` уже есть защита `evidence/`, `recovered/`, `*.img`, `*.raw`, `*.map` и `*.log`.

---

**Важно:** результат `Quick` или `Deep` — это triage, а не гарантия исправности. При ценных данных безопасная стратегия всегда одна: выключить подозрительный диск, создать образ и восстанавливать только из копии.
