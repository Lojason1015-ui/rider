# 查門牌 iOS App

網頁版（上層 index.html）的原生版，判單口徑相同。

- 截圖用 iOS Vision 在手機本機辨識，不下載辨識檔。
- 門牌資料（d0–d39.json）打包在 App 裡，完全相符才算找到。
- 路線：Valhalla 機車模式，備援 OSRM 汽車路線。只送座標。
- `rider://q?amt=&km=&min=&from=&to=&stk=1`（值要 URL 編碼）開啟後自動判。

## 安裝

- TrollStore：支援 iOS 14.0b2–16.6.1、16.7 RC、17.0。**16.7.x 正式版不支援。**
- 越獄機（RootHide）：用 Sileo 裝 `com.lojason.rider_*.deb`。

## 編譯與測試

    sh ios/tests/run.sh      # 核心測試
    sh ios/build.sh          # 產出 IPA（macOS 需 brew install ldid；dpkg 可選）

推到 main 且改到 ios/ 時，GitHub Actions 會測試、編譯，結果放在 `ipa-build` 分支。
