// Uber 判單（純計算）。公式和 UberJudge 同一份（uber/UPCore）。
#import <Foundation/Foundation.h>
#import "uber/UPCore.h"
#import "uber/UPRoute.h"


BOOL RDIsUber(NSString *text);
// @{amt,bonus,min,km（讀不到是空字串）, addon, dbl, shop, to}
NSDictionary *RDUberRead(NSString *text);
NSString *RDUberAfter(NSTimeInterval epoch, double base, double actualMinutes); // 送完後比底線
