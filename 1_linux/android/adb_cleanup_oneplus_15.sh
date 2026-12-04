# ==============================================================================
# OnePlus 15 (OxygenOS 16 / Android 16) — очистка bloatware и оптимизация (04.12.2026)
# ==============================================================================

# 1. Предварительная проверка устройства, памяти и активных пакетов
adb devices
adb shell dumpsys meminfo | grep -E "Total RAM|Free RAM|Used RAM"
adb shell pm list packages -e

# 2. Удаление системного хлама для текущего пользователя (--user 0)
# Примечание: восстановить любой пакет можно командой:
# adb shell cmd package install-existing <package_name>

# Телеметрия, аналитика и сбор логов OPlus / ColorOS / HeyTap / Qualcomm
adb shell pm uninstall -k --user 0 com.oplus.olc
adb shell pm uninstall -k --user 0 com.oplus.logkit
adb shell pm uninstall -k --user 0 com.oplus.statistics.rom
adb shell pm uninstall -k --user 0 com.oplus.onetrace
adb shell pm uninstall -k --user 0 com.oplus.qualityprotect
adb shell pm uninstall -k --user 0 com.oplus.powermonitor
adb shell pm uninstall -k --user 0 com.oplus.postmanservice
adb shell pm uninstall -k --user 0 com.oplus.gleanerservice
adb shell pm uninstall -k --user 0 com.heytap.mcs
adb shell pm uninstall -k --user 0 com.heytap.htms
adb shell pm uninstall -k --user 0 com.qualcomm.qti.devicestatisticsservice

# Системные заглушки Meta / Facebook (вшиты в прошивку)
adb shell pm uninstall -k --user 0 com.facebook.appmanager
adb shell pm uninstall -k --user 0 com.facebook.services

# Предустановленные службы интеграции Microsoft (Связь с Windows)
adb shell pm uninstall -k --user 0 com.microsoft.deviceintegrationservice
adb shell pm uninstall -k --user 0 com.microsoftsdk.crossdeviceservicebroker

# Автоустановщики, закладки партнеров, справочники и витрины
adb shell pm uninstall -k --user 0 android.autoinstalls.config.oneplus
adb shell pm uninstall -k --user 0 com.android.providers.partnerbookmarks
adb shell pm uninstall -k --user 0 com.oplus.apprecover
adb shell pm uninstall -k --user 0 com.oplus.upgradeguide
adb shell pm uninstall -k --user 0 com.coloros.operationManual
adb shell pm uninstall -k --user 0 com.coloros.activation
adb shell pm uninstall -k --user 0 com.oplus.stdid

# Корпоративные функции (MDM) и стандартные службы печати
adb shell pm uninstall -k --user 0 com.android.managedprovisioning
adb shell pm uninstall -k --user 0 com.google.android.apps.work.clouddpc
adb shell pm uninstall -k --user 0 com.google.android.printservice.recommendation
adb shell pm uninstall -k --user 0 com.android.bips
adb shell pm uninstall -k --user 0 com.android.printspooler

# Фоновые службы и ИИ-ассистенты OxygenOS (кроме com.oplus.aiwriter)
adb shell pm uninstall -k --user 0 com.coloros.smartsidebar
adb shell pm uninstall -k --user 0 com.coloros.floatassistant
adb shell pm uninstall -k --user 0 com.coloros.ocrscanner
adb shell pm uninstall -k --user 0 com.oplus.deepthinker
adb shell pm uninstall -k --user 0 com.oplus.aimemory
adb shell pm uninstall -k --user 0 com.oplus.aicall
adb shell pm uninstall -k --user 0 com.oplus.appsense
adb shell pm uninstall -k --user 0 com.oplus.metis
adb shell pm uninstall -k --user 0 com.oplus.omoji
adb shell pm uninstall -k --user 0 com.oplus.riderMode
adb shell pm uninstall -k --user 0 com.coloros.scenemode

# Ненужные службы и телеметрия Google (Files by Google оставлен)
adb shell pm uninstall -k --user 0 com.google.android.apps.wellbeing
adb shell pm uninstall -k --user 0 com.google.android.feedback
adb shell pm uninstall -k --user 0 com.google.android.marvin.talkback
adb shell pm uninstall -k --user 0 com.google.android.adservices.api
adb shell pm uninstall -k --user 0 com.google.mainline.adservices
adb shell pm uninstall -k --user 0 com.google.mainline.telemetry
adb shell pm uninstall -k --user 0 com.google.android.ondevicepersonalization.services
adb shell pm uninstall -k --user 0 com.google.android.apps.fitness
adb shell pm uninstall -k --user 0 com.google.android.healthconnect.controller

# 3. Принудительная компиляция ART (на Snapdragon 8 Elite Gen 5 занимает 2-4 минуты)
adb shell cmd package bg-dexopt-job

# 4. Перезагрузка и финальный замер ОЗУ
adb reboot
adb wait-for-device
adb shell dumpsys meminfo | grep -E "Total RAM|Free RAM|Used RAM"