# ==============================================================================
# Sony Xperia 10 IV (pdx225) — очистка bloatware и оптимизация (03.12.2026)
# ==============================================================================

# 1. Предварительная проверка устройства, памяти и активных пакетов
adb devices
adb shell dumpsys meminfo | grep -E "Total RAM|Free RAM|Used RAM"
adb shell pm list packages -e
# adb shell dumpsys meminfo -s

# 2. Удаление системного хлама для текущего пользователя (--user 0)
# Примечание: восстановить любой пакет можно командой:
# adb shell cmd package install-existing <package_name>

# Заглушки Facebook (вшиты в прошивку Sony)
adb shell pm uninstall -k --user 0 com.facebook.appmanager
adb shell pm uninstall -k --user 0 com.facebook.system

# Телеметрия, аналитика и сбор логов Sony / Qualcomm
adb shell pm uninstall -k --user 0 com.sonyericsson.idd.agent
adb shell pm uninstall -k --user 0 com.sonymobile.btidd
adb shell pm uninstall -k --user 0 com.sonymobile.gotaidd.service
adb shell pm uninstall -k --user 0 com.sonyericsson.crashmonitor
adb shell pm uninstall -k --user 0 com.sonyericsson.devicemonitor
adb shell pm uninstall -k --user 0 com.sonyericsson.psm.sysmonservice
adb shell pm uninstall -k --user 0 com.qualcomm.qti.devicestatisticsservice
adb shell pm uninstall -k --user 0 com.qti.qualcomm.deviceinfo

# Демо-режим, справка, закладки операторов и автоустановщики
adb shell pm uninstall -k --user 0 com.sonymobile.retaildemo
adb shell pm uninstall -k --user 0 com.sonymobile.infoapp
adb shell pm uninstall -k --user 0 com.sonymobile.support
adb shell pm uninstall -k --user 0 com.sonymobile.datadisclaimer
adb shell pm uninstall -k --user 0 android.autoinstalls.config.sony.xperia
adb shell pm uninstall -k --user 0 com.sonymobile.updatecenter.config.autoinstall
adb shell pm uninstall -k --user 0 com.android.providers.partnerbookmarks
adb shell pm uninstall -k --user 0 com.android.partnerbrowsercustomizations.chromeHomepage

# Фоновые службы Sony (Side Sense, предсказания, сетевой движок — освобождают ~200 МБ ОЗУ)
adb shell pm uninstall -k --user 0 com.sonymobile.sidesenseapp
adb shell pm uninstall -k --user 0 com.sonymobile.sidesenseapp.monitor
adb shell pm uninstall -k --user 0 com.sonymobile.appprediction
adb shell pm uninstall -k --user 0 com.sonymobile.smartnetworkengine
adb shell pm uninstall -k --user 0 com.sonymobile.smartnetworkengine.ext
adb shell pm uninstall -k --user 0 com.sonymobile.swiqisystemservice

# Корпоративные функции (MDM), службы печати и облачные заглушки Sony
adb shell pm uninstall -k --user 0 com.sonymobile.enterprise
adb shell pm uninstall -k --user 0 com.sonymobile.enterprise.service
adb shell pm uninstall -k --user 0 com.android.managedprovisioning
adb shell pm uninstall -k --user 0 com.google.android.printservice.recommendation
adb shell pm uninstall -k --user 0 com.android.bips
adb shell pm uninstall -k --user 0 com.android.printspooler
adb shell pm uninstall -k --user 0 com.sonymobile.dropbox.system

# Нерабочая заглушка FM-радио (в глобальной прошивке без японского региона крашится из-за отсутствия HAL)
adb shell pm uninstall -k --user 0 com.sonyericsson.fmradio

# Ненужные службы и телеметрия Google
adb shell pm uninstall -k --user 0 com.google.android.apps.wellbeing
adb shell pm uninstall -k --user 0 com.google.android.feedback
adb shell pm uninstall -k --user 0 com.google.android.marvin.talkback
adb shell pm uninstall -k --user 0 com.google.ar.core
adb shell pm uninstall -k --user 0 com.google.android.adservices.api
adb shell pm uninstall -k --user 0 com.google.mainline.adservices
adb shell pm uninstall -k --user 0 com.google.mainline.telemetry
adb shell pm uninstall -k --user 0 com.google.android.ondevicepersonalization.services

# Опционально: приложение Google (лента Discover/поиск) и Android Auto (экономия ~160 МБ ОЗУ)
adb shell pm uninstall -k --user 0 com.google.android.googlequicksearchbox
adb shell pm uninstall -k --user 0 com.google.android.projection.gearhead

# 3. Принудительная компиляция ART (занимает 10-20 минут на Snapdragon 695)
adb shell cmd package bg-dexopt-job
# Проверить процесс в соседнем окне: adb shell top -n 1 | grep dex2oat
# Прервать при необходимости: adb shell cmd package bg-dexopt-job --cancel

# 4. Перезагрузка и финальный замер ОЗУ
adb reboot
adb wait-for-device
adb shell dumpsys meminfo | grep -E "Total RAM|Free RAM|Used RAM"
