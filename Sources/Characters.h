#pragma once
#import <Cocoa/Cocoa.h>
NSArray<NSDictionary *> *BDCharacters(void);
NSString *BDCharacterID(void);
NSString *BDCharacterName(void);
NSString *BDCharacterDirectory(void);
unsigned BDCharacterColor(void);
BOOL BDSelectCharacter(NSString *identifier);
