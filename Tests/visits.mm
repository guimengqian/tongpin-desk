#import "VisitCore.h"
#include <cassert>

static NSDictionary *decode(id object,NSTimeInterval now){return BDVisitDecode([NSJSONSerialization dataWithJSONObject:object options:NSJSONWritingFragmentsAllowed error:nil],now,nil);}
static void reject(NSDictionary *base,NSString *key,id value,NSTimeInterval now){NSMutableDictionary *p=[base mutableCopy];p[key]=value;assert(!decode(p,now));}
int main(){@autoreleasepool{
    NSTimeInterval now=1800000000;
    NSDictionary *p=BDVisitCreate(@"测试朋友（模拟）",@"dong",@"fight",@"下班去吃饭？\n我带着小骨头来催你啦。",now,nil);
    assert(p&&[BDVisitDecode(BDVisitEncode(p),now,nil) isEqual:p]);
    for(id value in @[@[],@{},@1,NSNull.null])assert(!decode(value,now));
    reject(p,@"version",@YES,now);reject(p,@"version",@2,now);reject(p,@"version",@"1",now);
    reject(p,@"id",@"not-a-uuid",now);reject(p,@"id",@[],now);
    reject(p,@"kind",@"execute",now);reject(p,@"kind",NSNull.null,now);
    reject(p,@"name",@" \t ",now);reject(p,@"name",@"朋友\n老板",now);
    reject(p,@"name",[@"字" stringByPaddingToLength:33 withString:@"字" startingAtIndex:0],now);
    reject(p,@"message",@" \n\t",now);reject(p,@"message",@[],now);
    reject(p,@"message",[@"字" stringByPaddingToLength:501 withString:@"字" startingAtIndex:0],now);
    reject(p,@"message",[NSString stringWithFormat:@"a%Cb",(unichar)1],now);
    reject(p,@"character",@"kurocat",now);reject(p,@"scene",@"shell",now);
    reject(p,@"created",@YES,now);reject(p,@"created",@"1800000000",now);
    reject(p,@"created",@(now+121),now);reject(p,@"created",@(now-901),now);
    assert(decode(p,now+900));assert(!decode(p,now+901));
    NSMutableDictionary *max=[p mutableCopy];max[@"name"]=[@"字" stringByPaddingToLength:32 withString:@"字" startingAtIndex:0];max[@"message"]=[@"字" stringByPaddingToLength:500 withString:@"字" startingAtIndex:0];assert(decode(max,now));
    for(NSString *c in @[@"dong",@"nailong",@"usagi"])for(NSString *s in @[@"desk",@"disco",@"swim",@"slack",@"lounge",@"snack",@"meltdown",@"fight"])assert(BDVisitCreate(@"模拟",c,s,@"你好",now,nil));
    NSMutableDictionary *extra=[p mutableCopy];extra[@"command"]=@"rm";extra[@"secret"]=@"never transfer";extra[@"id"]=[p[@"id"] lowercaseString];NSDictionary *clean=decode(extra,now);assert(clean.count==8&&!clean[@"command"]&&!clean[@"secret"]&&[clean[@"id"] isEqual:p[@"id"]]);
    assert(!BDVisitDecode([NSMutableData dataWithLength:8193],now,nil));assert(!BDVisitDecode([@"broken" dataUsingEncoding:NSUTF8StringEncoding],now,nil));
    for(NSString *kind in @[@"delivered",@"seen",@"returned",@"busy"]){NSDictionary *r=decode(BDVisitReceipt(p[@"id"],kind),now);assert(r.count==3);}
    BDVisitLedger *ledger=[BDVisitLedger new];
    assert([ledger receiveVisit:p peer:@"A" now:now]);assert(![ledger receiveVisit:clean peer:@"A" now:now]);assert([ledger receiveVisit:p peer:@"B" now:now]);assert([ledger receiveVisit:p peer:@"A" now:now+1801]);
    [ledger sentVisit:p peer:@"A" now:now];[ledger sentVisit:p peer:@"B" now:now];
    assert(![ledger receiveReceipt:BDVisitReceipt(p[@"id"],@"seen") peer:@"stranger"]);
    assert([ledger receiveReceipt:BDVisitReceipt(p[@"id"],@"seen") peer:@"A"]);assert(![ledger receiveReceipt:BDVisitReceipt(p[@"id"],@"delivered") peer:@"A"]);
    [ledger deliveryFailed:p[@"id"] peer:@"B"];assert([ledger.outgoing[0][@"state"] isEqual:@"seen"]&&[ledger.outgoing[1][@"state"] isEqual:@"uncertain"]);
    assert([ledger receiveReceipt:BDVisitReceipt(p[@"id"],@"delivered") peer:@"B"]);assert([ledger receiveReceipt:BDVisitReceipt(p[@"id"],@"returned") peer:@"A"]);assert(![ledger receiveReceipt:BDVisitReceipt(p[@"id"],@"busy") peer:@"A"]);
    NSDictionary *q=BDVisitCreate(@"模拟",@"usagi",@"disco",@"嗨",now,nil);[ledger sentVisit:q peer:@"C" now:now];assert(![ledger tick:now+30]);assert([ledger tick:now+31]);assert([ledger receiveReceipt:BDVisitReceipt(q[@"id"],@"seen") peer:@"C"]);
    NSDictionary *r=BDVisitCreate(@"模拟",@"nailong",@"desk",@"嗨",now,nil);[ledger sentVisit:r peer:@"D" now:now];[ledger disconnected:@"D"];assert([ledger.outgoing.lastObject[@"state"] isEqual:@"uncertain"]);
    BDVisitLedger *bounded=[BDVisitLedger new];for(int i=0;i<256;i++){NSDictionary *v=BDVisitCreate(@"模拟",@"dong",@"desk",@"嗨",now,nil);assert([bounded receiveVisit:v peer:@"A" now:now]);[bounded sentVisit:v peer:@"A" now:now];}assert(bounded.outgoing.count==50);assert(![bounded receiveVisit:q peer:@"A" now:now]);assert([bounded receiveVisit:q peer:@"A" now:now+1801]);
    puts("Visit protocol and receipts passed: strict text-only payloads, limits, expiry, UUID normalization, duplicate bounds, peer isolation, monotonic states and late-receipt recovery.");
}}
