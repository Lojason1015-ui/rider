// Uber 判單（純計算）。公式和 UberJudge 同一份（uber/UPCore）。
#import <Foundation/Foundation.h>
#import "uber/UPCore.h"
#import "uber/UPRoute.h"

#define RDHandoff 6.0 // 取餐＋交付估分鐘，和熊貓 6+2.2×公里 的 6 相同

BOOL RDIsUber(NSString *text);
// @{amt,bonus,min,km（讀不到是空字串）, addon, dbl, shop, to}
NSDictionary *RDUberRead(NSString *text);
// 輸入鍵：amt,bonus,min,km,addon,dbl,epoch,mode,panda,uber,gap,routeKm,routeMin,toShop,car,hw,busy,pickup,autoRoute
// 回 @{tag, lines:[@{t,bad}]}；沒有金額回 nil
NSDictionary *RDUberVerdict(NSDictionary *in);
NSString *RDUberAfter(NSTimeInterval epoch, double base, double actualMinutes); // 送完後比底線
