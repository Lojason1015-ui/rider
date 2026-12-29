// 純邏輯：跟網頁版 index.html 同口徑。只用 Foundation，電腦上可測。
#import <Foundation/Foundation.h>

NSDictionary *RDParse(NSString *raw);            // @{dist,road,lane,alley,num,unit} 或 @{err}
NSString *RDShow(NSDictionary *a);
int RDShard(NSString *road);                     // d{n}.json
NSArray *RDLookup(NSDictionary *shard, NSDictionary *q); // 完全相符：@{dist,road,lane,alley,num,lat,lon,n,gone,area}
NSDictionary *RDOrder(NSString *text);           // @{income,km,minutes,stacked,addresses}
NSDictionary *RDParams(NSString *url);           // rider://?amt=&km=&min=&from=&to=&stk=1；不是就回 nil
double RDDue(double minutes);                    // 法定底線 47.1／每小時 256.25
NSDictionary *RDGrade(double inc, double km, double big, double mid); // @{min,rate,level}
extern const double RDBase, RDHour;

// 路線
NSData *RDValhallaBody(NSArray *points);         // points: @{lat,lon}
NSDictionary *RDValhallaParse(NSData *d, NSUInteger points); // @{legs,hw}；不合格回 nil
NSString *RDOSRMURL(NSArray *points);
double RDOSRMSeconds(NSData *d); // 整條路線秒數，沒有回 0
NSArray *RDOSRMParse(NSData *d, NSUInteger points);
NSString *RDNavURL(NSString *destination);       // Google Maps 機車導航
// 超過 30 公里視為可能漏小數點：沒小數點就除以 10；warn 回提示（不用提示是 nil）
NSString *RDFixKm(NSString *km, NSString **warn);
NSString *RDEncode(NSString *s);                 // 網址用百分比編碼（中文也編）
NSString *RDSearchURL(NSString *query);

NSString *RDCleanAddress(NSString *line);        // OCR 地址行清理（跟網頁版一樣）
NSString *RDNumberText(double v);                // 102.09、80
NSString *RDFixed1(double v);                    // 同 JS toFixed(1)
// 判單牌。in: stacked,count,pts,income,km,minutes,road,toShop,car,hw,busy,autoRoute
// 回 @{tag, lines:[@{t,bad}]}；沒東西可顯示回 nil
NSDictionary *RDVerdict(NSDictionary *in);
NSString *RDAfter(double income, double actualMinutes); // 送完後查有沒有少給
