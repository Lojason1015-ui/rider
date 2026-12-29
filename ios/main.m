// 騎士查門牌 iOS App：單一畫面。判斷邏輯全在 RDCore。
#import <UIKit/UIKit.h>
#import <Vision/Vision.h>
#import <PhotosUI/PhotosUI.h>
#import <CoreLocation/CoreLocation.h>
#import "RDCore.h"
#import "RDUber.h"

@interface RDMain : UIViewController <PHPickerViewControllerDelegate, CLLocationManagerDelegate>
- (void)openLink:(NSURL *)url;
@end

static UILabel *label(NSString *t, CGFloat size, BOOL bold, UIColor *color){
    UILabel *l=[UILabel new]; l.text=t; l.numberOfLines=0;
    l.font=bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
    l.textColor=color ?: UIColor.labelColor; return l;
}
static UIStackView *stack(BOOL row){
    UIStackView *s=[UIStackView new];
    s.axis=row ? UILayoutConstraintAxisHorizontal : UILayoutConstraintAxisVertical;
    s.spacing=8; if(row) s.distribution=UIStackViewDistributionFillEqually;
    return s;
}
static UIButton *button(NSString *t, BOOL filled, void (^act)(void)){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem primaryAction:[UIAction actionWithHandler:^(UIAction *a){ act(); }]];
    [b setTitle:t forState:UIControlStateNormal];
    b.titleLabel.font=[UIFont boldSystemFontOfSize:17];
    b.titleLabel.numberOfLines=0; b.titleLabel.textAlignment=NSTextAlignmentCenter;
    b.layer.cornerRadius=10; b.backgroundColor=filled ? UIColor.systemGreenColor : UIColor.secondarySystemBackgroundColor;
    [b setTitleColor:(filled ? UIColor.whiteColor : UIColor.labelColor) forState:UIControlStateNormal];
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;
    return b;
}
static UIView *plate(NSArray *views){
    UIStackView *s=stack(NO); s.spacing=6;
    for(UIView *v in views) [s addArrangedSubview:v];
    s.layoutMargins=UIEdgeInsetsMake(12,12,12,12); s.layoutMarginsRelativeArrangement=YES;
    s.backgroundColor=UIColor.secondarySystemBackgroundColor; s.layer.cornerRadius=12;
    return s;
}
static void openWeb(NSString *u){
    NSURL *url=[NSURL URLWithString:u];
    if(url) [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

@implementation RDMain {
    UILabel *_title; UIStackView *_form; UIButton *_more; BOOL _fold; // 判完自動收起輸入欄

    UIScrollView *_scroll;
    UIStackView *_root, *_sum, *_out, *_settings;
    UILabel *_msg;
    UITextView *_addr;
    UITextField *_inc, *_km, *_min, *_big, *_mid, *_act;
    UISwitch *_stk, *_auto, *_gps;
    UILabel *_after;
    CLLocationManager *_loc;
    void (^_locDone)(NSDictionary *);
    NSMutableDictionary *_shards;
    NSDictionary *_last;           // count, pts
    NSDictionary *_route;          // road, toShop, car, hw, note
    BOOL _busy;
    UISegmentedControl *_plat, *_umode;
    UIStackView *_uberBox;
    UILabel *_addrTitle, *_shopLabel;
    UITextField *_shopAddr, *_bonus, *_upanda, *_uuber, *_ugap;
    NSString *_shop;               // 店名（Uber 卡片只有店名）
    BOOL _dbl;
    NSString *_kmWarn;             // 公里疑似漏小數點
    NSUInteger _seq;
}

- (NSUserDefaults *)ud { return NSUserDefaults.standardUserDefaults; }

- (UITextField *)field:(NSString *)hint decimal:(BOOL)decimal {
    UITextField *f=[UITextField new]; f.borderStyle=UITextBorderStyleRoundedRect; f.placeholder=hint;
    if(decimal) f.keyboardType=UIKeyboardTypeDecimalPad;
    [f.heightAnchor constraintGreaterThanOrEqualToConstant:40].active=YES;
    [f addAction:[UIAction actionWithHandler:^(UIAction *a){ self->_fold=NO; [self render]; }] forControlEvents:UIControlEventEditingChanged]; // 打字中不收起
    return f;
}
- (UIView *)titled:(NSString *)t view:(UIView *)v {
    UIStackView *s=stack(NO); s.spacing=4;
    [s addArrangedSubview:label(t,13,NO,UIColor.secondaryLabelColor)];
    [s addArrangedSubview:v];
    return s;
}
- (BOOL)uber { return _plat.selectedSegmentIndex==1; }
- (void)platform:(BOOL)uber {
    _plat.selectedSegmentIndex=uber?1:0;
    _uberBox.hidden=!uber;
    _addrTitle.text=uber ? @"送餐地址" : @"地址（第一行取餐，下面送餐）";
}
- (void)shopName:(NSString *)name {
    _shop=name ?: @"";
    _shopLabel.text=_shop.length ? [@"店名：" stringByAppendingString:_shop] : @"店名：（沒讀到）";
    NSString *known=_shop.length ? [self.ud dictionaryForKey:@"shops"][_shop] : nil;
    if(known) _shopAddr.text=known;
}
- (UIView *)row:(NSString *)t toggle:(UISwitch *)sw {
    UIStackView *s=[UIStackView new]; s.spacing=8; s.alignment=UIStackViewAlignmentCenter;
    [s addArrangedSubview:label(t,15,NO,nil)]; [s addArrangedSubview:sw];
    [sw setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    return s;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor=UIColor.systemBackgroundColor;
    _shards=[NSMutableDictionary dictionary];
    [self.ud registerDefaults:@{@"auto":@YES, @"gps":@NO, @"tbig":@"280", @"tmid":@"250",
                               @"umode":@0, @"upanda":@"260", @"uuber":@"200", @"ugap":@"8"}];

    _scroll=[UIScrollView new]; _scroll.translatesAutoresizingMaskIntoConstraints=NO;
    _scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:_scroll];
    _root=stack(NO); _root.spacing=12; _root.translatesAutoresizingMaskIntoConstraints=NO;
    [_scroll addSubview:_root];
    [NSLayoutConstraint activateConstraints:@[
        [_scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scroll.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
        [_root.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:12],
        [_root.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [_root.leadingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.leadingAnchor constant:14],
        [_root.trailingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.trailingAnchor constant:-14]]];

    __weak typeof(self) w=self;
    _title=label(@"騎士查門牌",24,YES,nil); [_root addArrangedSubview:_title];
    _sum=stack(NO); [_root addArrangedSubview:_sum];   // 結果永遠在最上面
    _out=stack(NO); [_root addArrangedSubview:_out];   // 導航鈕
    [_root addArrangedSubview:button(@"選接單截圖",YES,^{ [w pick]; })];
    UIStackView *r=stack(YES);
    [r addArrangedSubview:button(@"貼上截圖或文字",NO,^{ [w paste]; })];
    [r addArrangedSubview:button(@"清除",NO,^{ [w clear]; })];
    [_root addArrangedSubview:r];
    _plat=[[UISegmentedControl alloc] initWithItems:@[@"熊貓",@"Uber"]]; _plat.selectedSegmentIndex=0;
    [_plat addAction:[UIAction actionWithHandler:^(UIAction *a){ [w switched]; }] forControlEvents:UIControlEventValueChanged];
    [_root addArrangedSubview:_plat];
    _msg=label(@"請停車後再操作。",15,NO,UIColor.secondaryLabelColor); [_root addArrangedSubview:_msg];
    _more=button(@"改地址／數字",NO,^{ [w toggleForm]; }); _more.hidden=YES; [_root addArrangedSubview:_more];
    _form=stack(NO); _form.spacing=12; [_root addArrangedSubview:_form];

    _addr=[UITextView new]; _addr.font=[UIFont systemFontOfSize:16]; _addr.scrollEnabled=NO;
    _addr.layer.borderColor=UIColor.separatorColor.CGColor; _addr.layer.borderWidth=1; _addr.layer.cornerRadius=8;
    _addr.autocorrectionType=UITextAutocorrectionTypeNo;
    [_addr.heightAnchor constraintGreaterThanOrEqualToConstant:88].active=YES;
    _umode=[[UISegmentedControl alloc] initWithItems:@[@"熊貓可跑",@"只跑 Uber"]];
    _umode.selectedSegmentIndex=[self.ud integerForKey:@"umode"]==1 ? 1 : 0;
    [_umode addAction:[UIAction actionWithHandler:^(UIAction *a){ [w saveUber]; }] forControlEvents:UIControlEventValueChanged];
    _shopLabel=label(@"店名：（沒讀到）",15,YES,nil);
    _shopAddr=[self field:@"選填：填了才能算真實路線" decimal:NO];
    _bonus=[self field:@"元" decimal:YES];
    _uberBox=stack(NO);
    for(UIView *v in @[_umode,_shopLabel,[self titled:@"店家地址（同店名會記住）" view:_shopAddr],
                       [self titled:@"其中基本報酬加成" view:_bonus]]) [_uberBox addArrangedSubview:v];
    _uberBox.hidden=YES;
    [_form addArrangedSubview:_uberBox];
    UIView *addrBox=[self titled:@"地址（第一行取餐，下面送餐）" view:_addr];
    _addrTitle=(UILabel *)((UIStackView *)addrBox).arrangedSubviews.firstObject;
    [_form addArrangedSubview:addrBox];
    _inc=[self field:@"元" decimal:YES]; _km=[self field:@"公里" decimal:YES]; _min=[self field:@"分鐘" decimal:YES];
    UIStackView *nums=stack(YES);
    [nums addArrangedSubview:[self titled:@"收入" view:_inc]];
    [nums addArrangedSubview:[self titled:@"App 公里" view:_km]];
    [nums addArrangedSubview:[self titled:@"App 分鐘" view:_min]];
    [_form addArrangedSubview:nums];
    [_km addAction:[UIAction actionWithHandler:^(UIAction *a){ [w kmEdited]; }] forControlEvents:UIControlEventEditingChanged];
    _stk=[UISwitch new];
    [_stk addAction:[UIAction actionWithHandler:^(UIAction *a){ [w render]; }] forControlEvents:UIControlEventValueChanged];
    [_form addArrangedSubview:[self row:@"這是夾單／加單" toggle:_stk]];
    [_form addArrangedSubview:button(@"查詢",YES,^{ [w.view endEditing:YES]; [w run]; })];

    _settings=stack(NO); _settings.hidden=YES;
    [_root addArrangedSubview:button(@"設定",NO,^{ [w toggleSettings]; })];
    _auto=[UISwitch new]; _auto.on=[self.ud boolForKey:@"auto"];
    _gps=[UISwitch new]; _gps.on=[self.ud boolForKey:@"gps"];
    for(UISwitch *sw in @[_auto,_gps])
        [sw addAction:[UIAction actionWithHandler:^(UIAction *a){ [w saveSwitches]; }] forControlEvents:UIControlEventValueChanged];
    [_settings addArrangedSubview:[self row:@"自動算機車路線公里" toggle:_auto]];
    [_settings addArrangedSubview:[self row:@"把我到店家那段算進去（要定位）" toggle:_gps]];
    _big=[self field:@"280" decimal:YES]; _mid=[self field:@"250" decimal:YES];
    _big.text=[self.ud stringForKey:@"tbig"]; _mid.text=[self.ud stringForKey:@"tmid"];
    for(UITextField *f in @[_big,_mid])
        [f addAction:[UIAction actionWithHandler:^(UIAction *a){ [w saveThresholds]; }] forControlEvents:UIControlEventEditingChanged];
    UIStackView *th=stack(YES);
    [th addArrangedSubview:[self titled:@"肥單時薪（元）" view:_big]];
    [th addArrangedSubview:[self titled:@"普通時薪（元）" view:_mid]];
    [_settings addArrangedSubview:th];
    _upanda=[self field:@"260" decimal:YES]; _uuber=[self field:@"200" decimal:YES]; _ugap=[self field:@"8" decimal:YES];
    _upanda.text=[self.ud stringForKey:@"upanda"]; _uuber.text=[self.ud stringForKey:@"uuber"]; _ugap.text=[self.ud stringForKey:@"ugap"];
    for(UITextField *f in @[_upanda,_uuber,_ugap])
        [f addAction:[UIAction actionWithHandler:^(UIAction *a){ [w saveUber]; }] forControlEvents:UIControlEventEditingChanged];
    UIStackView *uth=stack(YES);
    [uth addArrangedSubview:[self titled:@"Uber：熊貓可跑" view:_upanda]];
    [uth addArrangedSubview:[self titled:@"Uber：只跑Uber" view:_uuber]];
    [uth addArrangedSubview:[self titled:@"空窗分鐘" view:_ugap]];
    [_settings addArrangedSubview:uth];
    [_settings addArrangedSubview:button(@"清掉記住的店家",NO,^{ [w forgetShops]; })];
    [_settings addArrangedSubview:label(@"算路線時只把座標送到 Valhalla／OSRM，不送地址文字。截圖在手機本機辨識。\n門牌點位：臺中市政府 115 年 11 月 GIS 門牌。點位不一定是大門。\n路線：Valhalla 機車模式（備援：OSRM 汽車路線），地圖資料 © OpenStreetMap 貢獻者。",12,NO,UIColor.secondaryLabelColor)];
    [_root addArrangedSubview:_settings];

    [self.view addGestureRecognizer:({
        UITapGestureRecognizer *t=[[UITapGestureRecognizer alloc] initWithTarget:self.view action:@selector(endEditing:)];
        t.cancelsTouchesInView=NO; t; })];
}
- (void)toggleSettings { _settings.hidden=!_settings.hidden; }
- (void)toggleForm { _form.hidden=!_form.hidden; }
- (void)openForm { _fold=NO; _form.hidden=NO; _more.hidden=YES; _title.hidden=NO; }
- (void)saveSwitches {
    [self.ud setBool:_auto.on forKey:@"auto"]; [self.ud setBool:_gps.on forKey:@"gps"];
    if(_last) [self route];
}
- (void)saveThresholds {
    [self.ud setObject:(_big.text.doubleValue>0 ? _big.text : @"280") forKey:@"tbig"];
    [self.ud setObject:(_mid.text.doubleValue>0 ? _mid.text : @"250") forKey:@"tmid"];
    [self render];
}

- (void)saveUber {
    [self.ud setInteger:_umode.selectedSegmentIndex forKey:@"umode"];
    [self.ud setObject:(_upanda.text.doubleValue>0 ? _upanda.text : @"260") forKey:@"upanda"];
    [self.ud setObject:(_uuber.text.doubleValue>0 ? _uuber.text : @"200") forKey:@"uuber"];
    [self.ud setObject:(_ugap.text.length ? _ugap.text : @"8") forKey:@"ugap"];
    [self render];
}
- (void)forgetShops { [self.ud removeObjectForKey:@"shops"]; _msg.text=@"記住的店家已清掉。"; }
- (void)switched {
    [self platform:self.uber];
    _seq++; _last=nil; _route=nil; _busy=NO; _act=nil; _after=nil;
    [self empty:_sum]; [self empty:_out]; [self openForm];
    _msg.text=@"換平台了，請按查詢。";
}

- (void)setKm:(NSString *)v { // 截圖和網址帶進來的公里都走這裡
    NSString *w=nil;
    _km.text=RDFixKm(v,&w); _kmWarn=w;
}
- (void)reset {
    _kmWarn=nil;
    _seq++; _last=nil; _route=nil; _busy=NO; _act=nil; _after=nil;
    [self openForm];
    _addr.text=@""; _inc.text=_km.text=_min.text=_bonus.text=_shopAddr.text=@""; _stk.on=NO; _dbl=NO;
    [self shopName:@""];
    [self empty:_sum]; [self empty:_out];
}
- (void)clear { [self reset]; _msg.text=@"請停車後再操作。"; }
- (void)empty:(UIStackView *)s { for(UIView *v in [s.arrangedSubviews copy]) [v removeFromSuperview]; }

// ---------- 輸入 ----------
- (void)openLink:(NSURL *)url {
    NSDictionary *p=RDParams(url.absoluteString);
    if(!p) return;
    [self loadViewIfNeeded];
    [self dismissViewControllerAnimated:NO completion:nil];
    [self.view endEditing:YES];
    [self reset];
    NSString *from=p[@"from"]; NSArray *to=p[@"to"];
    _inc.text=p[@"income"]; [self setKm:p[@"km"]]; _min.text=p[@"minutes"]; _stk.on=[p[@"stacked"] boolValue];
    NSMutableArray *lines=[NSMutableArray array];
    BOOL uber=[p[@"src"] isEqualToString:@"uber"];
    [self platform:uber];
    if(uber){
        _bonus.text=p[@"bonus"]; _dbl=[p[@"dbl"] boolValue];
        [self shopName:p[@"shop"]];
        if(from.length) _shopAddr.text=from;
        _addr.text=[to componentsJoinedByString:@"\n"];
        [_scroll setContentOffset:CGPointZero animated:NO];
        if(!to.count){ _msg.text=@"網址少了送餐地址，請補上再按查詢。"; [self render]; return; }
        [self run]; return;
    }
    if(from.length) [lines addObject:from];
    [lines addObjectsFromArray:to];
    _addr.text=[lines componentsJoinedByString:@"\n"];
    [_scroll setContentOffset:CGPointZero animated:NO];
    if(!from.length || !to.count){
        _msg.text=[NSString stringWithFormat:@"網址少了%@地址，請補上再按查詢。", !from.length ? @"取餐" : @"送餐"];
        [self render]; return;
    }
    [self run];
}
- (void)pick {
    PHPickerConfiguration *c=[PHPickerConfiguration new];
    c.filter=PHPickerFilter.imagesFilter; c.selectionLimit=1;
    PHPickerViewController *p=[[PHPickerViewController alloc] initWithConfiguration:c];
    p.delegate=self;
    [self presentViewController:p animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *p=results.firstObject.itemProvider;
    if(![p canLoadObjectOfClass:UIImage.class]) return;
    [self reset]; _msg.text=@"讀截圖中…";
    NSUInteger me=_seq;
    [p loadObjectOfClass:UIImage.class completionHandler:^(id<NSItemProviderReading> obj, NSError *e){
        dispatch_async(dispatch_get_main_queue(), ^{
            if(me!=self->_seq) return;
            if([(NSObject *)obj isKindOfClass:UIImage.class]) [self shot:(UIImage *)obj];
            else self->_msg.text=@"圖片打不開，請重選。";
        });
    }];
}
- (void)paste {
    UIPasteboard *pb=UIPasteboard.generalPasteboard;
    if(pb.hasImages && pb.image){ UIImage *i=pb.image; [self reset]; [self shot:i]; return; }
    NSString *t=pb.string;
    if(!t.length){ _msg.text=@"剪貼簿沒有圖或文字（或沒按允許）。"; return; }
    if([t.lowercaseString hasPrefix:@"rider:"]){ NSURL *u=[NSURL URLWithString:t]; if(u){ [self openLink:u]; return; } }
    [self reset];
    if(RDIsUber(t)){ [self fillUber:RDUberRead(t)]; return; }
    _addr.text=t; [self run];
}

// ---------- 本機辨識 ----------
static NSArray *recognize(CGImageRef img, CGImagePropertyOrientation ori){ // @[@{t,box}] 由上到下
    VNRecognizeTextRequest *q=[VNRecognizeTextRequest new];
    q.recognitionLevel=VNRequestTextRecognitionLevelAccurate;
    q.recognitionLanguages=@[@"zh-Hant",@"en-US"];
    q.usesLanguageCorrection=NO;
    VNImageRequestHandler *h=[[VNImageRequestHandler alloc] initWithCGImage:img orientation:ori options:@{}];
    NSError *e=nil;
    if(![h performRequests:@[q] error:&e]) return nil;
    NSMutableArray *a=[NSMutableArray array];
    for(VNRecognizedTextObservation *o in q.results){
        NSString *t=[o topCandidates:1].firstObject.string;
        CGRect b=o.boundingBox;   // 原點在左下
        if(t) [a addObject:@{@"t":t, @"x":@(b.origin.x), @"y":@(1-CGRectGetMaxY(b)), @"h":@(b.size.height)}];
    }
    [a sortUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"y" ascending:YES]]];
    return a;
}
static NSArray *rows(NSArray *obs){ // 同一橫列併成一行
    NSMutableArray *groups=[NSMutableArray array];
    for(NSDictionary *o in obs){
        NSDictionary *f=[groups.lastObject firstObject];
        double mid=[o[@"y"] doubleValue]+[o[@"h"] doubleValue]/2;
        if(f && fabs(mid-([f[@"y"] doubleValue]+[f[@"h"] doubleValue]/2)) < 0.5*MIN([f[@"h"] doubleValue],[o[@"h"] doubleValue]))
            [groups.lastObject addObject:o];
        else [groups addObject:[NSMutableArray arrayWithObject:o]];
    }
    NSMutableArray *lines=[NSMutableArray array];
    for(NSMutableArray *g in groups){
        [g sortUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"x" ascending:YES]]];
        [lines addObject:[[g valueForKey:@"t"] componentsJoinedByString:@" "]];
    }
    return lines;
}
- (void)shot:(UIImage *)image {
    _msg.text=@"讀截圖中…";
    NSUInteger me=_seq;
    // 先重畫成正向
    UIGraphicsImageRendererFormat *fmt=[UIGraphicsImageRendererFormat new]; fmt.scale=1; fmt.opaque=YES;
    CGSize size=CGSizeMake(image.size.width*image.scale, image.size.height*image.scale);
    UIImage *up=[[[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *c){
        [image drawInRect:CGRectMake(0,0,size.width,size.height)];
    }];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0), ^{
        CGImageRef cg=up.CGImage;
        NSArray *obs=cg ? recognize(cg,kCGImagePropertyOrientationUp) : nil;
        // Uber 卡照 UberJudge 的讀法（不併列）；熊貓照原本併列
        NSString *raw=[[(obs ?: @[]) valueForKey:@"t"] componentsJoinedByString:@"\n"];
        if(RDIsUber(raw)){
            NSDictionary *u=RDUberRead(raw);
            dispatch_async(dispatch_get_main_queue(), ^{ if(me==self->_seq) [self fillUber:u]; });
            return;
        }
        NSString *text=[rows(obs ?: @[]) componentsJoinedByString:@"\n"];
        NSMutableDictionary *o=[RDOrder(text) mutableCopy];
        BOOL odd=[o[@"km"] doubleValue]>30;   // 可能漏小數點
        if(obs && (odd || ![o[@"km"] length] || ![o[@"income"] length])){
            // 金額那一列放大再讀一次
            for(NSDictionary *b in obs){
                if([b[@"t"] rangeOfString:@"$"].location==NSNotFound) continue;
                double H=CGImageGetHeight(cg), W=CGImageGetWidth(cg), y=[b[@"y"] doubleValue]*H, h=[b[@"h"] doubleValue]*H;
                CGImageRef cut=CGImageCreateWithImageInRect(cg,CGRectMake(0,MAX(0,y-h*0.4),W,h*1.8));
                if(!cut) continue;
                CGSize s=CGSizeMake(W*2,h*1.8*2);
                UIImage *big=[[[UIGraphicsImageRenderer alloc] initWithSize:s format:fmt] imageWithActions:^(UIGraphicsImageRendererContext *c){
                    [[UIImage imageWithCGImage:cut] drawInRect:CGRectMake(0,0,s.width,s.height)];
                }];
                CGImageRelease(cut);
                NSString *again=[rows(recognize(big.CGImage,kCGImagePropertyOrientationUp) ?: @[]) componentsJoinedByString:@" "];
                NSDictionary *o2=RDOrder(again);
                for(NSString *k in @[@"km",@"income"]) if(![o[k] length] && [o2[k] length]) o[k]=o2[k];
                // 放大後讀到同樣數字加上小數點，就用放大的
                if(odd && [[o2[@"km"] stringByReplacingOccurrencesOfString:@"." withString:@""] isEqualToString:o[@"km"]]) o[@"km"]=o2[@"km"];
                break;
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if(me!=self->_seq) return;
            if(!obs){ self->_msg.text=@"這張讀不了（系統辨識失敗），請重選或手動輸入。"; return; }
            [self fill:o];
        });
    });
}
- (void)fillUber:(NSDictionary *)o {
    [self platform:YES];
    _inc.text=o[@"amt"]; _bonus.text=o[@"bonus"]; [self setKm:o[@"km"]]; _min.text=o[@"min"];
    _stk.on=[o[@"addon"] boolValue]; _dbl=[o[@"dbl"] boolValue];
    _shopAddr.text=@"";
    [self shopName:o[@"shop"]];
    _addr.text=o[@"to"];
    NSMutableArray *miss=[NSMutableArray array];
    if(!_inc.text.length) [miss addObject:@"金額"];
    if(!_km.text.length) [miss addObject:@"公里"];
    if(!_min.text.length) [miss addObject:@"分鐘"];
    if(!_addr.text.length) [miss addObject:@"送餐地址"];
    NSString *note=miss.count ? [NSString stringWithFormat:@"沒讀到：%@。請在下面欄位補上再按查詢。",[miss componentsJoinedByString:@"、"]]
                              : @"Uber 單讀完了，請核對金額和門牌號碼。";
    if(_addr.text.length) [self run]; else [self render];
    _msg.text=note;
}
- (void)fill:(NSDictionary *)o {
    [self platform:NO];
    NSMutableArray *addr=[NSMutableArray array];
    for(NSString *a in o[@"addresses"]) [addr addObject:RDCleanAddress(a)];
    _addr.text=[addr componentsJoinedByString:@"\n"];
    _inc.text=[o[@"income"] doubleValue]>0 ? o[@"income"] : @"";
    [self setKm:[o[@"km"] doubleValue]>0 ? o[@"km"] : @""];
    _min.text=[o[@"minutes"] doubleValue]>0 ? o[@"minutes"] : @"";
    _stk.on=[o[@"stacked"] boolValue];
    NSMutableArray *miss=[NSMutableArray array];
    if(!_inc.text.length) [miss addObject:@"金額"];
    if(!_km.text.length) [miss addObject:@"App 公里"];
    if(!_min.text.length) [miss addObject:@"App 分鐘"];
    if(addr.count<2) [miss addObject:@"地址"];
    NSString *note=miss.count ? [NSString stringWithFormat:@"沒讀到：%@。請在下面欄位補上再按查詢。",[miss componentsJoinedByString:@"、"]]
                              : @"讀完了，請核對金額和門牌號碼。";
    if(addr.count) [self run]; else [self render];
    _msg.text=note;
}

// ---------- 查門牌 ----------
- (NSDictionary *)shard:(int)n {
    NSDictionary *d=_shards[@(n)];
    if(!d){
        NSString *p=[NSBundle.mainBundle pathForResource:[NSString stringWithFormat:@"d%d",n] ofType:@"json"];
        NSData *raw=p ? [NSData dataWithContentsOfFile:p] : nil;
        d=raw ? [NSJSONSerialization JSONObjectWithData:raw options:0 error:NULL] : nil;
        if(d) _shards[@(n)]=d;
    }
    return d;
}
- (void)run {
    _seq++; _last=nil; _route=nil; _busy=NO; _act=nil; _after=nil;
    [self openForm]; _fold=YES;
    [self empty:_sum]; [self empty:_out];
    NSString *raw=_addr.text ?: @"";
    if(RDIsUber(raw)){ [self fillUber:RDUberRead(raw)]; return; }
    BOOL uber=self.uber;
    if([raw rangeOfString:@"公里|每單收入|夾單" options:NSRegularExpressionSearch].location!=NSNotFound){
        NSDictionary *o=RDOrder(raw);
        if(![o[@"addresses"] count]){ _msg.text=@"文字裡找不到地址，請手動輸入。"; return; }
        [self fill:o]; return;
    }
    NSMutableArray *lines=[NSMutableArray array];
    for(NSString *l in [raw componentsSeparatedByString:@"\n"]){
        NSString *s=[l stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if(s.length && ![s hasPrefix:@"樓層"]) [lines addObject:s];
    }
    if(!lines.count){ [self render]; return; }
    NSString *shopAddr=[_shopAddr.text ?: @"" stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    BOOL pickup=!uber || shopAddr.length>0;   // Uber 沒填店家地址＝全部都是送餐
    if(uber && pickup) [lines insertObject:shopAddr atIndex:0];
    NSMutableArray *pts=[NSMutableArray array]; BOOL ok=lines.count>1 && pickup;
    NSUInteger i=0;
    for(NSString *l in lines){
        NSDictionary *q=RDParse(l);
        NSMutableArray *v=[NSMutableArray array];
        [v addObject:label([NSString stringWithFormat:@"%@：%@", (i==0 && pickup)?@"取餐":@"送餐", l],13,NO,UIColor.secondaryLabelColor)];
        NSArray *hits=nil; NSDictionary *d=nil;
        if(q[@"err"]) [v addObject:label(q[@"err"],15,NO,UIColor.systemOrangeColor)];
        else {
            d=[self shard:RDShard(q[@"road"])];
            if(!d) [v addObject:label(@"門牌資料讀取失敗（App 檔案不完整）。",15,NO,UIColor.systemRedColor)];
            else hits=RDLookup(d,q);
        }
        if(d && !hits.count){
            [v addObject:label(@"查無此門牌",20,YES,UIColor.systemRedColor)];
            [v addObject:label([@"判讀為：" stringByAppendingString:RDShow(q)],15,NO,nil)];
            [v addObject:label(d[q[@"road"]] ? @"資料裡有這條路，但沒有完全相符的巷弄號或行政區。請跟客人確認。"
                : [NSString stringWithFormat:@"資料裡沒有「%@」，請檢查路名和段。",q[@"road"]],14,NO,UIColor.systemOrangeColor)];
        }
        if(hits.count){
            NSUInteger ds=[NSSet setWithArray:[hits valueForKey:@"dist"]].count;
            if(ds>1) [v addObject:label(@"不同行政區有相同地址，請先確認是哪一區。",14,NO,UIColor.systemOrangeColor)];
            else if(hits.count>1) [v addObject:label([NSString stringWithFormat:@"同一門牌有 %lu 個不同點位，可能有多個出入口或棟別，請到現場確認。",(unsigned long)hits.count],14,NO,UIColor.systemOrangeColor)];
            for(NSDictionary *x in hits){
                NSString *c=[NSString stringWithFormat:@"%.6f,%.6f",[x[@"lat"] doubleValue],[x[@"lon"] doubleValue]]; // 只給導航用，不顯示
                [v addObject:label(RDShow(x),19,YES,nil)];
                if([x[@"n"] intValue]>1) [v addObject:label([NSString stringWithFormat:@"同點 %@ 筆門牌，多為樓層戶別",x[@"n"]],13,NO,UIColor.secondaryLabelColor)];
                if([x[@"area"] length]) [v addObject:label([@"地區：" stringByAppendingString:x[@"area"]],13,NO,nil)];
                if([x[@"gone"] boolValue]) [v addObject:label(@"市府資料註記建物已拆除。",14,NO,UIColor.systemRedColor)];
                NSString *gq=[@"台中市" stringByAppendingString:RDShow(x)];
                UIStackView *r=stack(YES);
                [r addArrangedSubview:button(@"導航",YES,^{ openWeb(RDNavURL(c)); })];
                [r addArrangedSubview:button(@"比對 Google 地址",NO,^{
                    openWeb(RDSearchURL(gq)); })];
                [v addObject:r];
            }
        } else if(i>0 || !pickup){ // 查不到完全相符：只能用地址文字導航，明講沒核對
            NSString *dest=l;
            [v addObject:button(@"用地址文字導航（未核對門牌）",NO,^{ openWeb(RDNavURL(dest)); })];
        }
        if([q[@"unit"] length] && hits.count) [v addObject:label([@"樓層或戶別：" stringByAppendingString:q[@"unit"]],14,NO,nil)];
        [_out addArrangedSubview:plate(v)];
        if(hits.count==1){
            [pts addObject:hits[0]];
            if(uber && pickup && i==0 && _shop.length){ // 只記店家地址
                NSMutableDictionary *m=[NSMutableDictionary dictionaryWithDictionary:[self.ud dictionaryForKey:@"shops"] ?: @{}];
                m[_shop]=shopAddr; [self.ud setObject:m forKey:@"shops"];
            }
        } else ok=NO;
        i++;
    }
    _last=ok ? @{@"count":@(lines.count), @"pts":[pts copy]} : @{@"count":@(lines.count)};
    _msg.text=@"請核對號碼跟訂單一樣。";
    [self render];
    [self route];
}

// ---------- 路線 ----------
- (void)fetch:(NSString *)url body:(NSData *)body done:(void (^)(NSData *))done {
    NSMutableURLRequest *r=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:url] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:7];
    [r setValue:@"rider-ios/1.0" forHTTPHeaderField:@"User-Agent"];
    if(body){ r.HTTPMethod=@"POST"; r.HTTPBody=body; }
    [[NSURLSession.sharedSession dataTaskWithRequest:r completionHandler:^(NSData *d, NSURLResponse *res, NSError *e){
        BOOL ok=!e && [res isKindOfClass:NSHTTPURLResponse.class] && ((NSHTTPURLResponse *)res).statusCode==200;
        dispatch_async(dispatch_get_main_queue(), ^{ done(ok ? d : nil); });
    }] resume];
}
- (void)here:(void (^)(NSDictionary *))done {
    if(!_loc){ _loc=[CLLocationManager new]; _loc.delegate=self; _loc.desiredAccuracy=kCLLocationAccuracyNearestTenMeters; }
    _locDone=[done copy];
    CLAuthorizationStatus s=_loc.authorizationStatus;
    if(s==kCLAuthorizationStatusDenied || s==kCLAuthorizationStatusRestricted){ [self located:nil]; return; }
    if(s==kCLAuthorizationStatusNotDetermined) [_loc requestWhenInUseAuthorization];
    else [_loc requestLocation];
    NSUInteger me=_seq;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,8*NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if(me==self->_seq) [self located:nil]; });
}
- (void)located:(NSDictionary *)p { void (^f)(NSDictionary *)=_locDone; _locDone=nil; if(f) f(p); }
- (void)locationManagerDidChangeAuthorization:(CLLocationManager *)m {
    if(!_locDone) return;
    CLAuthorizationStatus s=m.authorizationStatus;
    if(s==kCLAuthorizationStatusAuthorizedWhenInUse || s==kCLAuthorizationStatusAuthorizedAlways) [m requestLocation];
    else if(s!=kCLAuthorizationStatusNotDetermined) [self located:nil];
}
- (void)locationManager:(CLLocationManager *)m didUpdateLocations:(NSArray<CLLocation *> *)l {
    CLLocationCoordinate2D c=l.lastObject.coordinate;
    [self located:@{@"lat":@(c.latitude), @"lon":@(c.longitude)}];
}
- (void)locationManager:(CLLocationManager *)m didFailWithError:(NSError *)e { [self located:nil]; }

- (void)route {
    NSArray *pts=_last[@"pts"];
    if(!pts) return;
    _route=nil; _busy=NO;
    if(self.uber && (_stk.on || _dbl)){ [self render]; return; }
    if(!_auto.on){ [self render]; return; }
    NSUInteger me=++_seq;
    _busy=YES; [self render];
    void (^go)(NSDictionary *, NSString *)=^(NSDictionary *pos, NSString *bad){
        if(me!=self->_seq) return;
        NSArray *P=pos ? [@[pos] arrayByAddingObjectsFromArray:pts] : pts;
        void (^finish)(NSArray *, BOOL, BOOL, NSString *, double)=^(NSArray *legs, BOOL car, BOOL hw, NSString *warn, double sec){
            NSMutableArray *g=[legs mutableCopy];
            NSMutableDictionary *r=[NSMutableDictionary dictionaryWithDictionary:@{@"car":@(car), @"hw":@(hw), @"min":@(sec/60)}];
            if(g){
                if(pos){ r[@"toShop"]=g[0]; [g removeObjectAtIndex:0]; }
                r[@"road"]=[g valueForKeyPath:@"@sum.self"];
            }
            r[@"note"]=[[@[warn,bad] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"length > 0"]] componentsJoinedByString:@" "];
            self->_route=r; self->_busy=NO; [self render];
        };
        [self fetch:@"https://valhalla1.openstreetmap.de/route" body:RDValhallaBody(P) done:^(NSData *d){
            if(me!=self->_seq) return;
            NSDictionary *v=RDValhallaParse(d,P.count);
            if(v){ BOOL hw=[v[@"hw"] boolValue]; NSArray *t=v[@"sec"];
                finish(v[@"legs"],NO,hw,hw?@"這條路線含高速公路，機車不能走，公里數不要用。":@"",[[t valueForKeyPath:@"@sum.self"] doubleValue]); return; }
            [self fetch:RDOSRMURL(P) body:nil done:^(NSData *d2){
                if(me!=self->_seq) return;
                NSArray *g=RDOSRMParse(d2,P.count);
                if(g) finish(g,YES,NO,@"機車路線算不出來，以上是汽車路線。",RDOSRMSeconds(d2));
                else finish(nil,NO,NO,@"路線服務沒有回應，請改按「Google 路線」。",0);
            }];
        }];
    };
    if(_gps.on) [self here:^(NSDictionary *p){ go(p, p ? @"" : @"讀不到你的位置，只算店家到客人。"); }];
    else go(nil,@"");
}

// ---------- 判單牌 ----------
- (void)kmEdited { _fold=NO; _kmWarn=nil; [self render]; } // 自己改過就收掉提示
- (void)render {
    [self empty:_sum];
    if(_kmWarn) [_sum addArrangedSubview:plate(@[label(_kmWarn,17,YES,UIColor.systemOrangeColor)])];
    double inc=_inc.text.doubleValue, km=_km.text.doubleValue, mi=_min.text.doubleValue;
    int count=[_last[@"count"] intValue];
    BOOL uber=self.uber, multi=_stk.on || count>2 || (uber && _dbl);
    NSArray *pts=_last[@"pts"];
    double big=_big.text.doubleValue>0 ? _big.text.doubleValue : 280, mid=_mid.text.doubleValue>0 ? _mid.text.doubleValue : 250;
    NSNumber *road=_route[@"road"], *toShop=_route[@"toShop"];
    NSMutableDictionary *in=[NSMutableDictionary dictionaryWithDictionary:@{@"stacked":@(_stk.on), @"count":@(count), @"pts":@(pts!=nil),
        @"income":@(MAX(0,inc)), @"km":@(MAX(0,km)), @"minutes":@(MAX(0,mi)), @"car":@([_route[@"car"] boolValue]), @"hw":@([_route[@"hw"] boolValue]),
        @"busy":@(_busy), @"autoRoute":@(_auto.on), @"big":@(big), @"mid":@(MIN(mid,big))}];
    if(road) in[@"road"]=road;
    if(toShop) in[@"toShop"]=toShop;
    NSDictionary *v=uber ? RDUberVerdict(@{@"amt":@(MAX(0,inc)), @"bonus":@(_bonus.text.length ? _bonus.text.doubleValue : -1),
        @"min":@(mi), @"km":@(km), @"addon":@(_stk.on), @"dbl":@(_dbl), @"epoch":@(NSDate.date.timeIntervalSince1970),
        @"mode":@(_umode.selectedSegmentIndex), @"panda":@([self.ud stringForKey:@"upanda"].doubleValue),
        @"uber":@([self.ud stringForKey:@"uuber"].doubleValue), @"gap":@([self.ud stringForKey:@"ugap"].doubleValue),
        @"routeKm":@([road doubleValue]+[toShop doubleValue]), @"routeMin":@(road ? [_route[@"min"] doubleValue] : 0),
        @"toShop":@(toShop!=nil), @"car":@([_route[@"car"] boolValue]), @"hw":@([_route[@"hw"] boolValue]), @"busy":@(_busy),
        @"pickup":@(_shopAddr.text.length>0 && pts!=nil), @"autoRoute":@(_auto.on)}) : RDVerdict(in);
    if(v){
        NSString *tag=v[@"tag"];
        UIColor *c=([tag isEqualToString:@"肥單"] || [tag isEqualToString:@"接"]) ? UIColor.systemGreenColor :
            [tag isEqualToString:@"灰區"] ? UIColor.systemOrangeColor : [tag isEqualToString:@"不接"] ? UIColor.systemRedColor : [tag isEqualToString:@"普通"] ? UIColor.systemBlueColor :
            [tag isEqualToString:@"功德單"] ? UIColor.systemRedColor : UIColor.labelColor;
        NSMutableArray *views=[NSMutableArray arrayWithObject:label(tag,56,YES,c)];
        for(NSDictionary *l in v[@"lines"]) [views addObject:label(l[@"t"],15,NO,[l[@"bad"] boolValue]?UIColor.systemRedColor:nil)];
        [_sum addArrangedSubview:plate(views)];
        if(_fold && [@[@"肥單",@"普通",@"功德單",@"接",@"不接",@"灰區"] containsObject:tag]){ // 判出來才收
            _fold=NO; _form.hidden=YES; _more.hidden=NO; _title.hidden=YES;
            [self.view endEditing:YES];
            [_scroll setContentOffset:CGPointZero animated:NO];
        }
    }
    __weak typeof(self) w=self;
    if(!pts){ if(count>1) [_sum addArrangedSubview:label(@"有地址還沒確認，所以不算距離。",14,NO,UIColor.systemOrangeColor)]; }
    else {
        if(road && !multi){
            double r=road.doubleValue;
            [_sum addArrangedSubview:label([NSString stringWithFormat:@"店家到客人 %@ 公里（%@路線）",RDFixed1(r),[_route[@"car"] boolValue]?@"汽車":@"機車"],18,YES,nil)];
            if(toShop) [_sum addArrangedSubview:label([NSString stringWithFormat:@"你到店家 %@ 公里，全程 %@ 公里。",RDFixed1(toShop.doubleValue),RDFixed1(r+toShop.doubleValue)],15,NO,nil)];
            if(km>0){
                NSString *(^d)(double)=^(double x){ return fabs(km-x)<.05 ? @"一樣" : [NSString stringWithFormat:@"%@ %@ 公里",km>x?@"多":@"少",RDFixed1(fabs(km-x))]; };
                [_sum addArrangedSubview:label([NSString stringWithFormat:@"App 寫 %@ 公里，比店家到客人%@%@。",RDNumberText(km),d(r),
                    toShop ? [@"，比全程" stringByAppendingString:d(r+toShop.doubleValue)] : @""],15,NO,nil)];
                if(!toShop && km>r+.3) [_sum addArrangedSubview:label(@"多的部分可能是你到店家的路程。",13,NO,UIColor.secondaryLabelColor)];
            }
        }
        NSString *note=_route[@"note"];
        if(note.length){
            [_sum addArrangedSubview:label(note,13,NO,UIColor.secondaryLabelColor)];
            if(!road && !_busy) [_sum addArrangedSubview:button(@"重試算路線",NO,^{ [w route]; })];
        }
        NSString *(^c)(NSDictionary *)=^(NSDictionary *p){ return [NSString stringWithFormat:@"%.6f,%.6f",[p[@"lat"] doubleValue],[p[@"lon"] doubleValue]]; };
        NSMutableString *u=[NSMutableString stringWithFormat:@"https://www.google.com/maps/dir/?api=1&travelmode=two-wheeler&origin=%@&destination=%@",c(pts.firstObject),c(pts.lastObject)];
        if(pts.count>2){
            NSMutableArray *wp=[NSMutableArray array];
            for(NSUInteger i=1;i+1<pts.count;i++) [wp addObject:c(pts[i])];
            [u appendFormat:@"&waypoints=%@",RDEncode([wp componentsJoinedByString:@"|"])];
        }
        [_sum addArrangedSubview:button(@"Google 路線（全程）",NO,^{ openWeb(u); })];
    }
    if(inc>0 && !multi && pts){
        if(!_act){
            _act=[UITextField new]; _act.borderStyle=UITextBorderStyleRoundedRect; _act.keyboardType=UIKeyboardTypeDecimalPad; _act.placeholder=@"分鐘";
            _after=label(@"",14,NO,UIColor.systemOrangeColor);
            [_act addAction:[UIAction actionWithHandler:^(UIAction *a){ [w after]; }] forControlEvents:UIControlEventEditingChanged];
        }
        [_sum addArrangedSubview:[self titled:uber ? @"送完後查有沒有少給：接單到完成幾分鐘（自動扣掉加成比）" : @"送完後查有沒有少給：接單到完成幾分鐘（收入改成基本報酬再比）" view:_act]];
        [_sum addArrangedSubview:_after];
        [self after];
    }
}
- (void)after {
    _after.text=self.uber ? RDUberAfter(NSDate.date.timeIntervalSince1970,_inc.text.doubleValue-_bonus.text.doubleValue,_act.text.doubleValue)
                          : RDAfter(_inc.text.doubleValue,_act.text.doubleValue);
}
@end

@interface RDApp : UIResponder <UIApplicationDelegate>
@property (nonatomic,strong) UIWindow *window;
@end
@implementation RDApp { RDMain *_main; }
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    _main=[RDMain new];
    self.window.rootViewController=_main;
    [self.window makeKeyAndVisible];
    return YES;
}
- (BOOL)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary *)o { [_main openLink:url]; return YES; }
@end

int main(int argc, char **argv){ @autoreleasepool { return UIApplicationMain(argc,argv,nil,NSStringFromClass(RDApp.class)); } }
