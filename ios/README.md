# 查門牌 iOS App

網頁版（上層 index.html）的原生版，判單口徑相同。

- 截圖用 iOS Vision 在手機本機辨識，不下載辨識檔。
- 門牌資料（d0–d39.json）打包在 App 裡，完全相符才算找到。
- 路線：Valhalla 機車模式，備援 OSRM 汽車路線。只送座標。
- `rider://q?amt=&km=&min=&from=&to=&stk=1`（值要 URL 編碼）開啟後自動判。

## 公里漏小數點（1.1.1）

截圖或網址帶進來的公里超過 30：先放大重讀；還是沒有小數點就除以 10 並顯示提示，請使用者確認。30 以下的漏點（1.9 讀成 19）抓不到。

## Uber（1.1.0）

- 上方切「熊貓／Uber」；截圖或 `rider://q?src=uber&amt=&bonus=&km=&min=&shop=&to=&stk=1` 會自動切 Uber。
- Uber 接單卡沒有店家地址。填了店家地址（同店名會記住，只記店家）才用真實機車路線判；沒填就照卡片的公里分鐘判。
- 時薪＝金額×60÷(路線分鐘＋6＋空窗)；卡片算法＝金額×60÷(分鐘×1.25＋空窗)。門檻：熊貓可跑 260、只跑 Uber 200、空窗 8，可調。八成以上是灰區。
- 加單只算增加量、空窗 0。
- 底線：Uber 2027 起每趟 48、每小時 256.25；之前 45／245。法定每趟 2027 起是 47.1。
- `ios/uber/` 是 UberJudge 的同一份判讀與公式。

## 安裝

- TrollStore：支援 iOS 14.0b2–16.6.1、16.7 RC、17.0。**16.7.x 正式版不支援。**
- 越獄機（RootHide）：用 Sileo 裝 `com.lojason.rider_*.deb`。

## 編譯與測試

    sh ios/tests/run.sh      # 核心測試
    sh ios/build.sh          # 產出 IPA（macOS 需 brew install ldid；dpkg 可選）

推到 main 且改到 ios/ 時，GitHub Actions 會測試、編譯，結果放在 `ipa-build` 分支。
