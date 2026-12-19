#import "Commands.h"
#include <map>
#include <set>
#include <vector>
#include <string>

NSString *contextName(Context c) {
    switch(c) {
        case Context::Auto:return @"自动跟随";
        case Context::Write:return @"专注写作";
        case Context::Review:return @"阅读审阅";
        case Context::Meeting:return @"开会";
        case Context::Rest:return @"休息";
    }
}
NSString *actionName(Action a){
    switch(a){
        case Action::Think:return @"停爪思考"; case Action::Type:return @"敲键盘";
        case Action::Read:return @"阅读";case Action::Reference:return @"对照资料";
        case Action::Meeting:return @"开会";case Action::Rest:return @"工位小憩";
        case Action::Away:return @"打盹";case Action::Return:return @"回到工位";
    }
}
namespace {
using Terms=std::set<std::string>;
Terms grams(NSString *s) {
    Terms terms;
    for(NSUInteger i=0;i<s.length;i++){
        unichar ch=[s characterAtIndex:i];
        if(![[NSCharacterSet letterCharacterSet] characterIsMember:ch])continue;
        for(NSUInteger n=1;n<=3 && i+n<=s.length;n++){
            if(![[NSCharacterSet letterCharacterSet] characterIsMember:[s characterAtIndex:i+n-1]])break;
            terms.emplace([[s substringWithRange:NSMakeRange(i,n)] UTF8String]);
        }
    }
    return terms;
}

struct IntentIndex {
    std::vector<std::pair<Context,Terms>> examples;
    std::map<std::string,double> weights;
    IntentIndex(){
        auto add=[&](Context context,NSString *phrases) {
            for(NSString *phrase in [phrases componentsSeparatedByString:@"|"]){
                auto terms=grams(phrase);
                for(auto &t:terms)weights[t]++;
                examples.emplace_back(context,std::move(terms));
            }
        };
        add(Context::Review,@"审方案|看方案|阅读材料|看材料|审阅文档|读文档|看文档|校对稿子|校稿|看论文|看书|审稿|读报告|看报告|核对资料|查资料|翻资料|看代码|读代码|研究文献|审合同|阅读|review|reading");
        add(Context::Write,@"写方案|写代码|编程|写稿|写作|改稿|写文档|写报告|写论文|写材料|开始工作|专心工作|专注|做设计|写程序|coding|writing|focus");
        add(Context::Meeting,@"开会|开个会|参加会议|视频会议|听会|线上会议|进会|组会|例会|晨会|周会|开视频会|开个视频会|开讨论会|meeting");
        add(Context::Rest,@"休息|歇会|歇一会|歇一下|午休|小憩|休息一下|去吃饭|下班|伸个懒腰|break");
        add(Context::Auto,@"自动|自动跟随|跟随我|恢复跟随|继续跟着我|恢复自动|结束会议|会议结束|开完会了|解除专注|回到工位|auto");
        for(auto &[t,w]:weights) w=1+std::log((1.+examples.size())/(1.+w));
    }
    std::optional<Context> match(NSString *text) const {
        Terms input=grams(text);double norm=0;
        for(auto &t:input){auto it=weights.find(t);norm+=it==weights.end()?5.:it->second;}
        std::map<Context,double> scores;
        for(auto &[context,terms]:examples){
            double matched=0,total=0;int shared=0;
            for(auto &t:terms){double w=weights.at(t);total+=w;if(input.count(t)){matched+=w;shared++;}}
            if(shared<2)continue;
            double score=matched/std::sqrt(total*std::max(1.,norm));
            scores[context]=std::max(scores[context],score);
        }
        Context result=Context::Auto;double first=0,second=0;
        for(auto [c,s]:scores){if(s>first){second=first;first=s;result=c;}else second=std::max(second,s);}
        if(first<.26 || first-second<.045)return std::nullopt;
        return result;
    }
};
int chineseNumber(NSString *s) {
    if(s.length==0)return 0;
    if([s characterAtIndex:0]>='0' && [s characterAtIndex:0]<='9')return (int)s.integerValue;
    NSDictionary *digits=@{@"零":@0,@"一":@1,@"二":@2,@"两":@2,@"三":@3,@"四":@4,@"五":@5,@"六":@6,@"七":@7,@"八":@8,@"九":@9};
    int value=0,part=0;
    for(NSUInteger i=0;i<s.length;i++){
        NSString *ch=[s substringWithRange:NSMakeRange(i,1)];
        if([ch isEqual:@"十"]||[ch isEqual:@"百"]){value+=std::max(part,1)*([ch isEqual:@"十"]?10:100);part=0;}
        else part=[digits[ch] intValue];
    }
    return value+part;
}
}
std::optional<Command> understand(NSString *input){
    if(input.length==0||input.length>180)return std::nullopt;
    NSString *text=[[input lowercaseString] stringByReplacingOccurrencesOfString:@" " withString:@""];
    static NSRegularExpression *negative=[NSRegularExpression regularExpressionWithPattern:@"[不没别勿]|取消" options:0 error:nil];
    if([negative firstMatchInString:text options:0 range:NSMakeRange(0,text.length)])return std::nullopt;
    static NSRegularExpression *duration=[NSRegularExpression regularExpressionWithPattern:@"(半|[0-9零一二两三四五六七八九十百]+)(个?小时|分钟|钟头|分|hours?|hrs?|mins?)" options:0 error:nil];
    int minutes=0;NSArray *matches=[duration matchesInString:text options:0 range:NSMakeRange(0,text.length)];
    for(NSTextCheckingResult *m in matches){
        NSString *n=[text substringWithRange:[m rangeAtIndex:1]],*unit=[text substringWithRange:[m rangeAtIndex:2]];
        BOOL hour=[unit containsString:@"时"]||[unit containsString:@"钟头"]||[unit hasPrefix:@"h"];
        if([n isEqual:@"半"]&&!hour)return std::nullopt;
        int number=[n isEqual:@"半"]?30:chineseNumber(n);
        if(number<=0||number>720)return std::nullopt;
        minutes += ([n isEqual:@"半"]?30:number*(hour?60:1));
    }
    if(minutes>720)return std::nullopt;
    NSString *phrase=[duration stringByReplacingMatchesInString:text options:0 range:NSMakeRange(0,text.length) withTemplate:@""];
    for(NSString *filler in @[@"接下来",@"陪我",@"我要",@"帮我",@"我想",@"开始",@"一会儿",@"现在",@"请你"]){
        phrase=[phrase stringByReplacingOccurrencesOfString:filler withString:@""];
    }
    static const IntentIndex index;
    auto context=index.match(phrase);
    if(!context)return std::nullopt;
    return Command{*context,*context==Context::Auto?0:minutes};
}

