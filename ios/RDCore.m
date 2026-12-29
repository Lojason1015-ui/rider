#import "RDCore.h"

const double RDBase = 47.1, RDHour = 256.25;

static NSRegularExpression *re(NSString *p, BOOL ci){
    return [NSRegularExpression regularExpressionWithPattern:p options:ci ? NSRegularExpressionCaseInsensitive : 0 error:NULL];
}
static BOOL test(NSString *s, NSString *p, BOOL ci){
    return [re(p,ci) firstMatchInString:s options:0 range:NSMakeRange(0,[s length])]!=nil;
}
static NSString *group(NSTextCheckingResult *m, NSString *s, NSUInteger i){
    NSRange r=[m rangeAtIndex:i];
    return r.location==NSNotFound ? @"" : [s substringWithRange:r];
}
static NSString *first(NSString *s, NSString *p, BOOL ci){ // 第一個比對的第 1 組，沒有回 @""
    NSTextCheckingResult *m=[re(p,ci) firstMatchInString:s options:0 range:NSMakeRange(0,[s length])];
    return m ? group(m,s,1) : @"";
}
static NSString *sub(NSString *s, NSString *p, NSString *with, BOOL ci){
    return [re(p,ci) stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0,[s length]) withTemplate:with];
}
static NSString *nfkc(NSString *s){ return [s precomposedStringWithCompatibilityMapping]; }
static NSString *trim(NSString *s){ return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]; }

static NSDictionary *zips(void){
    static NSDictionary *z;
    if(!z){
        NSMutableDictionary *m=[NSMutableDictionary dictionary];
        NSString *t=@"400中區 401東區 402南區 403西區 404北區 406北屯區 407西屯區 408南屯區 411太平區 412大里區 413霧峰區 414烏日區 420豐原區 421后里區 422石岡區 423東勢區 424和平區 426新社區 427潭子區 428大雅區 429神岡區 432大肚區 433沙鹿區 434龍井區 435梧棲區 436清水區 437大甲區 438外埔區 439大安區";
        for(NSString *p in [t componentsSeparatedByString:@" "])
            [m setObject:[p substringFromIndex:3] forKey:[p substringToIndex:3]];
        z=[m copy];
    }
    return z;
}
static NSString *distRE(void){ // 長的排前面
    static NSString *p;
    if(!p){
        NSMutableArray *a=[NSMutableArray array];
        for(NSUInteger len=4;len>=2;len--)   // 長的排前面
            for(NSString *d in [[zips() allValues] sortedArrayUsingSelector:@selector(compare:)])
                if([d length]==len) [a addObject:d];
        p=[[a componentsJoinedByString:@"|"] copy];
    }
    return p;
}
static NSString *cn(NSString *s){ // 中文數字
    NSString *D=@"〇一二三四五六七八九";
    if(!test(s,@"[十百]",NO)){
        NSMutableString *o=[NSMutableString string];
        for(NSUInteger i=0;i<[s length];i++){
            NSRange r=[D rangeOfString:[s substringWithRange:NSMakeRange(i,1)]];
            [o appendFormat:@"%ld",(long)(r.location==NSNotFound ? -1 : (long)r.location)];
        }
        return o;
    }
    long t=0,n=0;
    for(NSUInteger i=0;i<[s length];i++){
        NSString *c=[s substringWithRange:NSMakeRange(i,1)];
        if([c isEqualToString:@"百"]){ t+=(n?n:1)*100; n=0; }
        else if([c isEqualToString:@"十"]){ t+=(n?n:1)*10; n=0; }
        else n=(long)[D rangeOfString:c].location;
    }
    return [NSString stringWithFormat:@"%ld",t+n];
}
static NSString *norm(NSString *s){
    s=[nfkc(s) stringByReplacingOccurrencesOfString:@"臺" withString:@"台"];
    s=sub(s,@"[‐‑‒–—−]",@"-",NO);
    s=sub(s,@"[\\s\"]",@"",NO);
    s=sub(s,@"(\\d)-(?=\\d)",@"$1之",NO);
    NSArray *ms=[re(@"[〇一二三四五六七八九十百]+(?=街|路|段|巷|弄|號)",NO) matchesInString:s options:0 range:NSMakeRange(0,[s length])];
    NSMutableString *o=[NSMutableString stringWithString:s];
    for(NSTextCheckingResult *m in [ms reverseObjectEnumerator])
        [o replaceCharactersInRange:[m range] withString:cn([s substringWithRange:[m range]])];
    return o;
}
static NSString *english(NSString *s){ // nil＝認不得的英文地址
    if(test(s,@"[\\u4e00-\\u9fff](路|街|道)",NO)) return s;
    NSString *name=first(s,@"([A-Za-z]+)\\s*(?:Rd|Road|Blvd|Boulevard)\\b\\.?",YES);
    if(![name length]) return s;
    static NSDictionary *EN;
    if(!EN) EN=[[NSDictionary alloc] initWithObjectsAndKeys:@"台灣大道",@"taiwan",@"西屯路",@"xitun",@"文心路",@"wenxin",
        @"河南路",@"henan",@"大墩路",@"dadun",@"太原路",@"taiyuan",@"崇德路",@"chongde",@"公益路",@"gongyi",@"北屯路",@"beitun",nil];
    NSString *road=[EN objectForKey:[name lowercaseString]];
    if(!road) return nil;
    NSString *n=first(s,@"No\\.?\\s*(\\d+(?:-\\d+)?)",YES);
    if(![n length]) n=first(s,@"^\\s*(\\d+(?:-\\d+)?)\\s*號?\\s*,",NO);
    if(![n length]) n=first(s,@"(?:Rd|Road|Blvd|Boulevard)\\.?\\s*,?\\s*(\\d+(?:-\\d+)?)",YES);
    if(![n length]) return nil;
    NSString *sec=first(s,@"Sec(?:tion|\\.)?\\s*(\\d+)",YES), *la=first(s,@"Lane\\s*(\\d+)",YES),
             *al=first(s,@"(?:Alley|Aly\\.?)\\s*(\\d+)",YES), *z=first(s,@",\\s*(4\\d\\d)\\d{0,3}\\b",NO);
    return [NSString stringWithFormat:@"%@台中市%@%@%@%@%@號",z,road,
            [sec length]?[sec stringByAppendingString:@"段"]:@"",[la length]?[la stringByAppendingString:@"巷"]:@"",
            [al length]?[al stringByAppendingString:@"弄"]:@"",n];
}
static NSDictionary *err(NSString *e){ return [NSDictionary dictionaryWithObject:e forKey:@"err"]; }

NSDictionary *RDParse(NSString *raw){
    NSString *s=sub(sub(nfkc(raw ?: @""),@"\\([^)]*\\)",@"",NO),@"樓層.*$",@"",NO);
    s=english(s);
    if(!s) return err(@"英文地址無法確實轉成中文路名，請改貼中文地址。");
    s=[s stringByReplacingOccurrencesOfString:@"臺" withString:@"台"];
    NSString *dist=@"";
    NSArray *ms=[re(@"(^|,)\\s*(4\\d\\d)\\d{0,3}\\s*(?=,|$|台中|[\\u4e00-\\u9fff]{1,2}區)",NO) matchesInString:s options:0 range:NSMakeRange(0,[s length])];
    NSMutableString *t=[NSMutableString stringWithString:s];
    for(NSTextCheckingResult *m in [ms reverseObjectEnumerator]){
        NSString *d=[zips() objectForKey:group(m,s,2)];
        if(!d) continue;
        if(![dist length]) dist=d;   // 倒著走：最後留下的要跟網頁一樣取最後一個
        [t replaceCharactersInRange:[m range] withString:group(m,s,1)];
    }
    s=norm(t);
    s=sub(sub(sub(s,@"TaichungCity|Taiwan",@"",YES),@"台中市",@"",NO),@",",@"",NO);
    NSTextCheckingResult *d=[re(distRE(),NO) firstMatchInString:s options:0 range:NSMakeRange(0,[s length])];
    if(d){
        NSString *name=[s substringWithRange:[d range]];
        if([dist length] && ![dist isEqualToString:name])
            return err([NSString stringWithFormat:@"郵遞區號是%@，地址寫%@，兩者不一致，請先確認。",dist,name]);
        dist=name;
        s=[s stringByReplacingCharactersInRange:[d range] withString:@""];
    }
    s=sub(sub(s,@"^[\\u4e00-\\u9fff]{1,3}里(?!路|街)(\\d+鄰)?(?=.)",@"",NO),@"^\\d+鄰",@"",NO);
    NSTextCheckingResult *m=[re(@"^(.+?)(?:(\\d+(?:之\\d+)?)巷)?(?:(\\d+(?:之\\d+)?)弄)?(臨|附)?(\\d+(?:之\\d+)*[A-Z]?)(?:號(?:之(\\d+)(?![\\d樓]))?(.*))?$",NO)
        firstMatchInString:s options:0 range:NSMakeRange(0,[s length])];
    if(!m) return err(@"看不出完整的路名和門牌號碼，請檢查地址。");
    NSString *zhi=group(m,s,6);
    NSString *num=[NSString stringWithFormat:@"%@%@%@",group(m,s,4),group(m,s,5),[zhi length]?[@"之" stringByAppendingString:zhi]:@""];
    return [NSDictionary dictionaryWithObjectsAndKeys:dist,@"dist",group(m,s,1),@"road",group(m,s,2),@"lane",
            group(m,s,3),@"alley",num,@"num",group(m,s,7),@"unit",nil];
}
static NSString *g(NSDictionary *d, NSString *k){ return [d objectForKey:k] ?: @""; }
NSString *RDShow(NSDictionary *a){
    NSString *la=g(a,@"lane"), *al=g(a,@"alley");
    return [NSString stringWithFormat:@"%@%@%@%@%@號",g(a,@"dist"),g(a,@"road"),
            [la length]?[la stringByAppendingString:@"巷"]:@"",[al length]?[al stringByAppendingString:@"弄"]:@"",g(a,@"num")];
}
int RDShard(NSString *road){
    uint32_t h=0; NSUInteger n=[road length];
    for(NSUInteger i=0;i<n;i++){
        uint32_t c=[road characterAtIndex:i];
        if(c>=0xD800 && c<0xDC00 && i+1<n){ // 罕用字（代理對）當一個字算
            uint32_t lo=[road characterAtIndex:i+1];
            if(lo>=0xDC00 && lo<0xE000){ c=0x10000+((c-0xD800)<<10)+(lo-0xDC00); i++; }
        }
        h=h*31u+c;
    }
    return (int)(h%40);
}
NSArray *RDLookup(NSDictionary *shard, NSDictionary *q){
    NSMutableArray *out=[NSMutableArray array];
    for(NSString *l in [shard objectForKey:g(q,@"road")]){
        NSArray *v=[l componentsSeparatedByString:@"|"];
        if([v count]<7) continue;
        NSString *dist=[v objectAtIndex:0];
        if(![[v objectAtIndex:1] isEqualToString:g(q,@"lane")] || ![[v objectAtIndex:2] isEqualToString:g(q,@"alley")] ||
           ![[v objectAtIndex:3] isEqualToString:g(q,@"num")]) continue;
        if([g(q,@"dist") length] && ![g(q,@"dist") isEqualToString:dist]) continue;
        [out addObject:[NSDictionary dictionaryWithObjectsAndKeys:dist,@"dist",g(q,@"road"),@"road",
            [v objectAtIndex:1],@"lane",[v objectAtIndex:2],@"alley",[v objectAtIndex:3],@"num",
            [NSNumber numberWithDouble:[[v objectAtIndex:4] doubleValue]],@"lat",
            [NSNumber numberWithDouble:[[v objectAtIndex:5] doubleValue]],@"lon",
            [NSNumber numberWithInt:[[v objectAtIndex:6] intValue]],@"n",
            [NSNumber numberWithBool:[v count]>7 && [[v objectAtIndex:7] isEqualToString:@"1"]],@"gone",
            [v count]>8 ? [v objectAtIndex:8] : @"",@"area",nil]];
    }
    return out;
}
NSDictionary *RDOrder(NSString *text){
    NSString *t=nfkc(text ?: @"");
    NSTextCheckingResult *i=[re(@"每單收入|夾單訂單",NO) firstMatchInString:t options:0 range:NSMakeRange(0,[t length])];
    if(i) t=[t substringFromIndex:[i range].location];
    NSString *inc=first(t,@"(\\d+(?:\\.\\d+)?)\\s*\\$",NO);
    if(![inc length]) inc=first(t,@"\\$\\s*(\\d+(?:\\.\\d+)?)",NO);
    NSMutableArray *addr=[NSMutableArray array];
    for(NSString *raw in [t componentsSeparatedByString:@"\n"]){
        NSString *s=trim(raw);
        if(!test(s,@"\\d",NO) || test(s,@"^樓層|公里|分鐘|\\$",NO)) continue;
        if(!test(s,@"[路街道巷村]",NO) && !test(s,@"\\b(Rd|Road|Blvd|St|Street|Lane)\\b",YES)) continue;
        if([RDParse(s) objectForKey:@"err"] && !test(s,@"[A-Za-z]{3}",NO)) continue;
        [addr addObject:s];
    }
    return [NSDictionary dictionaryWithObjectsAndKeys:inc,@"income",first(t,@"(\\d+(?:\\.\\d+)?)\\s*公里",NO),@"km",
            first(t,@"(\\d+)\\s*分鐘",NO),@"minutes",[NSNumber numberWithBool:[t rangeOfString:@"夾單"].location!=NSNotFound],@"stacked",
            addr,@"addresses",nil];
}
static NSString *number(NSString *v){
    return first([(v ?: @"") stringByReplacingOccurrencesOfString:@"," withString:@""],@"(\\d+(?:\\.\\d+)?)",NO);
}
static NSString *oneLine(NSString *v){ return trim(sub(v ?: @"",@"\\s+",@" ",NO)); }
NSDictionary *RDParams(NSString *url){
    if(![[url lowercaseString] hasPrefix:@"rider:"]) return nil;
    NSRange q=[url rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"?#"]];
    if(q.location==NSNotFound) return nil;
    NSString *amt=@"", *km=@"", *min=@"", *from=@""; NSMutableArray *to=[NSMutableArray array]; BOOL stk=NO, dbl=NO, any=NO;
    NSString *src=@"", *bonus=@"", *shop=@"";
    for(NSString *pair in [[url substringFromIndex:q.location+1] componentsSeparatedByString:@"&"]){
        NSRange e=[pair rangeOfString:@"="];
        if(e.location==NSNotFound) continue;
        NSString *k=[pair substringToIndex:e.location];
        NSString *v=[[pair substringFromIndex:e.location+1] stringByReplacingOccurrencesOfString:@"+" withString:@" "];
        v=[v stringByRemovingPercentEncoding] ?: @"";
        if([k isEqualToString:@"amt"]){ amt=number(v); any=YES; }
        else if([k isEqualToString:@"km"]){ km=number(v); any=YES; }
        else if([k isEqualToString:@"min"]){ min=number(v); any=YES; }
        else if([k isEqualToString:@"from"]){ from=oneLine(v); any=YES; }
        else if([k isEqualToString:@"to"]){ NSString *a=oneLine(v); if([a length]) [to addObject:a]; any=YES; }
        else if([k isEqualToString:@"src"]){ src=v; }
        else if([k isEqualToString:@"bonus"]){ bonus=number(v); }
        else if([k isEqualToString:@"shop"]){ shop=oneLine(v); }
        else if([k isEqualToString:@"dbl"]){ dbl=[v isEqualToString:@"1"]; }
        else if([k isEqualToString:@"stk"]){ stk=[v isEqualToString:@"1"]; any=YES; }
    }
    if(!any) return nil;
    return [NSDictionary dictionaryWithObjectsAndKeys:amt,@"income",km,@"km",min,@"minutes",from,@"from",to,@"to",
            [NSNumber numberWithBool:stk],@"stacked",src,@"src",bonus,@"bonus",shop,@"shop",[NSNumber numberWithBool:dbl],@"dbl",nil];
}
double RDDue(double minutes){ return MAX(RDBase, round(minutes*RDHour/60*100)/100); }
NSDictionary *RDGrade(double inc, double km, double big, double mid){
    double min=6+2.2*km, rate=inc*60/min;
    NSString *level = rate>=big-1e-9 ? @"肥單" : (rate>=mid-1e-9 ? @"普通" : @"功德單");
    return [NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithDouble:min],@"min",
            [NSNumber numberWithDouble:rate],@"rate",level,@"level",nil];
}

// ---------- 路線 ----------
static double r5(NSNumber *n){ return round([n doubleValue]*1e5)/1e5; }
NSData *RDValhallaBody(NSArray *points){
    NSMutableArray *loc=[NSMutableArray array];
    for(NSDictionary *p in points)
        [loc addObject:[NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithDouble:r5([p objectForKey:@"lat"])],@"lat",
            [NSNumber numberWithDouble:r5([p objectForKey:@"lon"])],@"lon",[NSNumber numberWithInt:150],@"search_cutoff",nil]];
    NSDictionary *moto=[NSDictionary dictionaryWithObjectsAndKeys:[NSNumber numberWithInt:0],@"use_highways",[NSNumber numberWithInt:0],@"use_tolls",nil];
    NSDictionary *body=[NSDictionary dictionaryWithObjectsAndKeys:loc,@"locations",@"motorcycle",@"costing",
        [NSDictionary dictionaryWithObject:moto forKey:@"motorcycle"],@"costing_options",@"kilometers",@"units",@"none",@"directions_type",nil];
    return [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL];
}
static id json(NSData *d){ return [d length] ? [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL] : nil; }
static id key(id o, NSString *k){ return [o isKindOfClass:[NSDictionary class]] ? [o objectForKey:k] : nil; }
NSDictionary *RDValhallaParse(NSData *d, NSUInteger points){
    id trip=key(json(d),@"trip"), status=key(trip,@"status"), legs=key(trip,@"legs");
    if(![status isKindOfClass:[NSNumber class]] || [status intValue]!=0 || ![legs isKindOfClass:[NSArray class]] || [legs count]!=points-1) return nil;
    NSMutableArray *km=[NSMutableArray array], *sec=[NSMutableArray array];
    for(id l in legs){
        id t=key(key(l,@"summary"),@"time");
        if([t isKindOfClass:[NSNumber class]]) [sec addObject:t];
        id len=key(key(l,@"summary"),@"length");
        if(![len isKindOfClass:[NSNumber class]]) return nil;
        [km addObject:len];
    }
    return [NSDictionary dictionaryWithObjectsAndKeys:km,@"legs",
            [NSNumber numberWithBool:[key(key(trip,@"summary"),@"has_highway") boolValue]],@"hw",
            [sec count]==[km count] ? sec : [NSArray array],@"sec",nil];
}
NSString *RDOSRMURL(NSArray *points){
    NSMutableArray *a=[NSMutableArray array];
    for(NSDictionary *p in points)
        [a addObject:[NSString stringWithFormat:@"%.5f,%.5f",[[p objectForKey:@"lon"] doubleValue],[[p objectForKey:@"lat"] doubleValue]]];
    return [NSString stringWithFormat:@"https://router.project-osrm.org/route/v1/driving/%@?overview=false",[a componentsJoinedByString:@";"]];
}
NSArray *RDOSRMParse(NSData *d, NSUInteger points){
    id j=json(d), routes=key(j,@"routes");
    if(![key(j,@"code") isEqual:@"Ok"] || ![routes isKindOfClass:[NSArray class]] || ![routes count]) return nil;
    for(id w in key(j,@"waypoints")) if([key(w,@"distance") doubleValue]>150) return nil;
    id legs=key([routes objectAtIndex:0],@"legs");
    if(![legs isKindOfClass:[NSArray class]] || [legs count]!=points-1) return nil;
    NSMutableArray *km=[NSMutableArray array];
    for(id l in legs){
        id m=key(l,@"distance");
        if(![m isKindOfClass:[NSNumber class]]) return nil;
        [km addObject:[NSNumber numberWithDouble:[m doubleValue]/1000]];
    }
    return km;
}
double RDOSRMSeconds(NSData *d){
    id routes=key(json(d),@"routes");
    if(![routes isKindOfClass:[NSArray class]] || ![routes count]) return 0;
    return [key([routes objectAtIndex:0],@"duration") doubleValue];
}
NSString *RDFixKm(NSString *km, NSString **warn){
    if(warn) *warn=nil;
    double v=[km doubleValue];
    if(!(v>30)) return km ?: @"";
    if([km rangeOfString:@"."].location!=NSNotFound){
        if(warn) *warn=[NSString stringWithFormat:@"⚠ App 公里 %@ 超過 30，請對一下訂單。",km];
        return km;
    }
    NSString *f=[NSString stringWithFormat:@"%.12g",v/10];
    if(warn) *warn=[NSString stringWithFormat:@"⚠ App 公里讀到 %@，超過 30，可能漏了小數點，已改成 %@。請對一下訂單，不對就直接改公里欄。",km,f];
    return f;
}
NSString *RDEncode(NSString *s){
    static NSCharacterSet *ok;   // 只放 ASCII：系統的 alphanumeric 集合會把中文當字母放過
    if(!ok) ok=[[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"] copy];
    return [s stringByAddingPercentEncodingWithAllowedCharacters:ok];
}
NSString *RDNavURL(NSString *dest){
    return [NSString stringWithFormat:@"https://www.google.com/maps/dir/?api=1&destination=%@&travelmode=two-wheeler&dir_action=navigate",RDEncode(dest)];
}
NSString *RDSearchURL(NSString *q){
    return [@"https://www.google.com/maps/search/?api=1&query=" stringByAppendingString:RDEncode(q)];
}

NSString *RDCleanAddress(NSString *line){
    NSString *s=sub(line,@"^\\s*[(（].{0,4}?[)）].{0,3}?(?=[臺台]中市)",@"",NO);
    s=sub(s,@"([\\u4e00-\\u9fff]) (?=[\\u4e00-\\u9fff])",@"$1",NO);
    return sub(s,@"([\\d號])[\\s,.，]+(4\\d{2}(?:\\d{2,3})?)[\\s,.，]+(?=Taichung|[臺台]中市)",@"$1 , $2, ",NO);
}
NSString *RDNumberText(double v){ return [NSString stringWithFormat:@"%.12g",v]; }
NSString *RDFixed1(double v){
    if(fmod(v,0.25)==0 && fmod(v,0.5)!=0) v+=1e-9;   // 剛好一半時往上，跟網頁一樣
    return [NSString stringWithFormat:@"%.1f",v];
}
static void line(NSMutableArray *a, NSString *t, BOOL bad){
    [a addObject:[NSDictionary dictionaryWithObjectsAndKeys:t,@"t",[NSNumber numberWithBool:bad],@"bad",nil]];
}
static BOOL flag(NSDictionary *d, NSString *k){ return [[d objectForKey:k] boolValue]; }
NSDictionary *RDVerdict(NSDictionary *in){
    double inc=[[in objectForKey:@"income"] doubleValue], km=[[in objectForKey:@"km"] doubleValue], mi=[[in objectForKey:@"minutes"] doubleValue];
    NSMutableArray *out=[NSMutableArray array];
    NSString *tag=@"";
    if(flag(in,@"stacked") || [[in objectForKey:@"count"] intValue]>2){
        NSMutableArray *a=[NSMutableArray array];
        if(inc>0) [a addObject:[RDNumberText(inc) stringByAppendingString:@" 元"]];
        if(km>0) [a addObject:[RDNumberText(km) stringByAppendingString:@" 公里"]];
        if(mi>0) [a addObject:[RDNumberText(mi) stringByAppendingString:@" 分鐘"]];
        line(out,[a count]?[@"增加量：" stringByAppendingString:[a componentsJoinedByString:@"、"]]:@"填收入和 App 公里可看增加量。",NO);
        return [NSDictionary dictionaryWithObjectsAndKeys:@"夾單不判",@"tag",out,@"lines",nil];
    }
    if(!flag(in,@"pts") && !(inc>0)) return nil;
    NSNumber *road=[in objectForKey:@"road"], *toShop=[in objectForKey:@"toShop"];
    BOOL uber=flag(in,@"uber");
    double now=[[in objectForKey:@"now"] doubleValue];
    BOOL y2027=now>=1798732800;
    double floorPay=uber ? (y2027 ? 48 : 45) : RDBase;
    BOOL real=road && !flag(in,@"hw");
    if(real || (uber && km>0)){ // Uber 沒店家地址時用卡片公里，算法跟熊貓一樣
        double total=real ? [road doubleValue]+[toShop doubleValue] : km;
        double big=[[in objectForKey:@"big"] doubleValue];
        NSDictionary *g=RDGrade(inc,total,big,[[in objectForKey:@"mid"] doubleValue]);
        double est=[[g objectForKey:@"min"] doubleValue], need=big*est/60.0-inc;
        tag=inc>0 ? [g objectForKey:@"level"] : @"填收入就判";
        line(out,[NSString stringWithFormat:@"%@%@ 公里%@",inc>0 ? [NSString stringWithFormat:@"$%@　",RDNumberText(inc)] : @"",RDFixed1(total),
                  mi>0 ? [NSString stringWithFormat:@"　%@ 分",RDNumberText(mi)] : @""],NO);
        if(inc>0){
            line(out,need>1e-9 ? [NSString stringWithFormat:@"離肥單差 $%.0f",ceil(need-1e-9)] : [NSString stringWithFormat:@"超過肥單 $%.0f",floor(-need+1e-9)],NO);
            line(out,[NSString stringWithFormat:@"每分鐘賺 $%.1f",inc/est],NO);
        }
        if(now>0){
            NSDateFormatter *f=[[NSDateFormatter alloc] init];
            [f setLocale:[[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"]];
            [f setDateFormat:@"HH:mm"];
            line(out,[NSString stringWithFormat:@"預估 %@ 送完",[f stringFromDate:[NSDate dateWithTimeIntervalSince1970:now+est*60]]],NO);
        }
        if(!real) line(out,@"用卡片公里判（沒有真實路線）。",YES);
        else {
            if(!toShop) line(out,@"沒算你到店家那段。",YES);
            if(flag(in,@"car")) line(out,@"這是用汽車路線估的。",YES);
        }
    } else {
        BOOL busy=flag(in,@"busy");
        tag=busy ? @"算路線中…" : @"未判";
        if(!busy) line(out, flag(in,@"hw") ? @"路線含高速公路，公里不能用。" : (!flag(in,@"pts") ? @"需要確認好取餐和送餐兩個地址。" :
            (!flag(in,@"autoRoute") ? @"要開「自動算機車路線公里」才能判單。" : @"沒有路線公里。")),NO);
    }
    if(inc>0 && inc<floorPay-.05 && (uber || y2027 || now<=0))
        line(out,[NSString stringWithFormat:@"⚠低於每單底線 $%@",RDNumberText(floorPay)],YES);
    return [NSDictionary dictionaryWithObjectsAndKeys:tag,@"tag",out,@"lines",nil];
}
NSString *RDAfter(double inc, double a){
    if(!(a>0)) return @"";
    double d=RDDue(a);
    NSString *head=inc<d-.05 ? [NSString stringWithFormat:@"低於底線，少 %@ 元。",RDFixed1(d-inc)]
                             : [NSString stringWithFormat:@"沒有低於底線，多 %@ 元。",RDFixed1(MAX(0,inc-d))];
    return [head stringByAppendingFormat:@"%@ 分鐘的基本報酬至少 %@ 元。",RDNumberText(a),RDFixed1(d)];
}
