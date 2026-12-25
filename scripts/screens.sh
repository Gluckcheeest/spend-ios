#!/bin/bash
# Снимки ключевых экранов на симуляторе с демо-данными. Результат — в папке shots/.
set -euo pipefail

UDID=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
data=json.load(sys.stdin)["devices"]
best=None
for rt,devs in data.items():
    if "iOS" not in rt: continue
    ver=tuple(int(x) for x in rt.split("iOS-")[-1].split("-") if x.isdigit())
    for d in devs:
        n=d["name"]
        if n.startswith("iPhone") and "Pro" in n and "Max" not in n:
            key=(ver,n)
            if best is None or key>best[0]: best=(key,d["udid"])
print(best[1] if best else "")
')
[ -z "$UDID" ] && UDID=$(xcrun simctl list devices available | grep -m1 -oE "iPhone[^(]*\(([A-F0-9-]+)\)" | grep -oE "[A-F0-9-]{36}")
echo "Simulator: $UDID"
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b

xcodebuild -project Spend.xcodeproj -scheme Spend -destination "id=$UDID" \
  -derivedDataPath dd CODE_SIGNING_ALLOWED=NO build -quiet
APP=$(find dd/Build/Products -maxdepth 2 -name "Spend.app" | head -1)
xcrun simctl install "$UDID" "$APP"
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl ui "$UDID" appearance dark || true

mkdir -p shots
# Повышенный контраст: системная настройка симулятора, включается на время одного кадра.
shot_contrast() {
  xcrun simctl ui "$UDID" increase_contrast enabled 2>/dev/null || true
  shot "$@"
  xcrun simctl ui "$UDID" increase_contrast disabled 2>/dev/null || true
}

# Короткое видео: проверка анимаций (полёт траты, кольцо, счётчик).
video() {
  local name=$1; shift
  if [ -n "${ONLY:-}" ] && ! echo "$name" | grep -Eq "$ONLY"; then return 0; fi
  xcrun simctl terminate "$UDID" com.gluckcheeest.spend 2>/dev/null || true
  xcrun simctl io "$UDID" recordVideo --codec h264 --force "shots/$L-$name.mp4" >/dev/null 2>&1 &
  local rec=$!
  sleep 1
  xcrun simctl launch "$UDID" com.gluckcheeest.spend -AppleLanguages "($L)" -AppleLocale "$LOC" "$@" >/dev/null
  sleep "${VWAIT:-11}"
  kill -INT $rec 2>/dev/null
  # Запись иногда не завершается сама — не ждём её вечно (иначе весь прогон упирается в таймаут).
  for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 $rec 2>/dev/null || break; sleep 1; done
  kill -9 $rec 2>/dev/null || true
  wait $rec 2>/dev/null || true
  echo "✓ $L-$name.mp4"
}

shot() {
  local name=$1; shift
  if [ -n "${ONLY:-}" ] && ! echo "$name" | grep -Eq "$ONLY"; then return 0; fi
  xcrun simctl terminate "$UDID" com.gluckcheeest.spend 2>/dev/null || true
  xcrun simctl launch "$UDID" com.gluckcheeest.spend -AppleLanguages "($L)" -AppleLocale "$LOC" "$@" ${EXTRA:-} >/dev/null
  sleep "${WAIT:-7}"
  xcrun simctl io "$UDID" screenshot "shots/$L-${PREFIX:-}$name.png" >/dev/null
  echo "✓ $L-$name"
}

full() {
  shot v6-win -demo -win
  shot v7-form-account -demo -route hub:accounts -form account
  shot v7-form-goal -demo -route hub:goals -form goal
  shot g1-goal-new -demo -route hub:goals -form goalnew
  shot s1-scan-processing -demo -route scan -scan-processing
  shot u1-upcoming -demo -route upcoming
  shot u2-upcoming-month -demo -route upcoming -upcoming-month
  shot u3-upcoming-light -demo -light -route upcoming
  shot s2-scan-statement -demo -route scan -scan-statement
  shot s3-scan-statement-light -demo -light -route scan -scan-statement
  shot s4-plus-fan -demo -plus-fan
  shot g2-goal-detail -demo -route hub:goals -goal detail
  shot g3-goal-pad -demo -route hub:goals -goal pad
  shot g4-goal-reached -demo -route hub:goals -goal reached
  WAIT=9 shot g5-goal-celebrate -demo -route hub:goals -goal celebrate
  shot g6-goals-done -demo -route hub:goals -goal done
  shot g7-goal-new-light -demo -light -route hub:goals -form goalnew
  shot v7-form-debt -demo -route hub:debts -form debt
  shot v8-debts -demo -route hub:debts
  shot v8-goal-light -demo -light -route hub:goals -form goal
  shot v9-work -demo -route hub:work
  shot v10-home-starters -empty-sections
  shot v11-light-work -demo -light -route hub:work
  shot v11-light-business -demo -light -route hub:business
  shot v11-light-assets -demo -light -route hub:assets
  shot v11-light-onboarding -light -onboarding
  shot v11-light-starters -light -empty-sections -anchor center
  shot v11-large-work -demo -large -route hub:work
  shot v11-large-assets -demo -large -route hub:assets
  shot v11-large-onboarding -large -onboarding
  shot v11-large-starters -large -empty-sections -anchor center
  shot_contrast v11-contrast-home -demo
  shot_contrast v11-contrast-light-home -demo -light
  # Повышенный контраст в тёмной теме: главные разделы и листы с подсветкой.
  shot_contrast hc-analytics -demo -tab analytics
  shot_contrast hc-transactions -demo -tab transactions
  shot_contrast hc-hub -demo -tab more
  shot_contrast hc-budgets -demo -route hub:budgets
  shot_contrast hc-goals -demo -route hub:goals
  shot_contrast hc-entry -demo -route entry
  # Виджеты, экран блокировки живых активностей и лист «Поделиться» — отладочные галереи.
  shot w1-widgets -demo -widgets
  shot w2-widgets-end -demo -widgets -anchor bottom
  shot w3-widgets-light -demo -widgets -light
  shot w4-widgets-light-end -demo -widgets -light -anchor bottom
  shot w5-share -demo -share-demo
  shot v12-rates-error -demo -route hub:currency -rates-error
  shot v13-hub-custom -demo -seed-custom -tab more -pinnedPages budgets,goals -tileSections pinned -wideTiles budgets
  shot v13-hub-custom-tiles -demo -seed-custom -tab more -pinnedPages budgets -tileSections c1 -wideTiles shopping
  shot v13-emoji-category -demo -emoji-cat -route hub:categories
  shot v13-emoji-entry -demo -emoji-cat -route entry-amount
  shot v13-emoji-editor -demo -emoji-cat -route hub:categories -form category
  shot v13-hub-light -demo -light -seed-custom -tab more -pinnedPages budgets,goals -tileSections pinned,c1 -wideTiles budgets
  shot v13-hub-large -demo -large -seed-custom -tab more -pinnedPages budgets,goals -tileSections pinned -wideTiles budgets
  video v14-flight -demo -auto-add
  video v14-flight-top -demo -auto-add -anchor bottom
  video v14-flight-light -demo -light -auto-add
  video v15-over-budget -demo -hangs -auto-add 400
  video v15-over-solid -demo -hangs -solid -auto-add 400
  video v15-small -demo -hangs -auto-add 12
  video v15-win -demo -win
  shot v13-form-goal -demo -route hub:goals -form goal
  shot v12-form-account-light -demo -light -route hub:accounts -form account
  shot v10-home-starters-mid -empty-sections -anchor center
  shot v10-home-starters-end -empty-sections -anchor bottom
  shot v9-business -demo -route hub:business
  shot v9-assets -demo -route hub:assets
  shot v9-categories -demo -route hub:categories
  shot v9-wishes -demo -route hub:wishlist
  shot v9-warranties -demo -route hub:warranties
  shot v9-looks -demo -route hub:appearance
  shot 01-onboarding -onboarding
  shot 01b-onboarding-setup -onboarding -onb-setup
  shot 02-home -demo
  shot 03-home-scrolled -demo -anchor bottom
  shot 04-entry -demo -route entry
  WAIT=9 shot 02c-plus-fan -demo -plus-fan
  shot 05-entry-amount -demo -route entry-amount
  shot p1-pets -demo -route pets
  shot p2-pet-edit -demo -route pets -pets edit
  shot p3-pet-new -demo -route pets -pets new
  shot p4-pets-empty -demo -no-pets -route pets
  shot p5-entry-pets -demo -route entry-pets
  shot p6-pet-detail -demo -route detail
  shot p7-pets-ops -demo -tab transactions
  shot p8-pets-light -demo -light -route pets
  shot p9-entry-pets-light -demo -light -route entry-pets
  shot p10-pets-stats -demo -route pets-stats
  shot p11-pets-stats-mid -demo -route pets-stats -anchor center
  shot p12-pet-stats -demo -route pet-stats
  shot p13-pet-stats-end -demo -route pet-stats -anchor bottom
  shot p14-pets-stats-light -demo -light -route pets-stats
  shot a1-ask -demo -route hub:ask
  WAIT=12 shot a2-ask-answers -demo -route hub:ask -ask "Сколько я трачу на кафе по выходным?"
  WAIT=12 shot a2b-ask-top -demo -route hub:ask -ask "На что уходит больше всего в этом месяце?"
  WAIT=10 shot a3-ask-compare -demo -route hub:ask -ask "Сравни траты с прошлым месяцем"
  WAIT=10 shot a4-ask-shop -demo -route hub:ask -ask "Сколько раз я был в Lidl в этом месяце?"
  WAIT=10 shot a5-ask-saved -demo -light -route hub:ask -ask "Сколько я сэкономил в этом месяце?"
  WAIT=10 shot a6-ask-unknown -demo -route hub:ask -ask "Какая погода завтра"
  WAIT=9 shot v1-variable -demo -route hub:recurring -subsAsk
  WAIT=9 shot v2-variable-detail -demo -route hub:recurring -subs detail-variable
  WAIT=9 shot v3-variable-edit -demo -route hub:recurring -subs edit-variable -anchor center
  shot f1-family -demo -family-demo -route hub:family
  shot f2-family-share -demo -family-demo -route hub:family -anchor center
  shot f3-family-light -demo -light -family-demo -route hub:family
  WAIT=9 shot 05b-split -demo -route entry-split -split-demo
  WAIT=9 shot 05c-tags -demo -route entry-amount -tags-demo
  shot 06-hub -demo -route hub
  shot 07-transactions -demo -route hub:transactions
  WAIT=9 shot 08-analytics -demo -route hub:analytics
  WAIT=9 shot 09-analytics-bottom -demo -route hub:analytics -anchor bottom
  shot 10-budgets -demo -route hub:budgets
  shot 10c-budget-settings -demo -route hub:budgets -budget-settings
  WAIT=9 shot 10b-budget-move -demo -route hub:budgets -budget-move
  shot 11-recurring -demo -route hub:recurring
  shot loyalty -demo -route hub:loyalty
  shot prices -demo -route hub:prices
  shot home-wallet -demo -wallet-top
  shot week-stories -demo -route hub:week -week-open -week-page 0
  shot week-stories-2 -demo -route hub:week -week-open -week-page 1
  shot week-stories-end -demo -route hub:week -week-open -week-page 7
  WAIT=9 shot chat -demo -route phrase -chat-demo
  WAIT=9 shot spend-map -demo -route hub:spendMap
  shot live -demo -route hub:live
  WAIT=9 shot loan -demo -route hub:loan
  WAIT=9 shot analytics-accounts -demo -route hub:analytics -anchor bottom
  shot prices-detail -demo -route hub:prices -prices-detail
  shot subs-split -demo -route hub:recurring -subs detail-split
  shot loyalty-light -demo -light -route hub:loyalty
  shot loyalty-detail -demo -route hub:loyalty -loyalty detail
  shot loyalty-edit -demo -route hub:loyalty -loyalty edit
  shot loyalty-new -demo -route hub:loyalty -loyalty new
  shot loyalty-txn -demo -route hub:loyalty -loyalty txn
  shot 11-recurring-light -demo -light -route hub:recurring
  shot subs-add -demo -route hub:recurring -subs add
  shot subs-stats -demo -route hub:recurring -subs stats
  shot subs-detail -demo -route hub:recurring -subs detail
  shot subs-edit -demo -route hub:recurring -subs edit
  shot subs-look -demo -route hub:recurring -subs look
  shot subs-pad -demo -route hub:recurring -subs edit -subs-pad
  shot subs-group -demo -route hub:recurring -subsGroup 1
  shot subs-import-notion -demo -route hub:recurring -subs add -subs-import notion
  shot subs-import-sheets -demo -route hub:recurring -subs add -subs-import sheets
  WAIT=9 shot subs-import-review -demo -route hub:recurring -subs add -subs-import appStore -subs-review
  shot 12-goals -demo -route hub:goals
  shot 13-trackers -demo -route hub:trackers
  shot 14-accounts -demo -route hub:accounts
  shot 15-categories -demo -route hub:categories
  shot 16-settings -demo -route hub:settings
  shot 17-autoimport -demo -route hub:autoImport
  shot 18-siri -demo -route hub:siri
  shot 19-currency -demo -route hub:currency
  shot 20-detail -demo -route detail
  shot 20-detail-light -demo -light -route detail
  shot 21-phrase -demo -route phrase
  shot 22-scan -demo -route scan
  shot 23-history -demo -route hub:history
  shot 24-rules -demo -route hub:rules
  shot 25-templates -demo -route hub:templates
  shot 26-pro -demo -route pro
  shot 27-wishlist -demo -route hub:wishlist
  WAIT=9 shot 28-analytics-mid -demo -route hub:analytics -anchor center
  shot 29-reminders -demo -route hub:reminders
  shot 30-general -demo -route hub:general
  shot 30b-links -demo -route hub:general -links
  shot 16b-export -demo -route hub:settings -export
  shot 31-home-editor -demo -route hub:homeEditor
  shot 32-transfer -demo -route transfer
  shot 33-scan-items -demo -route scan -scan-items
  shot 34-home-mid -demo -anchor center
  shot 36-shopping -demo -route hub:shopping -shop-sample
  shot 36b-shop-budget -demo -route hub:shopping -shop-sample -shop-budget
  shot 37-trips -demo -trip-active -route hub:trips
  shot 38-debts -demo -route hub:debts
  shot 38b-debt-pad -demo -route hub:debts -debt-pad
  shot 39-merchants -demo -route hub:merchants
  shot 40-bank -demo -route hub:bankImport -bank-sample
  shot 41-recap -demo -route hub:yearRecap
  shot 42-family -demo -route hub:family
  WAIT=9 shot 43-flow -demo -route hub:analytics -anchor bottom
  shot 44-entry-settings -demo -route hub:entrySettings
  shot 45-calendar -demo -route hub:calendar
  shot 46-assets -demo -route hub:assets
  shot 47-work -demo -route hub:work
  shot 48-business -demo -route hub:business
  shot 49-warranties -demo -route hub:warranties
  shot 50-light-home -demo -light
  shot 51-light-entry -demo -light -route entry
  WAIT=9 shot 52-light-analytics -demo -light -route hub:analytics
  shot 53-light-accounts -demo -light -route hub:accounts
  shot 54-trips -demo -route hub:trips -travel-search Lisb
  shot 55-shopping-light -demo -light -route hub:shopping -shop-sample
  shot 56-appearance -demo -route hub:appearance
  shot 57-hero-lens -demo -hero lens -bg 2 -icons 1
  shot 58-hero-aura -demo -hero aura -bg 3 -motto
  shot 59-hero-orbit -demo -hero orbit -bg 4 -icons 3 -font 2
  shot 60-hero-dial -demo -hero dial -icons 4 -font 3
  shot 61-tags -demo -route hub:tags
  shot 62-entry-settings2 -demo -route hub:entrySettings
  shot 63-budgets -demo -route hub:budgets -anchor center
  shot 64-score -demo -route hub:score
  shot 65-forecast -demo -route hub:forecast
  shot 66-home-editor -demo -route hub:homeEditor -anchor center
  shot 67-help -demo -route hub:help
  shot 68-home-mid -demo -anchor center
  shot 69-hero-particles -demo -hero particles
  shot 70-accounts -demo -route hub:accounts
  shot 71-business -demo -route hub:business
  shot 72-tab-transactions -demo -tab transactions
  WAIT=9 shot 73-tab-analytics -demo -tab analytics
  shot 74-tab-more -demo -tab more
  shot 75-light-tab-more -demo -light -tab more
  shot 77-trip-pick -demo -route hub:trips -travel-pick Porto
  shot 78-tracker-detail -demo -route hub:trackers -open 1
  shot 79-light-recurring -demo -light -route hub:recurring
  shot 80-light-debts -demo -light -route hub:debts
  shot 81-light-tag -demo -light -route hub:tags -open друзья
  shot 76-tag-project -demo -route hub:tags -open друзья
  shot 82-light-trip -demo -light -trip-active -route hub:trips
  shot 83-large-home -demo -large
  shot 84-large-recurring -demo -large -route hub:recurring
  shot 85-large-shopping -demo -large -route hub:shopping -shop-sample
  shot 86-large-debts -demo -large -route hub:debts
  shot 87-large-entry -demo -large -route entry-amount
  shot 88-large-score -demo -large -route hub:score
  # Доступность: крупный шрифт на главных разделах.
  WAIT=12 shot 89-large-analytics -demo -large -tab analytics
  shot 89b-large-transactions -demo -large -tab transactions
  shot 89c-large-hub -demo -large -tab more
  shot 89d-large-budgets -demo -large -route hub:budgets
  shot 89e-large-goals -demo -large -route hub:goals
  shot 89f-large-pets -demo -large -route hub:pets
  shot 89g-large-family -demo -large -family-demo -route hub:family
  shot 89h-large-ask -demo -large -route hub:ask
  shot 89i-large-accounts -demo -large -route hub:accounts
  shot 89j-large-settings -demo -large -route hub:settings
}

short() {
  shot 01-onboarding -onboarding
  shot v13-hub-custom -demo -seed-custom -tab more -pinnedPages budgets,goals -tileSections pinned,c1 -wideTiles budgets
  shot v13-emoji-editor -demo -emoji-cat -route hub:categories -form category
  shot 02-home -demo
  shot 04-entry -demo -route entry
  WAIT=9 shot 08-analytics -demo -route hub:analytics
  shot 16-settings -demo -route hub:settings
  shot 26-pro -demo -route pro
  shot 29-reminders -demo -route hub:reminders
  shot 32-transfer -demo -route transfer
}

case "${LANGS:-main}" in
  light:*)
    # Весь набор в светлой теме: light:ru → ветка ci-screens-light.
    L=${LANGS#light:} LOC=ru_RU EXTRA=-light PREFIX=lt-
    # Система тоже светлая: листы, клавиатура и галерея виджетов следуют ей.
    xcrun simctl ui "$UDID" appearance light || true
    [ "$L" = en ] && LOC=en_US
    full
    exit 0;;
  full:*)
    # Полный набор одного языка: full:fr, full:kk …
    L=${LANGS#full:}
    case $L in en) LOC=en_US;; es) LOC=es_ES;; fr) LOC=fr_FR;; kk) LOC=kk_KZ;; uk) LOC=uk_UA;; ro) LOC=ro_RO;; *) LOC=ru_RU;; esac
    full
    ls -la shots
    exit 0;;
esac
L=ru LOC=ru_RU full
[ "${LANGS:-main}" != "ru" ] && { L=en LOC=en_US full; L=ro LOC=ro_RO short; }
[ "${LANGS:-main}" = "all" ] && for pair in es:es_ES fr:fr_FR kk:kk_KZ uk:uk_UA; do
  L=${pair%%:*} LOC=${pair##*:} short
done
ls -la shots

echo "=== Unit tests ==="
set +e
xcodebuild test -project Spend.xcodeproj -scheme Spend -destination "id=$UDID" -derivedDataPath dd CODE_SIGNING_ALLOWED=NO 2>&1 | tee test.log | grep -E "Test Case .*(passed|failed)|error:|XCTAssert|TEST (SUCCEEDED|FAILED)|Executed"
set -e
grep -E "Test Case .*failed|error:" test.log > shots/TESTS-FAILED.txt || rm -f shots/TESTS-FAILED.txt
grep -E "Executed [0-9]+ tests" test.log | tail -1 > shots/TESTS.txt || true
