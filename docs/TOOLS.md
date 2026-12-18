# Инструменты

В репозиторий не добавляются бинарные файлы. Скачивайте их только с официальных страниц, проверяйте подпись или SHA-256 и фиксируйте использованную версию в локальной записи восстановления.

| Задача | Инструмент | Где применять |
| --- | --- | --- |
| SMART и модель | smartmontools / GSmartControl | Сначала, в режиме чтения |
| Создание образа с плохих секторов | GNU ddrescue | Предпочтительно из Linux/SystemRescue |
| Поиск разделов и файлов на образе | TestDisk / PhotoRec | Только на образе |
| Дополнительный анализ NTFS/exFAT/FAT | DMDE | Только на образе; проверить лицензию версии |
| Загрузка Linux-среды | SystemRescue | Для ddrescue и read-only работы |

Официальные страницы: [GNU ddrescue](https://www.gnu.org/software/ddrescue/),
[smartmontools](https://github.com/smartmontools/smartmontools/releases),
[TestDisk/PhotoRec](https://www.cgsecurity.org/wiki/TestDisk_Download),
[SystemRescue](https://www.system-rescue.org/Download/).

## Нельзя использовать первым шагом

- Windows `chkdsk /f` или `/r` на исходнике;
- «исправление» файловой системы;
- форматирование/инициализация;
- запись найденного раздела TestDisk на исходный диск;
- утилиты «ускорения» и дефрагментации.
