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
NSString *RDUberAfter(NSTimeInterval epoch, double base, double a){
    if(!(a>0) || !(base>=0)) return @"";
    double trip, hour; UPFloor(epoch,&trip,&hour);
    double due=MAX(trip, a*hour/60);
    NSString *head=base<due-.05 ? [NSString stringWithFormat:@"低於底線，少 %.1f 元。",due-base]
                                : [NSString stringWithFormat:@"沒有低於底線，多 %.1f 元。",MAX(0,base-due)];
    return [head stringByAppendingFormat:@"%.12g 分鐘的基本報酬至少 %.1f 元。",a,due];
}
