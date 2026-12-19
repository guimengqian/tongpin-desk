#import "TaskEngine.h"
#include <cassert>
#include <sys/resource.h>
#include <signal.h>
@interface BDTaskEngine (PersistenceTest)
- (void)publish;
@end
@interface TestConfig : BDConfig
@property NSMutableDictionary *keys;
@property BOOL failSave;
@property NSString *failAccount;
@end
@implementation TestConfig
- (BOOL)save:(NSError **)error {if(self.failSave){if(error)*error=[NSError errorWithDomain:@"test" code:2 userInfo:@{NSLocalizedDescriptionKey:@"disk failure"}];return NO;}return [super save:error];}
- (NSString *)secret:(NSString *)account {return self.keys[account];}
- (BOOL)setSecret:(NSString *)value account:(NSString *)account error:(NSError **)error {if([self.failAccount isEqual:account]){if(error)*error=[NSError errorWithDomain:@"test" code:1 userInfo:@{NSLocalizedDescriptionKey:@"key failure"}];return NO;}self.keys[account]=value;return YES;}
@end
@interface OtherConnector : NSObject <BDConnector>
@property int writes;
@end
@implementation OtherConnector
- (NSString *)identifier {return @"other";}
- (NSArray *)tools {return @[@{@"type":@"function",@"function":@{@"name":@"other_write",@"description":@"test channel",@"parameters":@{@"type":@"object",@"properties":@{},@"required":@[]}}}];}
- (void)execute:(NSString *)tool arguments:(NSDictionary *)arguments completion:(BDResult)completion {_writes++;completion(@{@"ok":@YES},nil);}
- (void)cancel {}
@end
@interface FakeHTTP : NSObject <BDTransport>
@property NSMutableArray *requests;
@property NSMutableArray *responses;
@property NSMutableArray *held;
@property BOOL hold;
@property int cancelled;
@end
@implementation FakeHTTP
- (instancetype)init {if((self=[super init])){_requests=[NSMutableArray array];_responses=[NSMutableArray array];_held=[NSMutableArray array];}return self;}
- (id)request:(NSURLRequest *)request completion:(BDResult)done {[_requests addObject:request];if(_hold){[_held addObject:[done copy]];return request;}assert(_responses.count);id next=_responses.firstObject;[_responses removeObjectAtIndex:0];dispatch_async(dispatch_get_main_queue(),^{if([next isKindOfClass:NSError.class])done(nil,next);else done(next,nil);});return request;}
- (void)cancel:(id)handle {_cancelled++;}
@end
static NSDictionary *answer(NSString *text){return @{@"choices":@[@{@"message":@{@"content":text}}]};}
static NSDictionary *call(NSString *name,NSDictionary *args){return @{@"id":NSUUID.UUID.UUIDString,@"type":@"function",@"function":@{@"name":name,@"arguments":[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:args options:0 error:nil] encoding:NSUTF8StringEncoding]}};}
static NSDictionary *calls(NSArray *tools){return @{@"choices":@[@{@"message":@{@"content":@"",@"tool_calls":tools}}]};}
static NSDictionary *token(){return @{@"code":@0,@"expire":@7200,@"tenant_access_token":@"token-A"};}
static NSDictionary *bot(){return @{@"code":@0,@"bot":@{@"app_name":@"Test A",@"open_id":@"ou_test"}};}
static void spin(BOOL (^done)(void)){double end=NSProcessInfo.processInfo.systemUptime+3;while(!done()&&NSProcessInfo.processInfo.systemUptime<end)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.002]];assert(done());}
static id body(NSURLRequest *r){return r.HTTPBody?[NSJSONSerialization JSONObjectWithData:r.HTTPBody options:0 error:nil]:nil;}
static NSDictionary *sendArgs(){return @{@"receive_id_type":@"chat_id",@"receive_id":@"oc_test",@"text":@"Coffee break?"};}
int main(){@autoreleasepool{
    NSString *path=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"BeagleTasks-" stringByAppendingString:NSUUID.UUID.UUIDString]];NSURL *dir=[NSURL fileURLWithPath:path isDirectory:YES];
    TestConfig *c=[[TestConfig alloc] initWithDirectory:dir];c.keys=[@{@"model.apiKey":@"model-secret",@"feishu.A":@"app-secret-A",@"feishu.B":@"app-secret-B"} mutableCopy];
    c.data[@"model"]=@{@"endpoint":@"https://model.example/v1",@"name":@"test-model"};c.data[@"profiles"]=@[@{@"id":@"A",@"type":@"feishu",@"name":@"Test A",@"appId":@"cli_A"},@{@"id":@"B",@"type":@"feishu",@"name":@"Test B",@"appId":@"cli_B"}];c.data[@"activeProfile"]=@"A";assert([c save:nil]);
    FakeHTTP *http=[FakeHTTP new];BDTaskEngine *e=[[BDTaskEngine alloc] initWithConfig:c transport:http];e.localCommand=^NSString *(NSString *s){return [s isEqual:@"写稿"]?@"一起写稿。":nil;};e.petStatus=^{return @{@"work":@"writing"};};
    [e submit:@"写稿"];assert([e.state isEqual:@"succeeded"]&&http.requests.count==0);
    [http.responses addObjectsFromArray:@[calls(@[call(@"pet_status",@{})]),answer(@"已经查看状态")]];[e submit:@"查看状态"];spin(^{return !e.busy;});assert([e.state isEqual:@"succeeded"]);NSDictionary *second=body(http.requests.lastObject);assert([second[@"messages"] count]==4);assert([second[@"messages"][3][@"content"] containsString:@"writing"]);
    [http.requests removeAllObjects];[http.responses addObjectsFromArray:@[calls(@[call(@"feishu_bot_info",@{}),call(@"feishu_send_message",sendArgs())]),token(),bot()]];
    [e submit:@"给测试群发 Coffee break?"];spin(^{return e.pendingWrite!=nil;});assert(http.requests.count==3);assert([e.pendingWrite[@"profile"] isEqual:@"Test A"]);assert([body(http.requests[1])[@"app_id"] isEqual:@"cli_A"]);
    for(NSURLRequest *request in http.requests)assert(![request.URL.path containsString:@"im/v1/messages"]);
    c.data[@"activeProfile"]=@"B"; // In-flight tasks must keep the old connector snapshot.
    [http.responses addObjectsFromArray:@[@{@"code":@0,@"data":@{@"message_id":@"om_1"}},answer(@"已发送")]];[e approveWrite:YES];spin(^{return !e.busy;});assert([e.state isEqual:@"succeeded"]);assert(http.requests.count==5);NSURLRequest *send=http.requests[3];assert([send valueForHTTPHeaderField:@"Authorization"]&&[[send valueForHTTPHeaderField:@"Authorization"] isEqual:@"Bearer token-A"]);assert([body(send)[@"receive_id"] isEqual:@"oc_test"]);assert([body(send)[@"content"] containsString:@"Coffee break?"]);
    // A new task uses the newly selected bot, and denying a write makes no API mutation.
    [http.requests removeAllObjects];[http.responses addObjectsFromArray:@[calls(@[call(@"feishu_send_message",sendArgs())]),answer(@"未发送")]];[e submit:@"起草消息"];spin(^{return e.pendingWrite!=nil;});assert([e.pendingWrite[@"profile"] isEqual:@"Test B"]);[e approveWrite:NO];spin(^{return !e.busy;});assert(http.requests.count==2);assert([body(http.requests.lastObject)[@"messages"][3][@"content"] containsString:@"false"]);
    // Cancelled responses must not overwrite a later task's result.
    http.hold=YES;[e submit:@"慢任务"];assert(e.busy);[e cancel];assert(http.cancelled>0&&[e.state isEqual:@"cancelled"]);BDResult stale=http.held.firstObject;http.hold=NO;[e submit:@"写稿"];NSString *idNow=e.history.lastObject[@"id"];stale(answer(@"迟到结果"),nil);assert([e.history.lastObject[@"id"] isEqual:idNow]&&[e.history.lastObject[@"output"] isEqual:@"一起写稿。"]);[http.held removeAllObjects];
    // Invalid responses and unknown tools fail safely without system execution.
    [http.responses addObject:@{@"choices":@"broken"}];[e submit:@"坏响应"];spin(^{return !e.busy;});assert([e.state isEqual:@"failed"]);
    [http.responses addObjectsFromArray:@[calls(@[call(@"shell_execute",@{@"command":@"rm -rf /"})]),answer(@"不支持该能力")]];[e submit:@"未知工具"];spin(^{return !e.busy;});assert([body(http.requests.lastObject)[@"messages"][3][@"content"] containsString:@"不能执行任意"]);
    [http.responses addObjectsFromArray:@[calls(@[call(@"feishu_send_message",@{@"text":@"missing recipient"})]),answer(@"请提供接收 ID")]];[e submit:@"缺收件人"];spin(^{return !e.busy;});assert(!e.pendingWrite);
    // Token is cached per connector, never shared across profiles.
    FakeHTTP *api=[FakeHTTP new];BDFeishu *a=[[BDFeishu alloc] initWithProfile:c.data[@"profiles"][0] secret:@"app-secret-A" transport:api];__block int tests=0;
    [api.responses addObjectsFromArray:@[token(),bot(),bot()]];[a test:^(id r,NSError *error){assert(!error&&[r[@"name"] isEqual:@"Test A"]);tests++;}];spin(^{return tests==1;});[a test:^(id r,NSError *error){assert(!error);tests++;}];spin(^{return tests==2;});assert(api.requests.count==3);
    FakeHTTP *bad=[FakeHTTP new];[bad.responses addObject:@{@"code":@10217}];BDFeishu *b=[[BDFeishu alloc] initWithProfile:c.data[@"profiles"][1] secret:@"wrong" transport:bad];__block BOOL failed=NO;[b test:^(id r,NSError *error){assert(error&&[error.localizedDescription containsString:@"10217"]);failed=YES;}];spin(^{return failed;});
    // Atomic config updates roll back metadata and credentials on disk/keychain failure.
    NSDictionary *original=[c.data copy];NSString *oldKey=[c secret:@"model.apiKey"];NSMutableDictionary *next=[c.data mutableCopy];next[@"activeProfile"]=@"A";c.failSave=YES;
    assert(![c commit:next secrets:@{@"model.apiKey":@"replacement"} error:nil]);assert([c.data isEqual:original]&&[[c secret:@"model.apiKey"] isEqual:oldKey]);c.failSave=NO;
    c.failAccount=@"fail";assert(![c commit:next secrets:@{@"fail":@"bad"} error:nil]);assert([c.data isEqual:original]);c.failAccount=nil;
    // Actual short disk writes preserve the previous JSON and roll credentials back.
    NSData *oldConfig=[NSData dataWithContentsOfURL:[dir URLByAppendingPathComponent:@"config.json"]];
    struct rlimit previousLimit;assert(getrlimit(RLIMIT_FSIZE,&previousLimit)==0);struct rlimit limited=previousLimit;limited.rlim_cur=32;
    auto previousSignal=signal(SIGXFSZ,SIG_IGN);assert(setrlimit(RLIMIT_FSIZE,&limited)==0);NSError *diskError=nil;
    BOOL saved=[c commit:next secrets:@{@"model.apiKey":@"short-write-key"} error:&diskError];
    assert(setrlimit(RLIMIT_FSIZE,&previousLimit)==0);signal(SIGXFSZ,previousSignal);
    assert(!saved&&diskError&&[c.data isEqual:original]&&[[c secret:@"model.apiKey"] isEqual:oldKey]);
    assert([[NSData dataWithContentsOfURL:[dir URLByAppendingPathComponent:@"config.json"]] isEqual:oldConfig]);
    for(NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir.path error:nil])assert(![name hasPrefix:@"config.json."]);
    // Large but valid histories prune oldest entries by byte size, keeping the newest.
    NSString *detail=[@"测" stringByPaddingToLength:8192 withString:@"测" startingAtIndex:0];NSMutableArray *large=[NSMutableArray array];
    for(int i=0;i<20;i++){NSMutableArray *events=[NSMutableArray array];for(int j=0;j<80;j++)[events addObject:@{@"tool":@"test",@"status":@"完成",@"detail":detail}];[large addObject:[@{@"id":[NSString stringWithFormat:@"large-%d",i],@"input":@"test",@"output":@"ok",@"state":@"succeeded",@"events":events} mutableCopy]];}
    [e setValue:large forKey:@"records"];[e setValue:large.lastObject forKey:@"current"];[e publish];
    NSData *boundedHistory=[NSData dataWithContentsOfURL:[dir URLByAppendingPathComponent:@"history.json"]];assert(boundedHistory.length<=8*1024*1024&&e.history.count<20&&[e.history.lastObject[@"id"] isEqual:@"large-19"]);[e clearHistory];
    // A different adapter works through the same executor. Undeclared tools require approval.
    c.data[@"profiles"]=@[@{@"id":@"C",@"type":@"other",@"name":@"Other channel",@"appId":@"test"}];c.data[@"activeProfile"]=@"C";c.keys[@"other.C"]=@"other-secret";OtherConnector *other=[OtherConnector new];
    [e registerConnector:@"other" factory:^id<BDConnector>(NSDictionary *profile,NSString *secret,id<BDTransport> transport){assert([secret isEqual:@"other-secret"]);return other;}];
    [http.responses addObjectsFromArray:@[calls(@[call(@"other_write",@{})]),answer(@"完成")]];[e submit:@"其他渠道写入"];spin(^{return e.pendingWrite!=nil;});assert(other.writes==0&&[e.pendingWrite[@"profile"] isEqual:@"Other channel"]);[e approveWrite:YES];spin(^{return !e.busy;});assert(other.writes==1);
    [http.responses addObjectsFromArray:@[calls(@[call(@"other_write",@{})]),calls(@[call(@"other_write",@{})]),answer(@"拒绝后没有重试")]];[e submit:@"拒绝重试"];spin(^{return e.pendingWrite!=nil;});[e approveWrite:NO];spin(^{return !e.busy;});assert(other.writes==1&&[e.history.lastObject[@"events"][0][@"status"] isEqual:@"你已拒绝"]);
    // Bounded tool loops, malformed argument JSON and HTTP failures stop safely.
    for(int i=0;i<8;i++)[http.responses addObject:calls(@[call(@"pet_status",@{})])];[e submit:@"循环上限"];spin(^{return !e.busy;});assert([e.state isEqual:@"failed"]&&[e.history.lastObject[@"output"] containsString:@"8 轮"]);
    NSMutableDictionary *invalidCall=[call(@"pet_status",@{}) mutableCopy];NSMutableDictionary *invalidFn=[invalidCall[@"function"] mutableCopy];invalidFn[@"arguments"]=@"[1,2]";invalidCall[@"function"]=invalidFn;[http.responses addObjectsFromArray:@[calls(@[invalidCall]),answer(@"参数错误")]];[e submit:@"错误参数"];spin(^{return !e.busy;});assert([e.history.lastObject[@"events"][0][@"status"] isEqual:@"失败"]);
    [http.responses addObject:[NSError errorWithDomain:@"network" code:1 userInfo:@{NSLocalizedDescriptionKey:@"timeout"}]];[e submit:@"超时"];spin(^{return !e.busy;});assert([e.state isEqual:@"failed"]);
    // Invalid token/API field types must return errors, never throw Objective-C exceptions.
    for(NSDictionary *badToken in @[@{@"code":@"0",@"expire":@7200,@"tenant_access_token":@"bad"},@{@"code":@0,@"expire":@"oops",@"tenant_access_token":@"bad"},@{@"code":@0,@"expire":@0,@"tenant_access_token":@"bad"}]){FakeHTTP *wire=[FakeHTTP new];[wire.responses addObject:badToken];BDFeishu *adapter=[[BDFeishu alloc] initWithProfile:@{@"appId":@"cli_test"} secret:@"secret" transport:wire];__block BOOL done=NO;[adapter test:^(id result,NSError *error){assert(error);done=YES;}];spin(^{return done;});}
    for(NSDictionary *badResponse in @[@{@"code":@0,@"data":@"broken"},@{@"code":@0,@"data":@{@"content":@42}}]){FakeHTTP *wire=[FakeHTTP new];[wire.responses addObjectsFromArray:@[token(),badResponse]];BDFeishu *adapter=[[BDFeishu alloc] initWithProfile:@{@"appId":@"cli_test"} secret:@"secret" transport:wire];__block BOOL done=NO;[adapter execute:@"feishu_read_document" arguments:@{@"token":@"abc"} completion:^(id result,NSError *error){assert(error);done=YES;}];spin(^{return done;});}
    FakeHTTP *sendWire=[FakeHTTP new];[sendWire.responses addObjectsFromArray:@[token(),@{@"code":@0,@"data":@{@"message_id":@42}}]];BDFeishu *sendAdapter=[[BDFeishu alloc] initWithProfile:@{@"appId":@"cli_test"} secret:@"secret" transport:sendWire];__block BOOL unknown=NO;[sendAdapter execute:@"feishu_send_message" arguments:sendArgs() completion:^(id result,NSError *error){assert(error&&[error.localizedDescription containsString:@"结果未知"]);unknown=YES;}];spin(^{return unknown;});
    // History/config never serialize secrets, and interrupted tasks recover as cancelled.
    NSString *disk=[[NSString alloc] initWithContentsOfURL:[dir URLByAppendingPathComponent:@"history.json"] encoding:NSUTF8StringEncoding error:nil];assert(![disk containsString:@"model-secret"]&&![disk containsString:@"app-secret-A"]&&![disk containsString:@"token-A"]);
    NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:[dir URLByAppendingPathComponent:@"history.json"].path error:nil];assert([attrs[NSFilePosixPermissions] intValue]==0600);
    NSArray *interrupted=@[@{@"id":@4,@"input":@[]},@{@"id":@"malformed",@"input":@"valid",@"state":@[],@"output":@4,@"events":@[@{@"tool":@2},@"bad"]},@{@"id":@"recovery",@"input":@"old",@"state":@"running",@"output":@""}];[[NSJSONSerialization dataWithJSONObject:interrupted options:0 error:nil] writeToURL:[dir URLByAppendingPathComponent:@"history.json"] atomically:YES];BDTaskEngine *recover=[[BDTaskEngine alloc] initWithConfig:c transport:http];assert([recover.history.lastObject[@"state"] isEqual:@"cancelled"]);
    c.data[@"model"]=@{@"endpoint":@"http://public.example/v1",@"name":@"bad"};[e submit:@"远程明文服务"];assert([e.state isEqual:@"failed"]);
    [e clearHistory];assert(e.history.count==0&&[e.state isEqual:@"idle"]);
    [NSFileManager.defaultManager removeItemAtURL:dir error:nil];puts("Independent executor: local/model tool loop, per-bot auth/cache, profile snapshots, write approval/denial, cancellation, malformed responses, recovery, private persistence, transactional rollback, alternate connector and bounded retries passed.");return 0;
}}
