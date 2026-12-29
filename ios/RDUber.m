#import "RDUber.h"
#import "uber/UPParse.h"

BOOL RDIsUber(NSString *t){
    if(![t length] || [t rangeOfString:@"每單收入"].location!=NSNotFound) return NO;
    return UPParse(t).isCard && [t rangeOfString:@"分鐘\\s*[(（][^\\n]*公里" options:NSRegularExpressionSearch].location!=NSNotFound;
}
static NSString *n(double v){ return v<0 ? @"" : [NSString stringWithFormat:@"%.12g",v]; }
NSDictionary *RDUberRead(NSString *text){
    UPCard c=UPParse(text ?: @"");
    NSDictionary *r=UPRouteInfo(text ?: @"");
    return @{@"amt":n(c.amount), @"bonus":n(c.bonus), @"min":n(c.minutes), @"km":n(c.km),
             @"addon":[NSNumber numberWithBool:c.addon], @"dbl":[NSNumber numberWithBool:c.dbl], @"shop":[r objectForKey:@"shop"] ?: @"", @"to":[r objectForKey:@"to"] ?: @""};
}
static NSDictionary *ln(NSString *t, BOOL bad){ return @{@"t":t, @"bad":[NSNumber numberWithBool:bad]}; }
static NSString *word(double rate, double th){
    return rate>=th-1e-9 ? @"接" : rate>=th*UPGreyRatio-1e-9 ? @"灰區" : @"不接";
}
NSDictionary *RDUberVerdict(NSDictionary *in){
    double amt=[[in objectForKey:@"amt"] doubleValue];
    if(!(amt>0)) return nil;
    double bonus=[[in objectForKey:@"bonus"] doubleValue], mi=[[in objectForKey:@"min"] doubleValue], km=[[in objectForKey:@"km"] doubleValue];
    double epoch=[[in objectForKey:@"epoch"] doubleValue];
    UPSettings s=UPDefaults();
    if([in objectForKey:@"mode"]) s.mode=[[in objectForKey:@"mode"] intValue];
    if([in objectForKey:@"panda"]) s.panda=[[in objectForKey:@"panda"] doubleValue];
    if([in objectForKey:@"uber"]) s.uber=[[in objectForKey:@"uber"] doubleValue];
    if([in objectForKey:@"gap"]) s.gap=[[in objectForKey:@"gap"] doubleValue];
    s=UPClamp(s);
    int type=UPType([[in objectForKey:@"addon"] boolValue], [[in objectForKey:@"dbl"] boolValue]);
    double th=UPThreshold(s,0);
    NSMutableArray *out=[NSMutableArray array];
    UPJudge card=UPDecide(epoch,s,amt,mi>0?mi:-1,km>0?km:-1,type,0);
    NSString *cardLine=nil, *tag=@"未判";
    if(card.rate>=0)
        cardLine=[NSString stringWithFormat:@"卡片時間算：%.0f 分×1.25＋空窗 %.0f，時薪 %.0f（%@）",
                  mi, card.gap, floor(card.rate+1e-9), UPVerdictName(card.verdict)];
    double rk=[[in objectForKey:@"routeKm"] doubleValue], rm=[[in objectForKey:@"routeMin"] doubleValue];
    if(type==UPTypeNormal && rk>0 && rm>0 && ![[in objectForKey:@"hw"] boolValue]){
        double service=rm+RDHandoff, rate=amt*60/(service+s.gap);
        tag=word(rate,th);
        [out addObject:ln([NSString stringWithFormat:@"真實路線 %.1f 公里・%.0f 分鐘（騎 %.0f＋取交 %.0f）",rk,service,rm,RDHandoff],NO)];
        [out addObject:ln([NSString stringWithFormat:@"%.12g 元・時薪 %.0f（含空窗 %.0f 分）・門檻 %.0f %s",amt,floor(rate+1e-9),s.gap,th,UPModeName(s.mode)],NO)];
        if(![[in objectForKey:@"toShop"] boolValue]) [out addObject:ln(@"沒算你到店家那段，實際時薪會更低。",YES)];
        if([[in objectForKey:@"car"] boolValue]) [out addObject:ln(@"這是用汽車路線估的。",YES)];
        if(cardLine) [out addObject:ln(cardLine,NO)];
    } else {
        if(cardLine){
            tag=[[in objectForKey:@"busy"] boolValue] ? @"算路線中…" : UPVerdictName(card.verdict);
            [out addObject:ln(cardLine,NO)];
            [out addObject:ln([NSString stringWithFormat:@"門檻 %.0f（%s）",th,UPModeName(s.mode)],NO)];
        } else [out addObject:ln(@"填卡片分鐘，或補店家地址算路線。",NO)];
        if(type==UPTypeAddon) [out addObject:ln(@"加單：只算增加的金額和時間，空窗 0，不算路線。",NO)];
        else if(type==UPTypeDouble) [out addObject:ln(@"雙單合計：用卡片數字算，不算路線。",NO)];
        else if([[in objectForKey:@"hw"] boolValue]) [out addObject:ln(@"路線含高速公路，沒有用真實路線判。",YES)];
        else if(![[in objectForKey:@"pickup"] boolValue]) [out addObject:ln(@"沒有店家地址（Uber 接單卡不顯示），這是照卡片數字判的，不是真實路線。",YES)];
        else if(![[in objectForKey:@"autoRoute"] boolValue]) [out addObject:ln(@"自動算路線關著，照卡片數字判。",NO)];
        else if(![[in objectForKey:@"busy"] boolValue]) [out addObject:ln(@"還沒有真實路線，照卡片數字判。",YES)];
    }
    NSString *low=UPFloorWarning(epoch,amt,bonus,mi,type);
    if(low) [out addObject:ln([@"⚠" stringByAppendingString:low],YES)];
    if(bonus>0) [out addObject:ln([NSString stringWithFormat:@"其中加成 %.12g 元，基本 %.12g 元。",bonus,amt-bonus],NO)];
    return @{@"tag":tag, @"lines":out};
}
NSString *RDUberAfter(NSTimeInterval epoch, double base, double a){
    if(!(a>0) || !(base>=0)) return @"";
    double trip, hour; UPFloor(epoch,&trip,&hour);
    double due=MAX(trip, a*hour/60);
    NSString *head=base<due-.05 ? [NSString stringWithFormat:@"低於底線，少 %.1f 元。",due-base]
                                : [NSString stringWithFormat:@"沒有低於底線，多 %.1f 元。",MAX(0,base-due)];
    return [head stringByAppendingFormat:@"%.12g 分鐘的基本報酬至少 %.1f 元。",a,due];
}
