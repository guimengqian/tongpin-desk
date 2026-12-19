#import "Characters.h"
static NSString *selected=@"dong";
NSArray<NSDictionary *> *BDCharacters(void) {
    return @[@{@"id":@"dong",@"name":@"多栋",@"directory":@"DeskArt",@"color":@0xffffff},
             @{@"id":@"nailong",@"name":@"奶龙",@"directory":@"Characters/nailong/DeskArt",@"color":@0xffd849},
             @{@"id":@"usagi",@"name":@"乌萨奇",@"directory":@"Characters/usagi/DeskArt",@"color":@0xfff3ca}];
}
static NSDictionary *current(){for(NSDictionary *c in BDCharacters())if([c[@"id"] isEqual:selected])return c;return BDCharacters().firstObject;}
NSString *BDCharacterID(){return selected;}
NSString *BDCharacterName(){return current()[@"name"];}
NSString *BDCharacterDirectory(){return current()[@"directory"];}
unsigned BDCharacterColor(){return [current()[@"color"] unsignedIntValue];}
BOOL BDSelectCharacter(NSString *identifier){for(NSDictionary *c in BDCharacters())if([c[@"id"] isEqual:identifier]){selected=c[@"id"];return YES;}return NO;}
