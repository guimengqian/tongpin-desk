#import "VisitCore.h"
#include <cmath>

static NSDictionary *fail(NSError **error, NSString *message) {
    if(error)*error=[NSError errorWithDomain:@"BeagleDesk.Visit" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];
    return nil;
}
static BOOL stringWithin(id value, NSUInteger limit) {
    return [value isKindOfClass:NSString.class] && [value length]>0 && [value length]<=limit;
}
static BOOL validText(NSString *s) {
    for(NSUInteger i=0;i<s.length;i++){unichar c=[s characterAtIndex:i];if((c<32&&c!=10&&c!=9)||c==127)return NO;}
    return YES;
}
static BOOL number(id value){return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID();}
static NSDictionary *validated(id p, NSTimeInterval now, NSError **error) {
    if(![p isKindOfClass:NSDictionary.class] || !number(p[@"version"]) || [p[@"version"] doubleValue]!=1)
        return fail(error,@"这份带话文件的版本不受支持。");
    NSUUID *uuid=stringWithin(p[@"id"],36)?[[NSUUID alloc] initWithUUIDString:p[@"id"]]:nil;
    if(!uuid)return fail(error,@"带话编号无效。");
    NSString *kind=p[@"kind"];
    if([@[@"delivered",@"seen",@"returned",@"busy"] containsObject:kind])return @{@"version":@1,@"kind":kind,@"id":uuid.UUIDString};
    if(![kind isEqual:@"visit"])return fail(error,@"不支持这类带话内容。");
    if(!stringWithin(p[@"name"],32)||!validText(p[@"name"])||![p[@"name"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length||[p[@"name"] rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location!=NSNotFound)
        return fail(error,@"带话人的昵称应为 1–32 字。");
    if(!stringWithin(p[@"message"],500)||!validText(p[@"message"])||![p[@"message"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)
        return fail(error,@"请填写 1–500 字的带话内容。");
    if(![@[@"dong",@"nailong",@"usagi"] containsObject:p[@"character"]] || ![@[@"desk",@"disco",@"swim",@"slack",@"lounge",@"snack",@"meltdown",@"fight"] containsObject:p[@"scene"]])
        return fail(error,@"这只宠物或动作暂不支持，请更新双方的同频工位。");
    if(!number(p[@"created"])||!std::isfinite([p[@"created"] doubleValue])||[p[@"created"] doubleValue]>now+120||now-[p[@"created"] doubleValue]>900)
        return fail(error,@"带话已超过 15 分钟或电脑时间不一致，请重新发送。");
    return @{@"version":@1,@"kind":@"visit",@"id":uuid.UUIDString,@"name":p[@"name"],@"message":p[@"message"],@"character":p[@"character"],@"scene":p[@"scene"],@"created":p[@"created"]};
}
NSDictionary *BDVisitCreate(NSString *name,NSString *character,NSString *scene,NSString *message,NSTimeInterval now,NSError **error) {
    NSDictionary *p=@{@"version":@1,@"kind":@"visit",@"id":NSUUID.UUID.UUIDString,@"name":name?:@"",@"character":character?:@"",@"scene":scene?:@"",@"message":[(message?:@"") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet],@"created":@(now)};
    return validated(p,now,error);
}
NSDictionary *BDVisitDecode(NSData *data,NSTimeInterval now,NSError **error) {
    if(!data.length||data.length>8192)return fail(error,@"带话文件过大或为空，请让朋友重新发送。");
    id p=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];return validated(p,now,error);
}
NSData *BDVisitEncode(NSDictionary *packet){return packet?[NSJSONSerialization dataWithJSONObject:packet options:NSJSONWritingSortedKeys error:nil]:nil;}
NSDictionary *BDVisitReceipt(NSString *identifier,NSString *kind){return @{@"version":@1,@"kind":kind,@"id":identifier};}

@implementation BDVisitLedger {
    NSMutableDictionary<NSString *,NSNumber *> *_received;
    NSMutableArray<NSMutableDictionary *> *_sent;
}
- (instancetype)init {if((self=[super init])){_received=[NSMutableDictionary new];_sent=[NSMutableArray new];}return self;}
- (NSArray *)outgoing {NSMutableArray *copy=[NSMutableArray new];for(NSDictionary *r in _sent)[copy addObject:[r copy]];return copy;}
- (BOOL)receiveVisit:(NSDictionary *)packet peer:(NSString *)peer now:(NSTimeInterval)now {
    if(![packet[@"kind"] isEqual:@"visit"])return NO;
    NSString *key=[peer stringByAppendingString:packet[@"id"]];
    for(NSString *k in _received.allKeys)if(now-_received[k].doubleValue>1800)[_received removeObjectForKey:k];
    if(_received[key])return NO;
    if(_received.count>=256)return NO;
    _received[key]=@(now);return YES;
}
- (void)sentVisit:(NSDictionary *)packet peer:(NSString *)peer now:(NSTimeInterval)now {
    [_sent addObject:[@{@"id":packet[@"id"],@"peer":peer,@"name":packet[@"name"],@"message":packet[@"message"],@"state":@"sending",@"created":@(now)} mutableCopy]];
    if(_sent.count>50)[_sent removeObjectAtIndex:0];
}
- (BOOL)receiveReceipt:(NSDictionary *)packet peer:(NSString *)peer {
    NSDictionary *ranks=@{@"sending":@0,@"uncertain":@0,@"delivered":@1,@"seen":@2,@"returned":@3,@"busy":@3};
    for(NSMutableDictionary *r in _sent)if([r[@"id"] isEqual:packet[@"id"]]&&[r[@"peer"] isEqual:peer]){
        NSString *kind=packet[@"kind"];
        if(!ranks[kind]||[kind isEqual:@"sending"]||[kind isEqual:@"uncertain"]||[ranks[kind] intValue]<=[ranks[r[@"state"]] intValue])return NO;
        r[@"state"]=kind;return YES;
    }return NO;
}
- (void)deliveryFailed:(NSString *)identifier peer:(NSString *)peer {for(NSMutableDictionary *r in _sent)if([r[@"peer"] isEqual:peer]&&[r[@"id"] isEqual:identifier]&&[r[@"state"] isEqual:@"sending"])r[@"state"]=@"uncertain";}
- (void)disconnected:(NSString *)peer {for(NSMutableDictionary *r in _sent)if([r[@"peer"] isEqual:peer])[self deliveryFailed:r[@"id"] peer:peer];}
- (BOOL)tick:(NSTimeInterval)now {BOOL changed=NO;for(NSMutableDictionary *r in _sent)if([r[@"state"] isEqual:@"sending"]&&now-[r[@"created"] doubleValue]>30){r[@"state"]=@"uncertain";changed=YES;}return changed;}
@end
