#import "../RDCore.h"
#import "../RDUber.h"
#import "../uber/UPParse.h"
static int n, bad;
#define CHECK(x) do{ n++; if(!(x)){ bad++; printf("FAIL line %d: %s\n", __LINE__, #x); } }while(0)
static NSString *s(NSDictionary *d, NSString *k){ return [d objectForKey:k]; }
static NSData *data(NSString *x){ return [x dataUsingEncoding:NSUTF8StringEncoding]; }
static NSDictionary *pt(double a, double b){ return [NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithDouble:a],@"lat",[NSNumber numberWithDouble:b],@"lon",nil]; }
int main(void){ @autoreleasepool { // 地址全是假的
    NSDictionary *a=RDParse(@"臺中市西屯區測試路二段３巷5弄7-1號4樓");
    CHECK([s(a,@"dist") isEqualToString:@"西屯區"]); CHECK([s(a,@"road") isEqualToString:@"測試路2段"]);
    CHECK([s(a,@"lane") isEqualToString:@"3"] && [s(a,@"alley") isEqualToString:@"5"] && [s(a,@"num") isEqualToString:@"7之1"]);
    CHECK([RDShow(a) isEqualToString:@"西屯區測試路2段3巷5弄7之1號"]);
    CHECK([s(RDParse(@"測試街 34 , 404, 臺中市"),@"dist") isEqualToString:@"北區"]);
    CHECK([s(RDParse(@"測試街 34 , 404, 臺中市"),@"num") isEqualToString:@"34"]);
    CHECK(s(RDParse(@"西屯區測試街3號 , 404, 臺中市"),@"err")!=nil);      // 郵遞區號打架
    CHECK(s(RDParse(@"沒有號碼的路"),@"err")!=nil);
    CHECK(s(RDParse(@"No. 3, Nowhere Rd, Taichung City"),@"err")!=nil);  // 認不得的英文路
    CHECK([s(RDParse(@"Lane 2, Section 2, Xitun Rd 3 , 407, Taichung City"),@"road") isEqualToString:@"西屯路2段"]);
    CHECK(RDShard(@"a")==97%40); CHECK(RDShard(@"ab")==(97*31+98)%40);

    NSDictionary *shard=[NSDictionary dictionaryWithObject:[NSArray arrayWithObjects:
        @"西區|||5|24.1|120.6|1", @"北區|||5|24.2|120.7|3|1|某區", @"西區|||50|1|2|1", nil] forKey:@"測試街"];
    CHECK([RDLookup(shard,RDParse(@"測試街5號")) count]==2);
    NSArray *one=RDLookup(shard,RDParse(@"北區測試街5號"));
    CHECK([one count]==1 && [[[one lastObject] objectForKey:@"gone"] boolValue] && [[[one lastObject] objectForKey:@"n"] intValue]==3);
    CHECK([RDLookup(shard,RDParse(@"測試街5之1號")) count]==0);       // 不用附近號碼代替
    CHECK([RDLookup(shard,RDParse(@"測試街3巷5號")) count]==0);

    NSDictionary *o=RDOrder(@"下午8:00\n每單收入\n102.09 $ (7.1 公里)\n25 分鐘\n測試小吃\n(△)台中市北區測試街40號\n送餐資訊\n範例路三段 3 , 400, 臺中市\n樓層: 3");
    CHECK([s(o,@"income") isEqualToString:@"102.09"] && [s(o,@"km") isEqualToString:@"7.1"] && [s(o,@"minutes") isEqualToString:@"25"]);
    CHECK([[o objectForKey:@"addresses"] count]==2 && ![[o objectForKey:@"stacked"] boolValue]);
    CHECK([[RDOrder(@"夾單訂單依系統\n$ 45") objectForKey:@"stacked"] boolValue]);

    // PandaJudge 3.0.47 的網址格式，換成 rider://
    NSDictionary *p=RDParams(@"rider://order?amt=102.09&km=7.1&min=25&from=%E6%B8%AC%E8%A9%A6%E8%A1%971%E8%99%9F&to=a%201&to=b2&stk=1");
    CHECK([s(p,@"income") isEqualToString:@"102.09"] && [s(p,@"from") isEqualToString:@"測試街1號"]);
    CHECK([[p objectForKey:@"to"] count]==2 && [[p objectForKey:@"stacked"] boolValue]);
    CHECK([s(RDParams(@"rider://#km=3"),@"km") isEqualToString:@"3"]);
    CHECK(RDParams(@"https://x/?amt=1")==nil); CHECK(RDParams(@"rider://")==nil); CHECK(RDParams(@"rider://?zzz=1")==nil);

    CHECK(RDDue(5)==47.1); CHECK(fabs(RDDue(30)-128.13)<0.001 || fabs(RDDue(30)-128.12)<0.001); CHECK(RDDue(60)==256.25);
    // 10 公里＝28 分鐘
    CHECK([s(RDGrade(130.67,10,280,250),@"level") isEqualToString:@"大魚"]);
    CHECK([s(RDGrade(130.6,10,280,250),@"level") isEqualToString:@"普通"]);
    CHECK([s(RDGrade(116,10,280,250),@"level") isEqualToString:@"功德單"]);

    NSArray *two=[NSArray arrayWithObjects:pt(24.123456,120.6),pt(24.2,120.7),nil];
    id body=[NSJSONSerialization JSONObjectWithData:RDValhallaBody(two) options:0 error:NULL];
    CHECK([[body objectForKey:@"costing"] isEqualToString:@"motorcycle"] && [[body objectForKey:@"locations"] count]==2);
    NSDictionary *v=RDValhallaParse(data(@"{\"trip\":{\"status\":0,\"legs\":[{\"summary\":{\"length\":3.2}}],\"summary\":{\"has_highway\":true}}}"),2);
    CHECK([[[v objectForKey:@"legs"] lastObject] doubleValue]==3.2 && [[v objectForKey:@"hw"] boolValue]);
    CHECK(RDValhallaParse(data(@"{\"error\":\"x\"}"),2)==nil); CHECK(RDValhallaParse(data(@"亂碼"),2)==nil); CHECK(RDValhallaParse(nil,2)==nil);
    CHECK([RDOSRMURL(two) hasSuffix:@"/120.60000,24.12346;120.70000,24.20000?overview=false"]);
    CHECK([[RDOSRMParse(data(@"{\"code\":\"Ok\",\"waypoints\":[{\"distance\":1}],\"routes\":[{\"legs\":[{\"distance\":1500}]}]}"),2) lastObject] doubleValue]==1.5);
    CHECK(RDOSRMParse(data(@"{\"code\":\"Ok\",\"waypoints\":[{\"distance\":500}],\"routes\":[{\"legs\":[{\"distance\":1}]}]}"),2)==nil);
    CHECK([RDNavURL(@"24.1,120.6") isEqualToString:@"https://www.google.com/maps/dir/?api=1&destination=24.1%2C120.6&travelmode=two-wheeler&dir_action=navigate"]);
    CHECK([RDCleanAddress(@"(△) 台中市北區測 試街40號") isEqualToString:@"台中市北區測試街40號"]);
    CHECK([RDCleanAddress(@"範例路3 , 400,臺中市") isEqualToString:@"範例路3 , 400, 臺中市"]);
    CHECK([RDFixed1(0.25) isEqualToString:@"0.3"] && [RDNumberText(80) isEqualToString:@"80"] && [RDNumberText(102.09) isEqualToString:@"102.09"]);
    NSDictionary *in=[NSDictionary dictionaryWithObjectsAndKeys:@"130.67",@"income",[NSNumber numberWithDouble:10],@"road",@"280",@"big",@"250",@"mid",
        [NSNumber numberWithBool:YES],@"pts",[NSNumber numberWithInt:2],@"count",nil];
    CHECK([[RDVerdict(in) objectForKey:@"tag"] isEqualToString:@"大魚"]);
    NSMutableDictionary *x=[NSMutableDictionary dictionaryWithDictionary:in]; [x setObject:[NSNumber numberWithBool:YES] forKey:@"stacked"];
    CHECK([[RDVerdict(x) objectForKey:@"tag"] isEqualToString:@"夾單不判"]);
    CHECK(RDVerdict([NSDictionary dictionary])==nil);
    CHECK([RDAfter(40,5) hasPrefix:@"低於底線，少 7.1 元"]);
    CHECK([RDSearchURL(@"台中 1號") isEqualToString:@"https://www.google.com/maps/search/?api=1&query=%E5%8F%B0%E4%B8%AD%201%E8%99%9F"]);
    { // 公里漏小數點（1.1.1）
        NSString *w=nil;
        CHECK([RDFixKm(@"67",&w) isEqualToString:@"6.7"] && [w rangeOfString:@"67"].location!=NSNotFound && [w rangeOfString:@"6.7"].location!=NSNotFound);
        CHECK([RDFixKm(@"120",&w) isEqualToString:@"12"] && w!=nil);
        CHECK([RDFixKm(@"31",&w) isEqualToString:@"3.1"] && w!=nil);
        CHECK([RDFixKm(@"30",&w) isEqualToString:@"30"] && w==nil);
        CHECK([RDFixKm(@"6.7",&w) isEqualToString:@"6.7"] && w==nil);
        CHECK([RDFixKm(@"35.5",&w) isEqualToString:@"35.5"] && w!=nil); // 有小數點就不除，只警示
        CHECK([RDFixKm(@"",&w) isEqualToString:@""] && w==nil);
        CHECK([s(RDOrder(@"每單收入\n127.61 $ 67 公里"),@"km") isEqualToString:@"67"]); // 重現：讀到什麼就是什麼
    }
    { // Uber（1.1.0，地址全是假的）
        NSString *card=@"外送\n獨享\n$85\n包含基本報酬加成 $23.00\n總計 17 分鐘 (4.0 公里)\n測試超市\n406台灣臺中市北屯區測試八\n路一段168號\n接受";
        CHECK(RDIsUber(card)); CHECK(!RDIsUber(@"每單收入\n80 $\n接受訂單")); CHECK(!RDIsUber(@"接受訂單\n3.2 公里"));
        NSDictionary *u=RDUberRead(card);
        CHECK([s(u,@"amt") isEqualToString:@"85"] && [s(u,@"bonus") isEqualToString:@"23"] && [s(u,@"min") isEqualToString:@"17"] && [s(u,@"km") isEqualToString:@"4"]);
        CHECK([s(u,@"shop") isEqualToString:@"測試超市"] && [s(u,@"to") isEqualToString:@"臺中市北屯區測試八路一段168號"]);
        CHECK(![s(RDParse(s(u,@"to")),@"num") isEqualToString:@""]);
        u=RDUberRead(@"新增外送訂單\n+ $127\n+ 15 分鐘 (+ 2.0 公里) 總計\n接受");
        CHECK([[u objectForKey:@"addon"] boolValue] && [s(u,@"min") isEqualToString:@"15"] && [s(u,@"to") isEqualToString:@""] && [s(u,@"bonus") isEqualToString:@""]);
        NSMutableDictionary *v=[NSMutableDictionary dictionaryWithObjectsAndKeys:@85,@"amt",@23,@"bonus",@17,@"min",@4,@"km",@1798732800,@"epoch",nil];
        // 卡片：85×60÷(17×1.25+8)=174 → 熊貓可跑 260 不接；只跑 Uber 200 灰區
        CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"不接"]);
        [v setObject:@1 forKey:@"mode"]; CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"灰區"]);
        // 路線：4 公里 9 分 → 85×60÷(9+6+8)=221.7
        [v setObject:@4 forKey:@"routeKm"]; [v setObject:@9 forKey:@"routeMin"]; [v setObject:[NSNumber numberWithBool:YES] forKey:@"pickup"]; [v setObject:[NSNumber numberWithBool:YES] forKey:@"autoRoute"];
        CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"接"]);
        [v setObject:@0 forKey:@"mode"]; CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"灰區"]);
        [v setObject:@220 forKey:@"panda"]; CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"接"]);
        [v setObject:@12 forKey:@"gap"]; CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"灰區"]);
        [v setObject:[NSNumber numberWithBool:YES] forKey:@"hw"]; CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"不接"]);
        // 加單只算增加量、空窗 0：127×60÷(15×1.25)=406
        v=[NSMutableDictionary dictionaryWithObjectsAndKeys:@127,@"amt",@15,@"min",@2,@"km",[NSNumber numberWithBool:YES],@"addon",@5,@"routeKm",@5,@"routeMin",@1798732800,@"epoch",nil];
        CHECK([s(RDUberVerdict(v),@"tag") isEqualToString:@"接"]);
        CHECK(RDUberVerdict(@{})==nil);
        CHECK([RDUberAfter(1798732800,40,5) hasPrefix:@"低於底線，少 8.0 元"]);
        CHECK([RDUberAfter(1798732799,62,20) hasPrefix:@"低於底線，少 19.7 元"]);
        CHECK([RDUberAfter(1798732800,62,10) hasPrefix:@"沒有低於底線，多 14.0 元"]);
        NSDictionary *p=RDParams(UPAppURL(UPParse(card),UPRouteInfo(card)));
        CHECK([s(p,@"src") isEqualToString:@"uber"] && [s(p,@"income") isEqualToString:@"85"] && [s(p,@"bonus") isEqualToString:@"23"]);
        CHECK([s(p,@"shop") isEqualToString:@"測試超市"] && [[[p objectForKey:@"to"] lastObject] isEqualToString:@"臺中市北屯區測試八路一段168號"]);
        CHECK([[RDValhallaParse(data(@"{\"trip\":{\"status\":0,\"legs\":[{\"summary\":{\"length\":3,\"time\":540}}]}}"),2) objectForKey:@"sec"] count]==1);
        CHECK(RDOSRMSeconds(data(@"{\"routes\":[{\"duration\":300}]}"))==300);
    }
#ifdef __APPLE__
    { // PandaJudge 3.0.48 實際產出的網址：蘋果的 NSURL 要收得下，App 要讀得回來（GNUstep 不支援，只在 macOS 驗）
        NSURL *link=[NSURL URLWithString:@"rider://q?amt=102.09&km=7.1&min=25&from=%E6%B8%AC%E8%A9%A6%E8%A1%97%201%E8%99%9F%26&to=%E7%AF%84%E4%BE%8B%E8%A1%975%E8%99%9F"];
        CHECK(link!=nil);
        NSDictionary *q=RDParams(link.absoluteString);
        CHECK([s(q,@"income") isEqualToString:@"102.09"] && [s(q,@"km") isEqualToString:@"7.1"] && [s(q,@"minutes") isEqualToString:@"25"]);
        CHECK([s(q,@"from") isEqualToString:@"測試街 1號&"] && [[[q objectForKey:@"to"] lastObject] isEqualToString:@"範例街5號"]);
    }
#endif
    printf("%d checks, %d failed\n", n, bad);
    return bad ? 1 : 0;
}}
