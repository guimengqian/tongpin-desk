#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
// Config contains public metadata only. Secrets are stored separately in Keychain.
@interface BDConfig : NSObject
@property(nonatomic,readonly) NSURL *directory;
@property(nonatomic,readonly) NSMutableDictionary *data;
- (instancetype)initWithDirectory:(NSURL *)directory;
- (BOOL)save:(NSError **)error;
// Commit metadata and changed credentials together; restore credentials on disk failure.
- (BOOL)commit:(NSDictionary *)metadata secrets:(NSDictionary<NSString *,NSString *> *)secrets error:(NSError **)error;
- (nullable NSString *)secret:(NSString *)account;
- (BOOL)setSecret:(NSString *)value account:(NSString *)account error:(NSError **)error;
- (nullable NSDictionary *)activeProfile;
@end

typedef void (^BDResult)(id _Nullable result, NSError * _Nullable error);
@protocol BDTransport <NSObject>
- (id)request:(NSURLRequest *)request completion:(BDResult)completion;
- (void)cancel:(id)handle;
@end
@interface BDHTTP : NSObject <BDTransport>
@end

@protocol BDConnector <NSObject>
@property(nonatomic,readonly) NSString *identifier;
- (NSArray<NSDictionary *> *)tools;
- (void)execute:(NSString *)tool arguments:(NSDictionary *)arguments completion:(BDResult)completion;
- (void)cancel;
@optional
// Unknown channel tools require confirmation by default.
- (BOOL)isReadOnlyTool:(NSString *)tool;
@end
@interface BDFeishu : NSObject <BDConnector>
- (instancetype)initWithProfile:(NSDictionary *)profile secret:(NSString *)secret transport:(id<BDTransport>)transport;
- (void)test:(BDResult)completion;
@end

@interface BDTaskEngine : NSObject
// Register another channel without changing the executor or pet runtime. Register before submit.
- (void)registerConnector:(NSString *)type factory:(id<BDConnector> _Nullable (^)(NSDictionary *profile, NSString *secret, id<BDTransport> transport))factory;
@property(nonatomic,copy,nullable) void (^changed)(void);
@property(nonatomic,copy,nullable) NSString *(^localCommand)(NSString *text);
@property(nonatomic,copy,nullable) NSDictionary *(^petStatus)(void);
@property(nonatomic,readonly) NSArray<NSDictionary *> *history;
@property(nonatomic,readonly) NSString *state;
@property(nonatomic,readonly,nullable) NSDictionary *pendingWrite;
@property(nonatomic,readonly) BOOL busy;
- (instancetype)initWithConfig:(BDConfig *)config transport:(id<BDTransport>)transport;
- (void)submit:(NSString *)text;
- (void)approveWrite:(BOOL)approved;
- (void)cancel;
- (void)clearHistory;
@end
NS_ASSUME_NONNULL_END
