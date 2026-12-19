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
    if([kind isEqual:@"played"]){if(![@[@"paw",@"duel",@"crown",@"peace"] containsObject:p[@"result"]])return fail(error,@"见面结果无效。");return @{@"version":@1,@"kind":kind,@"id":uuid.UUIDString,@"result":p[@"result"]};}
    if([@[@"delivered",@"seen",@"returned",@"busy",@"gifted"] containsObject:kind])return @{@"version":@1,@"kind":kind,@"id":uuid.UUIDString};
    if(![kind isEqual:@"visit"])return fail(error,@"不支持这类带话内容。");
    if(!stringWithin(p[@"name"],32)||!validText(p[@"name"])||![p[@"name"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length||[p[@"name"] rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location!=NSNotFound)
        return fail(error,@"带话人的昵称应为 1–32 字。");
    if(!stringWithin(p[@"message"],500)||!validText(p[@"message"])||![p[@"message"] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)
        return fail(error,@"请填写 1–500 字的带话内容。");
    if(![@[@"dong",@"nailong",@"usagi"] containsObject:p[@"character"]] || ![@[@"desk",@"disco",@"swim",@"slack",@"lounge",@"snack",@"meltdown",@"fight"] containsObject:p[@"scene"]])
        return fail(error,@"这只宠物或动作暂不支持，请更新双方的同频工位。");
    if(!number(p[@"created"])||!std::isfinite([p[@"created"] doubleValue])||[p[@"created"] doubleValue]>now+120||now-[p[@"created"] doubleValue]>900)
        return fail(error,@"带话已超过 15 分钟或电脑时间不一致，请重新发送。");
    NSString *gift=p[@"gift"]?:@"none";
    if(![@[@"none",@"coffee",@"cookie"] containsObject:gift])return fail(error,@"这份小礼物暂不支持，请更新双方的同频工位。");
    NSString *encounter=p[@"encounter"]?:@"paw";
    if(![@[@"paw",@"duel",@"crown"] containsObject:encounter])return fail(error,@"这段见面玩法暂不支持，请更新双方的同频工位。");
    NSMutableDictionary *clean=[@{@"version":@1,@"kind":@"visit",@"id":uuid.UUIDString,@"name":p[@"name"],@"message":p[@"message"],@"character":p[@"character"],@"scene":p[@"scene"],@"created":p[@"created"]} mutableCopy];
    if(![gift isEqual:@"none"])clean[@"gift"]=gift;if(p[@"encounter"])clean[@"encounter"]=encounter;return clean;
}
NSDictionary *BDVisitCreate(NSString *name,NSString *character,NSString *scene,NSString *message,NSTimeInterval now,NSError **error) {
    return BDVisitCreateWithGift(name,character,scene,message,@"none",now,error);
}
NSDictionary *BDVisitCreateWithGift(NSString *name,NSString *character,NSString *scene,NSString *message,NSString *gift,NSTimeInterval now,NSError **error) {
    NSDictionary *p=@{@"version":@1,@"kind":@"visit",@"id":NSUUID.UUID.UUIDString,@"name":name?:@"",@"character":character?:@"",@"scene":scene?:@"",@"message":[(message?:@"") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet],@"gift":gift?:@"none",@"created":@(now)};
    return validated(p,now,error);
}
NSString *BDVisitGiftName(NSString *gift){return [gift isEqual:@"coffee"]?@"☕️ 一杯咖啡":[gift isEqual:@"cookie"]?@"🍪 一块饼干":@"不带礼物";}
NSString *BDVisitEncounterName(NSString *encounter){return [encounter isEqual:@"duel"]?@"小骨头叫阵":[encounter isEqual:@"crown"]?@"跳到头顶":@"碰爪问好";}
NSDictionary *BDVisitCreateEncounter(NSString *name,NSString *character,NSString *scene,NSString *message,NSString *gift,NSString *encounter,NSTimeInterval now,NSError **error){NSDictionary *p=BDVisitCreateWithGift(name,character,scene,message,gift,now,error);if(!p)return nil;NSMutableDictionary *draft=[p mutableCopy];draft[@"encounter"]=encounter?:@"paw";return validated(draft,now,error);}
NSDictionary *BDVisitResultReceipt(NSString *identifier,NSString *result){return @{@"version":@1,@"kind":@"played",@"id":identifier,@"result":result};}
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
    [_sent addObject:[@{@"id":packet[@"id"],@"peer":peer,@"name":packet[@"name"],@"message":packet[@"message"],@"gift":packet[@"gift"]?:@"none",@"claimed":@NO,@"state":@"sending",@"created":@(now)} mutableCopy]];
    if(_sent.count>50)[_sent removeObjectAtIndex:0];
}
- (BOOL)receiveReceipt:(NSDictionary *)packet peer:(NSString *)peer {
    NSDictionary *ranks=@{@"sending":@0,@"uncertain":@0,@"delivered":@1,@"seen":@2,@"returned":@3,@"busy":@3};
    for(NSMutableDictionary *r in _sent)if([r[@"id"] isEqual:packet[@"id"]]&&[r[@"peer"] isEqual:peer]){
        NSString *kind=packet[@"kind"];
        if([kind isEqual:@"played"]){if(r[@"result"]||![@[@"paw",@"duel",@"crown",@"peace"] containsObject:packet[@"result"]])return NO;r[@"result"]=packet[@"result"];return YES;}
        if([kind isEqual:@"gifted"]){if([r[@"claimed"] boolValue]||[r[@"gift"] isEqual:@"none"])return NO;r[@"claimed"]=@YES;return YES;}
        if(!ranks[kind]||[kind isEqual:@"sending"]||[kind isEqual:@"uncertain"]||[ranks[kind] intValue]<=[ranks[r[@"state"]] intValue])return NO;
        r[@"state"]=kind;return YES;
    }return NO;
}
- (void)deliveryFailed:(NSString *)identifier peer:(NSString *)peer {for(NSMutableDictionary *r in _sent)if([r[@"peer"] isEqual:peer]&&[r[@"id"] isEqual:identifier]&&[r[@"state"] isEqual:@"sending"])r[@"state"]=@"uncertain";}
- (void)disconnected:(NSString *)peer {for(NSMutableDictionary *r in _sent)if([r[@"peer"] isEqual:peer])[self deliveryFailed:r[@"id"] peer:peer];}
- (BOOL)tick:(NSTimeInterval)now {BOOL changed=NO;for(NSMutableDictionary *r in _sent)if([r[@"state"] isEqual:@"sending"]&&now-[r[@"created"] doubleValue]>30){r[@"state"]=@"uncertain";changed=YES;}return changed;}
@end

@implementation BDVisitInbox {
    NSUserDefaults *_defaults;
    NSMutableArray<NSMutableDictionary *> *_entries;
    NSMutableDictionary<NSString *,NSString *> *_targets;
}
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    if((self=[super init])){
        _defaults=defaults;_entries=[NSMutableArray new];_targets=[NSMutableDictionary new];
        id saved=[defaults objectForKey:@"BeagleDesk.VisitInboxV1"];
        if([saved isKindOfClass:NSArray.class])for(id item in saved){
            if(_entries.count>=50)break;
            if(![item isKindOfClass:NSDictionary.class]||!stringWithin(item[@"key"],180)||!number(item[@"received"])||!std::isfinite([item[@"received"] doubleValue]))continue;
            id packet=item[@"packet"];if(![packet isKindOfClass:NSDictionary.class]||!number(packet[@"created"]))continue;
            NSDictionary *clean=BDVisitDecode(BDVisitEncode(packet),[packet[@"created"] doubleValue],nil);
            if(![clean[@"kind"] isEqual:@"visit"])continue;
            BOOL duplicate=NO;for(NSDictionary *e in _entries)if([e[@"key"] isEqual:item[@"key"]])duplicate=YES;if(duplicate)continue;
            [_entries addObject:[@{@"key":item[@"key"],@"packet":clean,@"received":item[@"received"],@"seen":@([item[@"seen"] isKindOfClass:NSNumber.class]&&[item[@"seen"] boolValue]),@"claimed":@([item[@"claimed"] isKindOfClass:NSNumber.class]&&[item[@"claimed"] boolValue]&&clean[@"gift"]!=nil)} mutableCopy]];
        }
    }return self;
}
- (NSArray *)entries {NSMutableArray *copy=[NSMutableArray new];for(NSDictionary *e in _entries)[copy addObject:[e copy]];return copy;}
- (NSUInteger)unreadCount {NSUInteger count=0;for(NSDictionary *e in _entries)if(![e[@"seen"] boolValue])count++;return count;}
- (void)save {[_defaults setObject:self.entries forKey:@"BeagleDesk.VisitInboxV1"];}
- (NSString *)recordVisit:(NSDictionary *)packet peer:(NSString *)peer now:(NSTimeInterval)now {
    if(!std::isfinite(now)||peer.length>128)return nil;
    NSDictionary *clean=BDVisitDecode(BDVisitEncode(packet),now,nil);if(![clean[@"kind"] isEqual:@"visit"])return nil;
    NSString *key=[NSString stringWithFormat:@"%@:%@",peer.length?peer:@"file",clean[@"id"]];
    if(peer.length)_targets[key]=peer;
    for(NSDictionary *e in _entries)if([e[@"key"] isEqual:key])return key;
    [_entries insertObject:[@{@"key":key,@"packet":clean,@"received":@(now),@"seen":@NO,@"claimed":@NO} mutableCopy] atIndex:0];
    if(_entries.count>50){[_targets removeObjectForKey:_entries.lastObject[@"key"]];[_entries removeLastObject];}[self save];return key;
}
- (BOOL)markSeen:(NSString *)key {for(NSMutableDictionary *e in _entries)if([e[@"key"] isEqual:key]){if([e[@"seen"] boolValue])return NO;e[@"seen"]=@YES;[self save];return YES;}return NO;}
- (BOOL)claimGift:(NSString *)key {for(NSMutableDictionary *e in _entries)if([e[@"key"] isEqual:key]){if([e[@"claimed"] boolValue]||!e[@"packet"][@"gift"])return NO;e[@"claimed"]=@YES;[self save];return YES;}return NO;}
- (NSString *)targetForKey:(NSString *)key {return key?_targets[key]:nil;}
- (void)removeEntry:(NSString *)key {for(NSMutableDictionary *e in [_entries copy])if([e[@"key"] isEqual:key])[_entries removeObject:e];[_targets removeObjectForKey:key];[self save];}
@end
