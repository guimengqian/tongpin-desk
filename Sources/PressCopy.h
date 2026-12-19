#pragma once
#import <Foundation/Foundation.h>
#include "Press.hpp"

struct Story {
    NSString *question, *pitch, *voice, *record;
    NSString *voiceTitle, *recordTitle, *bothTitle;
    NSString *voiceAfter, *recordAfter, *bothAfter;
    NSString *headline(Edition e) const {
        return e==Edition::Voices?voiceTitle:e==Edition::Records?recordTitle:bothTitle;
    }
    NSString *aftermath(Edition e) const {
        return e==Edition::Voices?voiceAfter:e==Edition::Records?recordAfter:bothAfter;
    }
};
Story storyFor(int issue, Edition previous);
